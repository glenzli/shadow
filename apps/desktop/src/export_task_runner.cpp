#include "export_task_runner.hpp"

#include "backend/export_output_file.hpp"

#include <QDebug>
#include <QFileInfo>

#include <algorithm>
#include <limits>
#include <stdexcept>

namespace {

[[nodiscard]] int checked_export_count(const qsizetype count) {
    if (count < 0 || count > std::numeric_limits<int>::max()) {
        throw std::length_error("export selection exceeds the desktop count limit");
    }
    return static_cast<int>(count);
}

[[nodiscard]] int checked_export_count(const std::uint32_t count) {
    if (count > static_cast<std::uint32_t>(std::numeric_limits<int>::max())) {
        throw std::length_error("durable export count exceeds the desktop count limit");
    }
    return static_cast<int>(count);
}

[[nodiscard]] QString output_title(const BackendDurableExportItem& item) {
    const QString title = QFileInfo(item.output_path).fileName();
    return title.isEmpty() ? item.photo_id : title;
}

void apply_durable_progress(
    ExportTaskResult& result,
    const BackendDurableExportProgress& progress
) {
    result.completed = checked_export_count(progress.completed);
    result.failed = checked_export_count(progress.failed + progress.paused_conflict);
    result.paused_conflicts = checked_export_count(progress.paused_conflict);
    result.cancelled_items = checked_export_count(progress.cancelled);
    result.requested = checked_export_count(progress.total);
}

[[nodiscard]] int durable_current_count(
    const ExportTaskResult& result,
    const BackendDurableExportProgress& progress
) {
    const int active = progress.active > 0 ? 1 : 0;
    return std::min(
        result.requested,
        result.completed + result.failed + result.cancelled_items + active
    );
}

void refresh_retryable_outputs(ExportTaskResult& result, const ExportBackend& backend) {
    try {
        result.retryable_outputs = backend.retryableExportOutputs();
    } catch (const std::exception& error) {
        qWarning("Could not read pending exports: %s", error.what());
    }
}

void add_receipt(ExportTaskResult& result, const BackendExportReceipt& receipt) {
    result.receipts.push_back(receipt);
    result.destination_paths.push_back(receipt.destination_path);
}

} // namespace

ExportTaskResult ExportTaskRunner::runNewExport(
    const std::shared_ptr<ExportBackend>& backend,
    const QVariantList& selection,
    const QString& folder_path,
    const QVector<BackendExportOptions>& outputs,
    const QString& settings_json,
    const std::shared_ptr<std::atomic_bool>& cancellation_token,
    const ExportProgressReporter& report_progress,
    const std::shared_ptr<std::atomic_bool>& pause_token
) {
    if (cancellation_token->load(std::memory_order_relaxed))
        return {.cancelled = true};
    const QDir folder(QDir(folder_path).absolutePath());
    if (folder_path.isEmpty() || !folder.exists())
        return {.plan_error = ExportTargetPlan::Error::FolderUnavailable};

    ExportTargetPlan plan;
    try {
        plan = ExportTargetPlan::prepareOutputs(selection, folder, outputs, cancellation_token.get());
    } catch (const std::exception&) {
        return {.plan_error = ExportTargetPlan::Error::InvalidSettings};
    }
    if (cancellation_token->load(std::memory_order_relaxed))
        return {.cancelled = true};
    if (plan.error != ExportTargetPlan::Error::None)
        return {.plan_error = plan.error};
    if (plan.targets.isEmpty())
        return {.plan_error = ExportTargetPlan::Error::NoPhotos};
    return runDurableExport(
        backend, plan.targets, settings_json, false, cancellation_token, report_progress, pause_token
    );
}

ExportTaskResult ExportTaskRunner::runDurableExport(
    const std::shared_ptr<ExportBackend>& backend,
    const QVector<BackendDurableExportTarget>& targets,
    const QString& settings_json,
    const bool recover_existing,
    const std::shared_ptr<std::atomic_bool>& cancellation_token,
    const ExportProgressReporter& report_progress,
    const std::shared_ptr<std::atomic_bool>& pause_token
) {
    ExportTaskResult result;
    result.recovered_on_startup = recover_existing;
    QString selected_job_id;
    try {
        if (recover_existing) {
            const BackendDurableExportRecovery recovery = backend->recoverDurableExportQueue();
            result.completed = checked_export_count(recovery.reconciled_items);
            result.paused_conflicts = checked_export_count(recovery.publication_conflicts);
            result.failed = result.paused_conflicts;
            result.requested = checked_export_count(
                static_cast<qsizetype>(recovery.queued_items) + result.completed + result.failed
            );
        } else {
            result.requested = checked_export_count(targets.size());
            if (cancellation_token->load(std::memory_order_relaxed)) {
                result.cancelled = true;
                return result;
            }
            const BackendDurableExportJob job =
                backend->enqueueDurableExportJob(targets, settings_json);
            selected_job_id = job.job_id;
            result.job_id = job.job_id;
            result.requested = checked_export_count(job.item_count);
        }

        const auto raster_run = backend->beginRasterRun();
        for (;;) {
            if (cancellation_token->load(std::memory_order_relaxed)) {
                if (!selected_job_id.isEmpty()) {
                    backend->cancelDurableExportJob(selected_job_id);
                    const auto progress = backend->durableExportProgress(selected_job_id);
                    apply_durable_progress(result, progress);
                }
                result.cancelled = true;
                break;
            }
            // A profile switch finishes the current atomic publication, then
            // leaves all remaining immutable items queued for this profile's
            // next recovery drain. An earlier explicit Cancel keeps priority.
            if (pause_token && pause_token->load(std::memory_order_acquire)) {
                result.paused = true;
                break;
            }

            if (!selected_job_id.isEmpty()) {
                const auto progress = backend->durableExportProgress(selected_job_id);
                apply_durable_progress(result, progress);
                if (progress.queued == 0 && progress.active == 0) {
                    break;
                }
            }

            const auto item = backend->claimNextDurableExportItem();
            if (!item.has_value()) {
                // The single startup drain can lose a claim to a terminal
                // source or settings rejection inside the bridge. Count it
                // once the queue is exhausted, never on pause or cancellation.
                if (recover_existing)
                    result.failed = std::max(result.failed, result.requested - result.completed);
                break;
            }
            const QString title = output_title(*item);
            if (selected_job_id.isEmpty()) {
                report_progress(
                    result.completed,
                    result.failed,
                    std::min(result.requested, result.completed + result.failed + 1),
                    result.requested,
                    title
                );
            } else {
                const auto progress = backend->durableExportProgress(selected_job_id);
                apply_durable_progress(result, progress);
                report_progress(
                    result.completed,
                    result.failed,
                    std::max(1, durable_current_count(result, progress)),
                    result.requested,
                    title
                );
            }

            bool item_succeeded = false;
            try {
                const auto receipt = backend->executeDurableExportItem(
                    *item, *raster_run, cancellation_token.get(), pause_token.get()
                );
                item_succeeded = true;
                if (selected_job_id.isEmpty() || item->job_id == selected_job_id) {
                    add_receipt(result, receipt);
                }
            } catch (const ExportOutputConflict&) {
                // The pending-output list presents the destination and its Retry action.
            } catch (const std::exception& error) {
                result.errors.push_back(
                    QStringLiteral("%1 · %2").arg(title, QString::fromUtf8(error.what()))
                );
            }

            if (selected_job_id.isEmpty()) {
                // Startup recovery has no selected job. Its count is a
                // task-center estimate; durable per-job state remains the
                // source of truth.
                if (item_succeeded) {
                    ++result.completed;
                } else {
                    ++result.failed;
                }
                report_progress(
                    result.completed,
                    result.failed,
                    std::min(result.requested, result.completed + result.failed),
                    result.requested,
                    title
                );
            } else {
                const auto progress = backend->durableExportProgress(selected_job_id);
                apply_durable_progress(result, progress);
                report_progress(
                    result.completed,
                    result.failed,
                    std::max(1, durable_current_count(result, progress)),
                    result.requested,
                    title
                );
            }
        }

        if (!selected_job_id.isEmpty()) {
            const auto progress = backend->durableExportProgress(selected_job_id);
            apply_durable_progress(result, progress);
            result.cancelled = result.cancelled || progress.cancelled > 0;
        }
    } catch (const std::exception& error) {
        result.errors.push_back(QString::fromUtf8(error.what()));
        if (result.requested == 0) {
            result.requested = 1;
        }
        result.failed = std::max(1, result.failed);
    }
    refresh_retryable_outputs(result, *backend);
    return result;
}

ExportTaskResult ExportTaskRunner::retryExports(
    const std::shared_ptr<ExportBackend>& backend,
    const QStringList& item_ids,
    const bool destination_conflict,
    const std::shared_ptr<std::atomic_bool>& cancellation_token,
    const ExportProgressReporter& report_progress,
    const std::shared_ptr<std::atomic_bool>& pause_token
) {
    ExportTaskResult result;
    result.requested = checked_export_count(item_ids.size());
    try {
        const auto raster_run = backend->beginRasterRun();
        for (const QString& item_id : item_ids) {
            if (cancellation_token->load(std::memory_order_relaxed)
                || (pause_token && pause_token->load(std::memory_order_acquire))) {
                // Unclaimed retries stay in their previous state and are still available.
                result.cancelled = true;
                break;
            }
            QString title;
            try {
                const auto item = backend->retryExportOutput(item_id, destination_conflict);
                if (!item) {
                    ++result.paused_conflicts;
                    ++result.failed;
                    continue;
                }
                title = output_title(*item);
                report_progress(
                    result.completed,
                    result.failed,
                    result.completed + result.failed + 1,
                    result.requested,
                    title
                );
                add_receipt(result, backend->executeDurableExportItem(*item, *raster_run));
                ++result.completed;
            } catch (const ExportOutputConflict&) {
                ++result.paused_conflicts;
                ++result.failed;
            } catch (const std::exception& error) {
                const auto message = QString::fromUtf8(error.what());
                result.errors.push_back(
                    title.isEmpty() ? message : QStringLiteral("%1 · %2").arg(title, message)
                );
                ++result.failed;
            }
        }
    } catch (const std::exception& error) {
        result.errors.push_back(QString::fromUtf8(error.what()));
        result.failed = result.requested - result.completed;
    }
    result.retry_destination_occupied = result.requested == 1 && result.paused_conflicts == 1;
    refresh_retryable_outputs(result, *backend);
    return result;
}
