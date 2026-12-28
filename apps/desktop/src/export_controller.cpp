#include "export_controller.hpp"

#include "backend/export_backend.hpp"
#include "backend/export_settings_codec.hpp"
#include "desktop_backend.hpp"
#include "export_preset_store.hpp"
#include "export_target_plan.hpp"
#include "export_watermark_store.hpp"

#include <QCoreApplication>
#include <QEvent>
#include <QMetaObject>
#include <QTimer>
#include <QtConcurrentRun>

#include <algorithm>
#include <initializer_list>
#include <limits>
#include <mutex>
#include <optional>
#include <stdexcept>
#include <utility>

namespace {

struct ExportProgressUpdate final {
    int completed;
    int failed;
    int current;
    int total;
    QString title;
};

struct PendingExportProgress final {
    std::mutex mutex;
    std::optional<ExportProgressUpdate> latest;
};

[[nodiscard]] int checked_export_count(const qsizetype count) {
    if (count < 0 || count > std::numeric_limits<int>::max()) {
        throw std::length_error("export selection exceeds the desktop count limit");
    }
    return static_cast<int>(count);
}

[[nodiscard]] std::shared_ptr<ExportBackend>
shared_export_backend(const std::shared_ptr<DesktopBackend>& backend) {
    if (!backend) {
        throw std::invalid_argument("ExportController requires a desktop backend");
    }
    return std::shared_ptr<ExportBackend>(backend, &backend->exportBackend());
}

[[nodiscard]] LocalizedUiMessage export_message(
    const char* const source,
    const std::initializer_list<LocalizedUiArgument> arguments = {}
) {
    return {"ExportController", source, arguments};
}

[[nodiscard]] LocalizedUiMessage export_plan_error_message(ExportTargetPlan::Error error) {
    using Error = ExportTargetPlan::Error;
    switch (error) {
    case Error::FolderUnavailable:
        return export_message(QT_TRANSLATE_NOOP("ExportController", "Choose an export folder"));
    case Error::NoPhotos:
        return export_message(QT_TRANSLATE_NOOP("ExportController", "Select at least one photo to export"));
    case Error::InvalidSettings:
        return export_message(QT_TRANSLATE_NOOP("ExportController", "Check the settings for each export preset."));
    case Error::InvalidVersion:
        return export_message(QT_TRANSLATE_NOOP(
            "ExportController", "This version is missing its photo or source. Reopen History and try again."
        ));
    case Error::VersionRequiresRaster:
        return export_message(QT_TRANSLATE_NOOP(
            "ExportController", "Choose JPEG, PNG, or TIFF to export a saved version."
        ));
    case Error::None:
        return {};
    }
    return {};
}

} // namespace

ExportController::ExportController(
    std::shared_ptr<DesktopBackend> backend,
    const QString& isolated_settings_file,
    QObject* parent
) :
    QObject(parent), export_backend_(shared_export_backend(backend)),
    preset_store_(std::make_unique<ExportPresetStore>(isolated_settings_file)),
    watermark_store_(std::make_unique<ExportWatermarkStore>(isolated_settings_file)) {
    connect(
        &watcher_,
        &QFutureWatcher<ExportTaskResult>::finished,
        this,
        &ExportController::finishExport
    );
    // Recovery only touches the catalog from the background worker. It does
    // not make the first Library frame wait on SQLite or a source decode.
    QTimer::singleShot(0, this, &ExportController::startRecoveryDrain);
    if (auto* const application = QCoreApplication::instance()) {
        application->installEventFilter(this);
    }
}

ExportController::~ExportController() {
    if (profile_switch_pending_ && pause_token_) {
        pause_token_->store(true, std::memory_order_release);
    } else if (cancellation_token_) {
        cancellation_token_->store(true, std::memory_order_relaxed);
    }
    watcher_.waitForFinished();
}

void ExportController::setProfileSwitchPending(const bool pending) {
    if (profile_switch_pending_ == pending)
        return;
    profile_switch_pending_ = pending;
    if (pending) {
        if (pause_token_)
            pause_token_->store(true, std::memory_order_release);
    } else if (!busy()) {
        startRecoveryDrain();
    }
}

bool ExportController::busy() const noexcept {
    // Keep admission closed until finishExport consumes the queued completion,
    // even if the worker has already returned on another thread.
    return cancellation_token_ != nullptr;
}

QString ExportController::statusText() const {
    return status_message_.translated();
}

int ExportController::completedCount() const noexcept {
    return completed_count_;
}

int ExportController::failedCount() const noexcept {
    return failed_count_;
}

int ExportController::currentCount() const noexcept {
    return current_count_;
}

int ExportController::totalCount() const noexcept {
    return total_count_;
}

bool ExportController::cancellationRequested() const noexcept {
    return cancellation_requested_;
}

QStringList ExportController::errors() const {
    return errors_;
}

QVariantList ExportController::retryableOutputs() const {
    return retryable_outputs_;
}

QVariantList ExportController::presets() const {
    return preset_store_->presets();
}

QVariantList ExportController::watermarks() const {
    return watermark_store_->watermarks();
}

bool ExportController::eventFilter(QObject* const watched, QEvent* const event) {
    if (watched == QCoreApplication::instance() && event->type() == QEvent::LanguageChange) {
        if (!status_message_.isEmpty()) {
            emit statusTextChanged();
        }
        if (preset_store_->retranslateBuiltins()) {
            emit presetsChanged();
        }
    }
    return QObject::eventFilter(watched, event);
}

ExportProgressReporter ExportController::beginTask(LocalizedUiMessage status, const int total) {
    completed_count_ = 0;
    failed_count_ = 0;
    current_count_ = 0;
    total_count_ = total;
    cancellation_requested_ = false;
    errors_.clear();
    cancellation_token_ = std::make_shared<std::atomic_bool>(false);
    pause_token_ = std::make_shared<std::atomic_bool>(false);
    setStatusMessage(std::move(status));
    emit progressChanged();
    emit cancellationRequestedChanged();
    emit errorsChanged();
    const auto generation = ++export_generation_;
    // The destructor waits for the worker. The generation rejects progress
    // messages already posted by an older run when a new one starts.
    return [this, generation, progress = std::make_shared<PendingExportProgress>()](
        const int completed,
        const int failed,
        const int current,
        const int total,
        const QString& current_title
    ) {
        {
            std::lock_guard hold(progress->mutex);
            const bool delivery_pending = progress->latest.has_value();
            progress->latest = ExportProgressUpdate{completed, failed, current, total, current_title};
            // An export can report several results while the UI is busy. Keep
            // one delivery queued and let it publish the latest progress.
            if (delivery_pending)
                return;
        }
        QMetaObject::invokeMethod(
            this,
            [this, generation, progress] {
                std::optional<ExportProgressUpdate> update;
                {
                    std::lock_guard hold(progress->mutex);
                    update = std::exchange(progress->latest, std::nullopt);
                }
                if (update)
                    applyProgress(generation, update->completed, update->failed, update->current,
                                  update->total, update->title);
            },
            Qt::QueuedConnection
        );
    };
}

void ExportController::startRecoveryDrain() {
    if (busy() || profile_switch_pending_) {
        return;
    }
    const auto report_progress = beginTask(
        export_message(QT_TRANSLATE_NOOP("ExportController", "Checking unfinished exports…")),
        0
    );
    watcher_.setFuture(
        QtConcurrent::run(
            ExportTaskRunner::runDurableExport,
            export_backend_,
            QVector<BackendDurableExportTarget>{},
            QString{},
            true,
            cancellation_token_,
            report_progress,
            pause_token_
        )
    );
    emit busyChanged();
}

void ExportController::startExport(
    const QVariantList& targets,
    const QUrl& destination_folder,
    const QVariantMap& options
) {
    if (busy() || profile_switch_pending_) {
        return;
    }
    const QString folder_path = destination_folder.toLocalFile();
    if (folder_path.isEmpty()) {
        setStatusMessage(export_plan_error_message(ExportTargetPlan::Error::FolderUnavailable));
        return;
    }
    if (targets.isEmpty()) {
        setStatusMessage(export_plan_error_message(ExportTargetPlan::Error::NoPhotos));
        return;
    }
    QVector<BackendExportOptions> outputs;
    QString settings_json;
    try {
        outputs = ExportSettingsCodec::selectedOutputs(options);
        settings_json = ExportSettingsCodec::toJobJson(outputs);
    } catch (const std::exception&) {
        setStatusMessage(export_plan_error_message(ExportTargetPlan::Error::InvalidSettings));
        return;
    }
    const auto report_progress = beginTask(
        export_message(QT_TRANSLATE_NOOP("ExportController", "Preparing export…")),
        0
    );
    watcher_.setFuture(
        QtConcurrent::run(
            ExportTaskRunner::runNewExport,
            export_backend_,
            targets,
            folder_path,
            std::move(outputs),
            settings_json,
            cancellation_token_,
            report_progress,
            pause_token_
        )
    );
    emit busyChanged();
}

void ExportController::retryOutput(const QString& item_id) {
    for (const auto& value : retryable_outputs_) {
        const auto output = value.toMap();
        if (output.value(QStringLiteral("itemId")).toString() == item_id) {
            startRetry({item_id}, output.value(QStringLiteral("destinationConflict")).toBool());
            return;
        }
    }
}

void ExportController::retryFailedOutputs() {
    QStringList item_ids;
    for (const auto& value : retryable_outputs_) {
        const auto output = value.toMap();
        if (!output.value(QStringLiteral("destinationConflict")).toBool()) {
            item_ids.push_back(output.value(QStringLiteral("itemId")).toString());
        }
    }
    startRetry(item_ids, false);
}

void ExportController::startRetry(const QStringList& item_ids, const bool destination_conflict) {
    if (busy() || profile_switch_pending_ || item_ids.isEmpty()) {
        return;
    }
    const auto report_progress = beginTask(
        export_message(QT_TRANSLATE_NOOP("ExportController", "Retrying export…")),
        checked_export_count(item_ids.size())
    );
    watcher_.setFuture(
        QtConcurrent::run(
            ExportTaskRunner::retryExports,
            export_backend_,
            item_ids,
            destination_conflict,
            cancellation_token_,
            report_progress,
            pause_token_
        )
    );
    emit busyChanged();
}

void ExportController::cancelExport() {
    if (!busy() || cancellation_requested_ || !cancellation_token_) {
        return;
    }
    cancellation_requested_ = true;
    cancellation_token_->store(true, std::memory_order_relaxed);
    setStatusMessage(
        export_message(QT_TRANSLATE_NOOP("ExportController", "Cancelling after the current file…"))
    );
    emit cancellationRequestedChanged();
}

QString ExportController::savePreset(const QString& name, const QVariantMap& options) {
    const QString id = preset_store_->save(name, options);
    if (!id.isEmpty()) {
        emit presetsChanged();
    }
    return id;
}

QString ExportController::updatePreset(
    const QString& preset_id,
    const QString& name,
    const QVariantMap& options
) {
    const QString id = preset_store_->update(preset_id, name, options);
    if (!id.isEmpty()) {
        emit presetsChanged();
    }
    return id;
}

void ExportController::removePreset(const QString& preset_id) {
    if (preset_store_->remove(preset_id)) {
        emit presetsChanged();
    }
}

QString ExportController::saveWatermark(const QString& name, const QVariantMap& definition) {
    const QString id = watermark_store_->save(name, definition);
    if (!id.isEmpty()) {
        emit watermarksChanged();
    }
    return id;
}

QString ExportController::updateWatermark(
    const QString& watermark_id,
    const QString& name,
    const QVariantMap& definition
) {
    const QString id = watermark_store_->update(watermark_id, name, definition);
    if (!id.isEmpty()) {
        emit watermarksChanged();
    }
    return id;
}

void ExportController::removeWatermark(const QString& watermark_id) {
    if (watermark_store_->remove(watermark_id)) {
        emit watermarksChanged();
    }
}

void ExportController::finishExport() {
    const ExportTaskResult result = watcher_.result();
    completed_count_ = result.completed;
    failed_count_ = result.failed;
    current_count_ =
        std::min(result.requested, result.completed + result.failed + result.cancelled_items);
    total_count_ = result.requested;
    errors_ = result.errors;
    if (result.retryable_outputs && *result.retryable_outputs != retryable_outputs_) {
        retryable_outputs_ = *result.retryable_outputs;
        emit retryableOutputsChanged();
    }
    const bool was_cancelling = cancellation_requested_;
    cancellation_requested_ = false;
    cancellation_token_.reset();
    pause_token_.reset();
    if (result.plan_error != ExportTargetPlan::Error::None) {
        setStatusMessage(export_plan_error_message(result.plan_error));
    } else if (result.paused) {
        setStatusMessage(export_message(QT_TRANSLATE_NOOP(
            "ExportController",
            "Exports paused · remaining files will resume when this library reopens"
        )));
    } else if (result.retry_destination_occupied) {
        setStatusMessage(export_message(QT_TRANSLATE_NOOP(
            "ExportController", "Move or rename the existing file, then retry."
        )));
    } else if (result.recovered_on_startup && result.requested == 0 && retryable_outputs_.isEmpty()) {
        setStatusMessage(
            export_message(QT_TRANSLATE_NOOP("ExportController", "No unfinished exports"))
        );
    } else if (result.recovered_on_startup && result.cancelled) {
        setStatusMessage(
            export_message(QT_TRANSLATE_NOOP("ExportController", "Resuming exports paused"))
        );
    } else if (result.recovered_on_startup && !retryable_outputs_.isEmpty()) {
        setStatusMessage(export_message(
            QT_TRANSLATE_NOOP("ExportController", "Resumed %1 files · %2 need attention"),
            {result.completed, retryable_outputs_.size()}
        ));
    } else if (result.recovered_on_startup && result.failed == 0) {
        setStatusMessage(export_message(
            QT_TRANSLATE_NOOP("ExportController", "Resumed %1 exports"),
            {result.completed}
        ));
    } else if (result.recovered_on_startup) {
        setStatusMessage(export_message(
            QT_TRANSLATE_NOOP("ExportController", "Resumed %1 exports · %2 failed"),
            {result.completed, result.failed}
        ));
    } else if (result.cancelled) {
        setStatusMessage(export_message(
            QT_TRANSLATE_NOOP("ExportController", "Export cancelled · %1 exported · %2 failed"),
            {result.completed, result.failed}
        ));
    } else if (result.paused_conflicts > 0) {
        setStatusMessage(export_message(
            QT_TRANSLATE_NOOP("ExportController", "Exported %1 files · %2 need attention"),
            {result.completed, result.failed}
        ));
    } else if (result.failed == 0) {
        setStatusMessage(export_message(
            QT_TRANSLATE_NOOP("ExportController", "Exported %1 files"),
            {result.completed}
        ));
    } else {
        setStatusMessage(export_message(
            QT_TRANSLATE_NOOP("ExportController", "Exported %1 files · %2 failed"),
            {result.completed, result.failed}
        ));
    }
    emit progressChanged();
    if (was_cancelling) {
        emit cancellationRequestedChanged();
    }
    emit errorsChanged();
    emit busyChanged();
    if (result.plan_error == ExportTargetPlan::Error::None
        && !result.recovered_on_startup && !result.paused) {
        emit exportFinished(
            result.completed,
            result.failed,
            result.cancelled,
            result.destination_paths,
            result.errors
        );
    }
    if (result.paused && !profile_switch_pending_)
        QTimer::singleShot(0, this, &ExportController::startRecoveryDrain);
}

void ExportController::applyProgress(
    const quint64 generation,
    const int completed,
    const int failed,
    const int current,
    const int total,
    const QString& current_title
) {
    if (!busy() || generation != export_generation_) {
        return;
    }
    const bool counts_changed = completed_count_ != completed || failed_count_ != failed
                                || current_count_ != current || total_count_ != total;
    completed_count_ = completed;
    failed_count_ = failed;
    current_count_ = current;
    total_count_ = total;
    if (!cancellation_requested_) {
        setStatusMessage(export_message(
            QT_TRANSLATE_NOOP("ExportController", "Exporting %1 of %2 · %3"),
            {current, total, current_title}
        ));
    }
    if (counts_changed)
        emit progressChanged();
}

void ExportController::setStatusMessage(LocalizedUiMessage status) {
    if (status_message_ == status) {
        return;
    }
    status_message_ = std::move(status);
    emit statusTextChanged();
}
