#pragma once

#include "export_target_plan.hpp"

#include <QStringList>
#include <QVariantList>
#include <QVector>

#include <atomic>
#include <functional>
#include <memory>
#include <optional>

struct ExportTaskResult final {
    int requested = 0;
    int completed = 0;
    int failed = 0;
    bool cancelled = false;
    bool paused = false;
    bool recovered_on_startup = false;
    bool retry_destination_occupied = false;
    int paused_conflicts = 0;
    int cancelled_items = 0;
    QString job_id;
    QStringList destination_paths;
    QVector<BackendExportReceipt> receipts;
    QStringList errors;
    std::optional<QVariantList> retryable_outputs;
    ExportTargetPlan::Error plan_error = ExportTargetPlan::Error::None;
};

using ExportProgressReporter = std::function<
    void(int completed, int failed, int current, int total, const QString& current_title)>;

namespace ExportTaskRunner {

[[nodiscard]] ExportTaskResult runNewExport(
    const std::shared_ptr<ExportBackend>& backend,
    const QVariantList& selection,
    const QString& folder_path,
    const QVector<BackendExportOptions>& outputs,
    const QString& settings_json,
    const std::shared_ptr<std::atomic_bool>& cancellation_token,
    const ExportProgressReporter& report_progress,
    const std::shared_ptr<std::atomic_bool>& pause_token
);

[[nodiscard]] ExportTaskResult runDurableExport(
    const std::shared_ptr<ExportBackend>& backend,
    const QVector<BackendDurableExportTarget>& targets,
    const QString& settings_json,
    bool recover_existing,
    const std::shared_ptr<std::atomic_bool>& cancellation_token,
    const ExportProgressReporter& report_progress,
    const std::shared_ptr<std::atomic_bool>& pause_token = {}
);

[[nodiscard]] ExportTaskResult retryExports(
    const std::shared_ptr<ExportBackend>& backend,
    const QStringList& item_ids,
    bool destination_conflict,
    const std::shared_ptr<std::atomic_bool>& cancellation_token,
    const ExportProgressReporter& report_progress,
    const std::shared_ptr<std::atomic_bool>& pause_token
);

} // namespace ExportTaskRunner
