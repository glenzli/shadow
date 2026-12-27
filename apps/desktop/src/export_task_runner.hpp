#pragma once

#include "backend/export_backend.hpp"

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
};

using ExportProgressReporter = std::function<
    void(int completed, int failed, int current, int total, const QString& current_title)>;

namespace ExportTaskRunner {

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
