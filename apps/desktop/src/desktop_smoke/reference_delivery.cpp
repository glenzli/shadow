#include "desktop_smoke/reference_delivery.hpp"

#include "adjustment_transfer_controller.hpp"
#include "edit_controller.hpp"
#include "export_controller.hpp"
#include "review_controller.hpp"

#include <QAbstractItemModel>
#include <QApplication>
#include <QElapsedTimer>
#include <QFileInfo>
#include <QImageReader>
#include <QJsonDocument>
#include <QJsonObject>
#include <QMouseEvent>
#include <QQmlApplicationEngine>
#include <QQuickItem>
#include <QQuickWindow>
#include <QTimer>

#include <algorithm>
#include <array>
#include <atomic>
#include <chrono>
#include <memory>
#include <thread>

namespace DesktopSmoke {
namespace {

QQuickItem* visible_control(QQuickItem* item, const QString& name) {
    if (!item || !item->isVisible())
        return nullptr;
    if (item->objectName() == name)
        return item;
    for (auto* child : item->childItems())
        if (auto* control = visible_control(child, name))
            return control;
    return nullptr;
}

bool click(QQuickWindow& window, const QString& name) {
    const auto* item = visible_control(window.contentItem(), name);
    if (!item || !item->isEnabled())
        return false;
    const auto pos = item->mapToScene(item->boundingRect().center());
    const auto global = window.mapToGlobal(pos);
    QMouseEvent press(
        QEvent::MouseButtonPress,
        pos,
        global,
        Qt::LeftButton,
        Qt::LeftButton,
        Qt::NoModifier
    );
    QMouseEvent release(
        QEvent::MouseButtonRelease,
        pos,
        global,
        Qt::LeftButton,
        Qt::NoButton,
        Qt::NoModifier
    );
    QCoreApplication::sendEvent(&window, &press);
    QCoreApplication::sendEvent(&window, &release);
    return true;
}

bool set_checked(QQuickWindow& window, const QString& name, bool checked) {
    auto* item = visible_control(window.contentItem(), name);
    if (!item)
        return false;
    if (item->property("checked").toBool() == checked)
        return true;
    if (!click(window, name))
        return false;
    item = visible_control(window.contentItem(), name);
    return item && item->property("checked").toBool() == checked;
}

qint64 steady_ms() {
    using namespace std::chrono;
    return duration_cast<milliseconds>(steady_clock::now().time_since_epoch()).count();
}

// This opt-in smoke probe reports while the GUI is still delayed, so a
// process sampler can capture the live stack rather than the next idle tick.
struct DeliveryStallState final {
    std::atomic<qint64> ui_tick{0};
    std::atomic<qint64> render_tick{0};
    std::atomic<const char*> ui_phase{"import"};
    std::atomic<const char*> render_phase{"idle"};
    std::atomic<bool> armed{false};
    std::atomic<bool> window_active{false};
    std::atomic<bool> window_exposed{false};
};

class ReferenceDelivery final : public QObject {
  public:
    ReferenceDelivery(
        QApplication& app,
        QQuickWindow& window,
        ReviewController& review,
        EditController& editor,
        QString output
    ) :
        QObject(&app), app_(app), window_(window), review_(review), editor_(editor),
        output_(std::move(output)),
        workspace_(window.findChild<QObject*>(QStringLiteral("reviewWorkspace"))),
        transfer_(
            qobject_cast<AdjustmentTransferController*>(
                window.property("adjustmentTransferController").value<QObject*>()
            )
        ),
        exporter_(
            qobject_cast<ExportController*>(window.property("exportController").value<QObject*>())
        ) {
        if (!workspace_ || !transfer_ || !exporter_ || !QFileInfo(output_).isDir()) {
            QTimer::singleShot(0, this, [this] { fail("window or destination unavailable"); });
            return;
        }
        connect(exporter_, &ExportController::exportFinished, this, &ReferenceDelivery::delivered);
        connect(&tick_, &QTimer::timeout, this, &ReferenceDelivery::measureTick);
        connect(&app_, &QCoreApplication::aboutToQuit, this, &ReferenceDelivery::stopMeasurement);
        if (qEnvironmentVariableIsSet("SHADOW_REFERENCE_STALL_PROBE"))
            startStallProbe();
        timer_.start();
        tick_.start(30);
    }

  private:
    enum class Stage {
        Import,
        Cull,
        Decision,
        OpenReference,
        Develop,
        Copy,
        CopySettings,
        Review,
        Apply,
        Match,
        UndoLighting,
        ExportPresets,
        IncludeWeb,
        IncludePng,
        DropFullJpeg,
        StartExport,
        Delivery,
        Count
    };

    static const char* stageName(Stage stage) {
        static constexpr std::array<const char*, static_cast<size_t>(Stage::Count)> names{
            "import", "cull", "decision", "open-reference", "develop", "copy", "copy-settings",
            "review", "apply", "match", "undo-lighting", "export-presets", "include-web",
            "include-png", "drop-full-jpeg", "start-export", "delivery"
        };
        return names.at(static_cast<size_t>(stage));
    }

    void fail(const char* message) {
        stopMeasurement();
        qCritical() << "Reference delivery stage" << static_cast<int>(stage_) << message
                    << (transfer_ ? transfer_->statusText() : QString{}) << editor_.statusText();
        app_.exit(EXIT_FAILURE);
    }

    QVariantMap row(int index) const;
    bool select(const QVariantMap&, Qt::KeyboardModifier modifier = Qt::NoModifier);
    bool decide();
    bool decided() const;
    void measureTick();
    void startStallProbe();
    void stopMeasurement();
    void step(qint64 now);
    void delivered(
        int completed,
        int failed,
        bool cancelled,
        const QStringList& paths,
        const QStringList& errors
    );

    QApplication& app_;
    QQuickWindow& window_;
    ReviewController& review_;
    EditController& editor_;
    QString output_;
    QObject* workspace_;
    AdjustmentTransferController* transfer_;
    ExportController* exporter_;
    QTimer tick_;
    QElapsedTimer timer_;
    std::shared_ptr<DeliveryStallState> stall_state_;
    std::jthread stall_probe_;
    Stage stage_ = Stage::Import;
    Stage previous_tick_stage_ = Stage::Import;
    Stage longest_tick_gap_stage_ = Stage::Import;
    QVariantMap reference_, excluded_;
    QVariantList picked_, match_rows_;
    const int expected_photos_ = std::max(
        4, qEnvironmentVariableIntValue("SHADOW_REFERENCE_DELIVERY_EXPECTED_PHOTOS")
    );
    const bool lighting_only_ = qEnvironmentVariableIsSet("SHADOW_DESKTOP_REFERENCE_LIGHT_ONLY");
    const bool trace_timing_ = qEnvironmentVariableIsSet("SHADOW_REFERENCE_DELIVERY_TIMING");
    bool lighting_undone_ = false;
    qsizetype decision_index_ = 0;
    QString awaiting_, expected_;
    qint64 import_ms_ = 0, cull_ms_ = 0, reference_preview_ms_ = 0;
    qint64 last_tick_ = 0, longest_tick_gap_ = 0, phase_started_ = 0;
    qint64 longest_delivery_tick_gap_ = 0, previous_tick_work_ = 0;
    QJsonObject phase_tick_gaps_;
    qint64 copy_ms_ = 0, match_ms_ = 0;
};

QVariantMap ReferenceDelivery::row(int index) const {
    const auto* model = review_.model();
    const auto rowIndex = model->index(index, 0);
    const auto roles = model->roleNames();
    QVariantMap values;
    for (auto role = roles.cbegin(); role != roles.cend(); ++role)
        values.insert(QString::fromLatin1(role.value()), model->data(rowIndex, role.key()));
    return values;
}

bool ReferenceDelivery::select(const QVariantMap& photo, Qt::KeyboardModifier modifier) {
    return QMetaObject::invokeMethod(
        workspace_,
        "selectPhoto",
        Q_ARG(QVariant, photo),
        Q_ARG(QVariant, int(modifier))
    );
}

bool ReferenceDelivery::decide() {
    const bool reject = decision_index_ == picked_.size();
    const auto photo = reject ? excluded_ : picked_.at(decision_index_).toMap();
    expected_ = reject ? QStringLiteral("rejected") : QStringLiteral("picked");
    awaiting_ = photo.value("photoId").toString();
    return select(photo)
           && QMetaObject::invokeMethod(workspace_, "setSelectedFlag", Q_ARG(QVariant, expected_));
}

bool ReferenceDelivery::decided() const {
    const auto* model = review_.model();
    const auto roles = model->roleNames();
    const int idRole = roles.key("photoId");
    const int flagRole = roles.key("decisionFlag");
    for (int i = 0; i < model->rowCount(); ++i) {
        const auto index = model->index(i, 0);
        if (model->data(index, idRole).toString() == awaiting_)
            return model->data(index, flagRole).toString() == expected_;
    }
    return false;
}

void ReferenceDelivery::startStallProbe() {
    stall_state_ = std::make_shared<DeliveryStallState>();
    const auto phase = [state = stall_state_](const char* name) {
        state->render_phase.store(name);
        state->render_tick.store(steady_ms());
    };
    connect(&window_, &QQuickWindow::beforeSynchronizing, this,
            [phase] { phase("synchronizing"); }, Qt::DirectConnection);
    connect(&window_, &QQuickWindow::afterSynchronizing, this,
            [phase] { phase("synchronized"); }, Qt::DirectConnection);
    connect(&window_, &QQuickWindow::beforeRendering, this,
            [phase] { phase("rendering"); }, Qt::DirectConnection);
    connect(&window_, &QQuickWindow::afterRendering, this,
            [phase] { phase("rendered"); }, Qt::DirectConnection);
    connect(&window_, &QQuickWindow::frameSwapped, this,
            [phase] { phase("presented"); }, Qt::DirectConnection);
    stall_probe_ = std::jthread([state = stall_state_](std::stop_token stop) {
        qint64 reported_tick = 0;
        int reports = 0;
        while (!stop.stop_requested() && reports < 8) {
            std::this_thread::sleep_for(std::chrono::milliseconds(24));
            if (!state->armed.load())
                continue;
            const auto tick = state->ui_tick.load();
            const auto now = steady_ms();
            if (tick == 0 || tick == reported_tick || now - tick < 180)
                continue;
            if (stop.stop_requested() || !state->armed.load())
                break;
            reported_tick = tick;
            ++reports;
            const auto render_tick = state->render_tick.load();
            qInfo().noquote() << "SHADOW_REFERENCE_STALL_BEGIN"
                              << "stage=" << state->ui_phase.load() << "gap_ms=" << now - tick
                              << "render=" << state->render_phase.load()
                              << "render_age_ms=" << (render_tick == 0 ? -1 : now - render_tick)
                              << "window_active=" << state->window_active.load()
                              << "window_exposed=" << state->window_exposed.load();
        }
    });
}

void ReferenceDelivery::stopMeasurement() {
    if (stall_state_)
        stall_state_->armed.store(false);
    stall_probe_.request_stop();
    tick_.stop();
}

void ReferenceDelivery::measureTick() {
    const auto now = timer_.elapsed();
    const auto current_stage = stage_;
    if (stall_state_) {
        stall_state_->ui_tick.store(steady_ms());
        stall_state_->ui_phase.store(stageName(current_stage));
        stall_state_->window_active.store(window_.isActive());
        stall_state_->window_exposed.store(window_.isExposed());
        stall_state_->armed.store(current_stage >= Stage::OpenReference);
    }
    if (last_tick_ != 0) {
        const auto gap = now - last_tick_;
        const auto phase = QString::fromLatin1(stageName(current_stage));
        if (gap > phase_tick_gaps_.value(phase).toInteger())
            phase_tick_gaps_.insert(phase, gap);
        if (current_stage >= Stage::Copy && gap > longest_tick_gap_) {
            longest_tick_gap_ = gap;
            longest_tick_gap_stage_ = current_stage;
        }
        if (current_stage == Stage::Delivery && previous_tick_stage_ == Stage::Delivery)
            longest_delivery_tick_gap_ = std::max(longest_delivery_tick_gap_, gap);
        if (trace_timing_ && gap >= 100)
            qInfo().noquote() << "SHADOW_REFERENCE_TICK_GAP"
                              << "stage=" << stageName(current_stage)
                              << "previous=" << stageName(previous_tick_stage_)
                              << "elapsed_ms=" << now << "gap_ms=" << gap
                              << "previous_work_ms=" << previous_tick_work_;
    }
    last_tick_ = now;
    step(now);
    previous_tick_work_ = timer_.elapsed() - now;
    previous_tick_stage_ = current_stage;
    if (trace_timing_ && stage_ != current_stage)
        qInfo().noquote() << "SHADOW_REFERENCE_STAGE" << "stage=" << stageName(stage_)
                          << "elapsed_ms=" << timer_.elapsed();
}

void ReferenceDelivery::step(qint64 now) {
    if (now > 240'000)
        return fail("timed out");
    switch (stage_) {
    case Stage::Import:
        if (review_.scanning() || review_.model()->rowCount() < expected_photos_)
            return;
        for (int i = 0; i < review_.model()->rowCount(); ++i) {
            const auto photo = row(i);
            const auto name = QFileInfo(photo.value("sourcePath").toString()).fileName();
            if (name.startsWith(QStringLiteral("00-")))
                reference_ = photo;
            else if (name.startsWith(QStringLiteral("90-")))
                excluded_ = photo;
            else
                picked_.push_back(photo);
        }
        if (reference_.isEmpty() || excluded_.isEmpty() || picked_.size() < 2)
            return fail("fixture needs a 00- reference, a 90- rejection and two targets");
        import_ms_ = now;
        stage_ = Stage::Cull;
        break;
    case Stage::Cull:
        if (!decide())
            return fail("Review selection or flag unavailable");
        stage_ = Stage::Decision;
        break;
    case Stage::Decision:
        if (!decided())
            return;
        if (decision_index_++ < picked_.size()) {
            stage_ = Stage::Cull;
            return;
        }
        cull_ms_ = now - import_ms_;
        if (!select(reference_) || !QMetaObject::invokeMethod(workspace_, "openSelectedPhoto"))
            return fail("Precision entry unavailable");
        stage_ = Stage::OpenReference;
        break;
    case Stage::OpenReference:
        if (!editor_.active() || editor_.busy() || editor_.previewSource().isEmpty()
            || editor_.photoId() != reference_.value("photoId").toString())
            return;
        reference_preview_ms_ = now - import_ms_ - cull_ms_;
        if (lighting_only_) {
            stage_ = Stage::Copy;
            break;
        }
        editor_.setExposureStops(.25);
        editor_.setSaturationFactor(1.12);
        stage_ = Stage::Develop;
        break;
    case Stage::Develop:
        if (editor_.autosaveFailed())
            return fail("reference Recipe could not be saved");
        if (!editor_.autosavePending() && !editor_.busy() && !editor_.editBaseCommitId().isEmpty())
            stage_ = Stage::Copy;
        break;
    case Stage::Copy:
        if (click(window_, "copyAdjustmentsButton"))
            stage_ = Stage::CopySettings;
        break;
    case Stage::CopySettings: {
        const auto* dialog = window_.findChild<QObject*>("adjustmentTransferDialog");
        if (!dialog || !dialog->property("opened").toBool())
            return;
        if (!click(window_, "matchReferenceLightingOption")
            || !click(window_, "confirmCopyAdjustmentsButton") || !transfer_->copying())
            return fail("reference selection was not admitted from the dialog");
        phase_started_ = now;
        stage_ = Stage::Review;
        break;
    }
    case Stage::Review:
        if (transfer_->busy())
            return;
        if (!transfer_->matchesReference() || (transfer_->nodeCount() == 0) != lighting_only_
            || !QMetaObject::invokeMethod(&window_, "showReview"))
            return fail("reference or copied style missing");
        copy_ms_ = now - phase_started_;
        stage_ = Stage::Apply;
        break;
    case Stage::Apply:
        if (window_.property("workspaceIndex") != window_.property("reviewWorkspacePage"))
            return;
        for (qsizetype i = 0; i < picked_.size(); ++i)
            if (!select(picked_.at(i).toMap(), i ? Qt::ControlModifier : Qt::NoModifier))
                return fail("could not select picked photos");
        if (!click(window_, "applyAdjustmentsToSelectionButton") || !transfer_->busy())
            return fail("could not apply copied reference to the selection");
        phase_started_ = now;
        stage_ = Stage::Match;
        break;
    case Stage::Match:
        if (transfer_->busy())
            return;
        match_ms_ = now - phase_started_;
        match_rows_ = transfer_->results();
        if (transfer_->completed() != picked_.size() || transfer_->failed() != 0
            || std::any_of(match_rows_.begin(), match_rows_.end(), [](const auto& value) {
                   return value.toMap().value("lighting").toString().isEmpty();
               })) {
            qCritical() << match_rows_;
            return fail("a selected photo did not receive a lighting receipt");
        }
        if (lighting_only_ && !lighting_undone_) {
            if (!transfer_->canUndo())
                return fail("the lighting-only batch must create an undo receipt");
            transfer_->undoBatch();
            stage_ = Stage::UndoLighting;
            break;
        }
        if (!QMetaObject::invokeMethod(workspace_, "requestExport", Q_ARG(QVariant, picked_)))
            return fail("Review export action unavailable");
        stage_ = Stage::ExportPresets;
        break;
    case Stage::UndoLighting:
        if (transfer_->busy())
            return;
        if (transfer_->failed() != 0 || transfer_->completed() < 1 || transfer_->canUndo())
            return fail("lighting-only undo left a pending or failed correction");
        lighting_undone_ = true;
        stage_ = Stage::Apply;
        break;
    case Stage::ExportPresets: {
        const auto* dialog = window_.findChild<QObject*>("exportDialog");
        if (dialog && dialog->property("opened").toBool()
            && set_checked(window_, "exportMultiplePresets", true))
            stage_ = Stage::IncludeWeb;
        break;
    }
    case Stage::IncludeWeb:
        if (set_checked(window_, "exportInclude-builtin-web-jpeg", true))
            stage_ = Stage::IncludePng;
        break;
    case Stage::IncludePng:
        if (set_checked(window_, "exportInclude-builtin-png", true))
            stage_ = Stage::DropFullJpeg;
        break;
    case Stage::DropFullJpeg:
        if (set_checked(window_, "exportInclude-builtin-full-jpeg", false))
            stage_ = Stage::StartExport;
        break;
    case Stage::StartExport: {
        auto* dialog = window_.findChild<QObject*>("exportDialog");
        if (!dialog
            || !QMetaObject::invokeMethod(
                dialog,
                "startInFolder",
                Q_ARG(QVariant, QUrl::fromLocalFile(output_))
            )
            || !exporter_->busy())
            return fail("multi-preset export was not admitted from the dialog");
        phase_started_ = now;
        stage_ = Stage::Delivery;
        break;
    }
    case Stage::Delivery:
    case Stage::Count:
        break;
    }
}

void ReferenceDelivery::delivered(
    int completed,
    int failed,
    bool cancelled,
    const QStringList& paths,
    const QStringList& errors
) {
    if (stage_ != Stage::Delivery)
        return;
    const auto export_ms = timer_.elapsed() - phase_started_;
    stopMeasurement();
    if (cancelled || failed || completed != 2 * picked_.size() || paths.size() != completed
        || exporter_->totalCount() != completed) {
        qCritical() << completed << failed << cancelled << errors;
        return fail("the queued file count or terminal results did not match the selection");
    }
    QVariantList outputs;
    int jpegs = 0;
    int pngs = 0;
    for (const auto& path : paths) {
        QImageReader file(path);
        const auto format = file.format();
        const auto dimensions = file.size();
        if (!dimensions.isValid()
            || (format == "jpeg" && std::max(dimensions.width(), dimensions.height()) > 2560)
            || QFileInfo(path).path() != output_)
            return fail("unexpected file path, format or dimensions");
        jpegs += format == "jpeg";
        pngs += format == "png";
        outputs.push_back(
            QVariantMap{
                {"name", QFileInfo(path).fileName()},
                {"format", format},
                {"width", dimensions.width()},
                {"height", dimensions.height()},
                {"bytes", QFileInfo(path).size()}
            }
        );
    }
    if (jpegs != picked_.size() || pngs != picked_.size())
        return fail("each picked photo must yield one JPEG and one PNG");
    const auto metrics = QJsonObject::fromVariantMap(
        {{"import_ms", import_ms_},
         {"cull_ms", cull_ms_},
         {"reference_preview_ms", reference_preview_ms_},
         {"reference_copy_ms", copy_ms_},
         {"match_ms", match_ms_},
         {"export_ms", export_ms},
         {"max_event_loop_tick_gap_ms", longest_tick_gap_},
         {"max_event_loop_tick_gap_stage", QString::fromLatin1(stageName(longest_tick_gap_stage_))},
         {"max_delivery_tick_gap_ms", longest_delivery_tick_gap_},
         {"phase_max_tick_gaps_ms", phase_tick_gaps_},
         {"picked", picked_.size()},
         {"lighting_only", lighting_only_},
         {"lighting_undo_reapplied", lighting_undone_},
         {"rejected", 1},
         {"matches", match_rows_},
         {"outputs", outputs}}
    );
    qInfo().noquote() << "SHADOW_REFERENCE_DELIVERY"
                      << QJsonDocument(metrics).toJson(QJsonDocument::Compact);
    app_.quit();
}

} // namespace

void startReferenceDelivery(
    QApplication& app,
    QQmlApplicationEngine& engine,
    ReviewController& review,
    EditController& editor,
    const QString& output
) {
    auto* window = qobject_cast<QQuickWindow*>(engine.rootObjects().value(0));
    if (window)
        new ReferenceDelivery(app, *window, review, editor, output);
    else
        QTimer::singleShot(0, &app, [&app] { app.exit(EXIT_FAILURE); });
}

void startFailedExportRetry(
    QApplication& app, QQmlApplicationEngine& engine, const QString& ready_file
) {
    auto* window = qobject_cast<QQuickWindow*>(engine.rootObjects().value(0));
    auto* exporter = window ? qobject_cast<ExportController*>(
        window->property("exportController").value<QObject*>()
    ) : nullptr;
    auto* dialog = window ? window->findChild<QObject*>("exportDialog") : nullptr;
    if (!exporter || !dialog) {
        QTimer::singleShot(0, &app, [&app] { app.exit(EXIT_FAILURE); });
        return;
    }

    struct State {
        QElapsedTimer clock;
        int requested = 0;
        bool opening_dialog = false;
    };
    auto state = std::make_shared<State>();
    state->clock.start();
    auto* tick = new QTimer(&app);
    QObject::connect(tick, &QTimer::timeout, &app, [&, state, window, exporter, dialog, ready_file] {
        if (state->clock.elapsed() > 180'000) {
            qCritical() << "Export retry acceptance timed out" << state->requested
                        << "opening" << state->opening_dialog << "opened"
                        << dialog->property("opened").toBool() << "busy" << exporter->busy()
                        << "pending" << exporter->retryableOutputs().size();
            app.exit(EXIT_FAILURE);
            return;
        }
        // The fixture observes the failed attempt before restoring the destination.
        if (state->requested != 0 || exporter->busy() || !QFileInfo::exists(ready_file))
            return;
        if (!dialog->property("opened").toBool()) {
            if (!state->opening_dialog) {
                auto* activity = visible_control(window->contentItem(), "exportActivityButton");
                if (activity && activity->isEnabled()) {
                    // Use the control's action across native title-bar hit testing.
                    state->opening_dialog = QMetaObject::invokeMethod(activity, "clicked");
                }
            }
            return;
        }
        const auto outputs = exporter->retryableOutputs();
        const auto failures = std::ranges::count_if(outputs, [](const QVariant& row) {
            return !row.toMap().value(QStringLiteral("destinationConflict")).toBool();
        });
        if (failures > 0 && click(*window, "retryFailedExportsButton")) {
            state->requested = static_cast<int>(failures);
            if (!exporter->busy())
                app.exit(EXIT_FAILURE);
        }
    });
    QObject::connect(exporter, &ExportController::exportFinished, &app,
                     [&app, state](int completed, int failed, bool cancelled,
                                   const QStringList& paths, const QStringList&) {
        if (state->requested == 0)
            return;
        qInfo() << "SHADOW_EXPORT_RETRY" << state->requested << completed << failed << cancelled;
        app.exit(completed == state->requested && failed == 0 && !cancelled
                     && paths.size() == completed ? EXIT_SUCCESS : EXIT_FAILURE);
    });
    tick->start(30);
}

} // namespace DesktopSmoke
