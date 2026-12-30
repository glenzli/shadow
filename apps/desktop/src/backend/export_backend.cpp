#include "backend/export_backend.hpp"
#include "backend/export_output_file.hpp"
#include "backend/export_raster_encoder.hpp"
#include "backend/native_path_input.hpp"

#include "shadow-desktop-bridge/src/lib.rs.h"

#include <QColorSpace>
#include <QCoreApplication>
#include <QCryptographicHash>
#include <QFileInfo>
#include <QImage>
#include <QImageReader>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLoggingCategory>
#include <QPainter>

#include <algorithm>
#include <chrono>
#include <cmath>
#include <cstddef>
#include <exception>
#include <future>
#include <limits>
#include <stdexcept>
#include <string>
#include <utility>

namespace {

Q_LOGGING_CATEGORY(exportPipelineLog, "shadow.export.pipeline", QtInfoMsg)

// The encoder keeps the current immutable Arc alive. This optional worker is
// the only other caller of the raster run until it is joined.
class ExportRasterLookahead final {
  public:
    ExportRasterLookahead(const std::atomic_bool* cancellation, const std::atomic_bool* pause)
        : cancellation_(cancellation), pause_(pause) {}

    ~ExportRasterLookahead() { finish(true); }

    template <typename Prepare>
    void start(Prepare prepare) {
        if (!cancellation_ || stopping()) {
            return;
        }
        try {
            stop_.emplace(shadow::desktop::new_export_lookahead_stop());
            const auto* token = &**stop_;
            work_ = std::async(std::launch::async, [prepare = std::move(prepare), token] {
                return prepare(*token);
            });
        } catch (const std::exception&) {
            qCDebug(exportPipelineLog) << "Export lookahead worker unavailable";
        }
    }

    void finish(const bool discard = false) noexcept {
        if (!work_.valid()) {
            return;
        }
        if (discard || stopping()) {
            (*stop_)->cancel();
        }
        while (work_.wait_for(std::chrono::milliseconds(8)) != std::future_status::ready) {
            if (stopping()) {
                (*stop_)->cancel();
            }
        }
        try {
            static_cast<void>(work_.get());
        } catch (const std::exception&) {
            // A failed speculation leaves the queue unchanged. A subsequent
            // claim uses the ordinary path and owns any terminal error.
            qCDebug(exportPipelineLog) << "Export lookahead did not prepare pixels";
        }
    }

  private:
    [[nodiscard]] bool stopping() const noexcept {
        return (cancellation_ && cancellation_->load(std::memory_order_acquire))
            || (pause_ && pause_->load(std::memory_order_acquire));
    }

    const std::atomic_bool* cancellation_;
    const std::atomic_bool* pause_;
    std::optional<rust::Box<shadow::desktop::ExportLookaheadStop>> stop_;
    std::future<bool> work_;
};

[[nodiscard]] QString qstring(const rust::String& value) {
    const auto length = std::min<std::size_t>(
        value.size(),
        static_cast<std::size_t>(std::numeric_limits<qsizetype>::max())
    );
    return QString::fromUtf8(value.data(), static_cast<qsizetype>(length));
}
[[nodiscard]] qsizetype checked_qt_vector_size(const std::size_t size, const char* const field) {
    if (size > static_cast<std::size_t>(std::numeric_limits<qsizetype>::max())) {
        throw std::length_error(std::string("desktop bridge vector is too large: ") + field);
    }
    return static_cast<qsizetype>(size);
}

[[nodiscard]] shadow::desktop::FfiDurableExportItemState
ffi_durable_export_stage(const std::uint8_t stage) {
    switch (stage) {
    case 0:
        return shadow::desktop::FfiDurableExportItemState::Preparing;
    case 1:
        return shadow::desktop::FfiDurableExportItemState::Rendering;
    case 2:
        return shadow::desktop::FfiDurableExportItemState::Encoding;
    case 3:
        return shadow::desktop::FfiDurableExportItemState::WritingTemp;
    }
    throw std::invalid_argument("unknown durable export stage");
}

[[nodiscard]] QString
export_receipt_json(const BackendExportOptions& options, const QImage& image) {
    return QString::fromUtf8(
        QJsonDocument(
            QJsonObject{
                {QStringLiteral("schema"), QStringLiteral("shadow-output-receipt-20260809.1")},
                {QStringLiteral("format"), options.format},
                {QStringLiteral("bit_depth"), static_cast<int>(options.tiff_bit_depth)},
                {QStringLiteral("color_space"), options.color_space},
                {QStringLiteral("resolution_dpi"), static_cast<int>(options.resolution_dpi)},
                {QStringLiteral("metadata_policy"), options.metadata_policy},
                {QStringLiteral("width"), image.width()},
                {QStringLiteral("height"), image.height()},
                {QStringLiteral("max_edge"), static_cast<qint64>(options.max_edge)},
                {QStringLiteral("jpeg_quality"), static_cast<int>(options.jpeg_quality)},
                {QStringLiteral("watermark_applied"), !options.watermark_path.isEmpty()},
            }
        )
            .toJson(QJsonDocument::Compact)
    );
}

struct StagedRasterOutput final {
    BackendExportReceipt receipt;
    std::unique_ptr<ExportOutputFile> temporary;
    QByteArray sha256;
};

[[nodiscard]] StagedRasterOutput stage_export_raster(
    const shadow::desktop::FfiEditedExportRaster& raster,
    const QString& destination_path,
    const BackendExportOptions& options
) {
    if (destination_path.isEmpty()) {
        throw std::invalid_argument("export destination path is empty");
    }
    ExportSettingsCodec::validate(options);
    if (raster.bit_depth != options.tiff_bit_depth) {
        throw std::runtime_error(
            "export renderer bit depth does not match the frozen Output Recipe"
        );
    }
    const bool high_bit = raster.bit_depth == 16;
    const std::uint64_t expected_row_stride =
        static_cast<std::uint64_t>(raster.width) * 3U * (high_bit ? 2U : 1U);
    const std::uint64_t required_byte_count =
        static_cast<std::uint64_t>(raster.row_stride_bytes) * raster.height;
    if (raster.width == 0 || raster.height == 0
        || expected_row_stride > std::numeric_limits<std::uint32_t>::max()
        || raster.row_stride_bytes != expected_row_stride
        || raster.width > static_cast<std::uint32_t>(std::numeric_limits<int>::max())
        || raster.height > static_cast<std::uint32_t>(std::numeric_limits<int>::max())) {
        throw std::runtime_error("export renderer returned an invalid raster identity");
    }
    QImage image;
    if (!high_bit) {
        if (!raster.samples16.empty()
            || required_byte_count != static_cast<std::uint64_t>(raster.bytes.size())) {
            throw std::runtime_error("export renderer returned an invalid RGB8 raster");
        }
        const qsizetype row_stride =
            checked_qt_vector_size(raster.row_stride_bytes, "export_row_stride");
        QImage borrowed(
            raster.bytes.data(),
            static_cast<int>(raster.width),
            static_cast<int>(raster.height),
            row_stride,
            QImage::Format_RGB888
        );
        image = borrowed.copy();
        if (borrowed.isNull() || image.isNull()) {
            throw std::runtime_error("could not materialize the RGB8 export raster");
        }
    } else {
        const std::uint64_t required_samples = required_byte_count / 2U;
        if (!raster.bytes.empty()
            || required_samples != static_cast<std::uint64_t>(raster.samples16.size())) {
            throw std::runtime_error("export renderer returned an invalid RGB16 raster");
        }
        image = QImage(
            static_cast<int>(raster.width),
            static_cast<int>(raster.height),
            QImage::Format_RGBX64
        );
        if (image.isNull()) {
            throw std::runtime_error("could not allocate the RGB16 export raster");
        }
        const std::size_t source_stride =
            static_cast<std::size_t>(raster.row_stride_bytes) / sizeof(std::uint16_t);
        for (std::uint32_t row = 0; row < raster.height; ++row) {
            auto* const destination =
                reinterpret_cast<QRgba64*>(image.scanLine(static_cast<int>(row)));
            const std::size_t source_row = static_cast<std::size_t>(row) * source_stride;
            for (std::uint32_t column = 0; column < raster.width; ++column) {
                const std::size_t source = source_row + static_cast<std::size_t>(column) * 3U;
                destination[column] = QRgba64::fromRgba64(
                    raster.samples16[source],
                    raster.samples16[source + 1U],
                    raster.samples16[source + 2U],
                    std::numeric_limits<std::uint16_t>::max()
                );
            }
        }
    }
    image.setColorSpace(QColorSpace::SRgb);
    if (options.max_edge > 0
        && static_cast<std::uint32_t>(std::max(image.width(), image.height())) > options.max_edge) {
        image = image.scaled(
            QSize(static_cast<int>(options.max_edge), static_cast<int>(options.max_edge)),
            Qt::KeepAspectRatio,
            Qt::SmoothTransformation
        );
    }
    if (!options.watermark_path.isEmpty()) {
        QImageReader watermark_reader(options.watermark_path);
        watermark_reader.setAutoTransform(true);
        QImage watermark = watermark_reader.read();
        if (watermark.isNull()) {
            throw std::runtime_error(
                std::string("could not read PNG watermark: ")
                + watermark_reader.errorString().toStdString()
            );
        }
        const int watermark_width = std::clamp(
            qRound(
                static_cast<double>(image.width()) * std::clamp(options.watermark_scale, 0.01, 1.0)
            ),
            1,
            image.width()
        );
        watermark = watermark.scaledToWidth(watermark_width, Qt::SmoothTransformation);
        const int inset = qRound(
            static_cast<double>(std::min(image.width(), image.height()))
            * std::clamp(options.watermark_inset, 0.0, 0.25)
        );
        const bool left = options.watermark_anchor.endsWith(QStringLiteral("left"));
        const bool right = options.watermark_anchor.endsWith(QStringLiteral("right"));
        const bool top = options.watermark_anchor.startsWith(QStringLiteral("top"));
        const bool bottom = options.watermark_anchor.startsWith(QStringLiteral("bottom"));
        const int x = left    ? inset
                      : right ? image.width() - watermark.width() - inset
                              : (image.width() - watermark.width()) / 2;
        const int y = top      ? inset
                      : bottom ? image.height() - watermark.height() - inset
                               : (image.height() - watermark.height()) / 2;
        QPainter painter(&image);
        painter.setOpacity(std::clamp(options.watermark_opacity, 0.0, 1.0));
        painter.drawImage(QPoint(std::max(0, x), std::max(0, y)), watermark);
        painter.end();
    }
    if (options.color_space == QStringLiteral("display-p3")) {
        image = image.convertedToColorSpace(QColorSpace::DisplayP3);
        if (image.isNull()) {
            throw std::runtime_error("could not convert the export raster to Display P3");
        }
    }
    if (high_bit && image.depth() < 64) {
        throw std::runtime_error("a TIFF output transform reduced the RGB16 raster to 8-bit");
    }
    if (high_bit && image.format() != QImage::Format_RGBX64) {
        image = image.convertToFormat(QImage::Format_RGBX64);
        if (image.isNull()) {
            throw std::runtime_error("could not normalize the RGB16 TIFF raster");
        }
    }
    const int dots_per_meter = qRound(static_cast<double>(options.resolution_dpi) / 0.0254);
    image.setDotsPerMeterX(dots_per_meter);
    image.setDotsPerMeterY(dots_per_meter);
    auto destination = std::make_unique<ExportOutputFile>(destination_path);
    writeEncodedOutputRaster(destination->device(), image, options);
    // Hash the same open staging file before exclusive publication. A later
    // replacement of the public path cannot rewrite the renderer's receipt.
    QCryptographicHash hash(QCryptographicHash::Sha256);
    if (!destination->device().seek(0) || !hash.addData(&destination->device()))
        throw std::runtime_error("could not hash the staged export artifact");
    const auto byte_length = destination->device().size();
    if (byte_length <= 0) {
        throw std::runtime_error("the staged export artifact is empty");
    }
    const auto sha256 = hash.result();
    auto receipt_json =
        QJsonDocument::fromJson(export_receipt_json(options, image).toUtf8()).object();
    receipt_json.insert("sha256", QString::fromLatin1(sha256.toHex()));
    return {
        .receipt = {
            .destination_path = destination_path,
            .width = static_cast<std::uint32_t>(image.width()),
            .height = static_cast<std::uint32_t>(image.height()),
            .byte_length = static_cast<std::uint64_t>(byte_length),
            .output_format = options.format,
            .receipt_json =
                QString::fromUtf8(QJsonDocument(receipt_json).toJson(QJsonDocument::Compact)),
        },
        .temporary = std::move(destination),
        .sha256 = sha256,
    };
}

} // namespace

ExportBackend::ExportBackend(shadow::desktop::DesktopSession& session) noexcept :
    session_(&session) {}

BackendDurableExportJob ExportBackend::enqueueDurableExportJob(
    const QVector<BackendDurableExportTarget>& targets,
    const QString& settings_json
) const {
    rust::Vec<shadow::desktop::FfiDurableExportTarget> ffi_targets;
    ffi_targets.reserve(static_cast<std::size_t>(targets.size()));
    for (const auto& target : targets) {
        shadow::desktop::FfiDurableExportTarget ffi_target;
        ffi_target.photo_id = target.photo_id.toStdString();
        ffi_target.source_path = target.source_path.toStdString();
        ffi_target.output_path = native_path_input::path(target.output_path);
        ffi_target.recipe_commit_id = target.recipe_commit_id.toStdString();
        ffi_target.representation_id = target.representation_id.toStdString();
        ffi_targets.push_back(std::move(ffi_target));
    }
    const auto job =
        session_->enqueue_durable_export_job(std::move(ffi_targets), settings_json.toStdString());
    return {
        .job_id = qstring(job.job_id),
        .item_count = job.item_count,
    };
}

BackendDurableExportRecovery ExportBackend::recoverDurableExportQueue() const {
    const auto recovery = session_->recover_durable_export_queue();
    return {
        .interrupted_items = recovery.interrupted_items,
        .requeued_items = recovery.requeued_items,
        .queued_items = recovery.queued_items,
        .reconciled_items = recovery.reconciled_items,
        .publication_conflicts = recovery.publication_conflicts,
    };
}

QVariantList ExportBackend::retryableExportOutputs() const {
    QVariantList result;
    for (const auto& item : session_->retryable_durable_export_outputs()) {
        result.push_back(QVariantMap{
            {QStringLiteral("itemId"), qstring(item.item_id)},
            {QStringLiteral("path"), native_path_input::qstring(item.output_path)},
            {QStringLiteral("destinationConflict"), item.destination_conflict},
        });
    }
    return result;
}

static std::optional<BackendDurableExportItem>
backend_claim(const shadow::desktop::FfiDurableExportItem& item) {
    if (!item.has_item) {
        return std::nullopt;
    }
    return BackendDurableExportItem{
        .item_id = qstring(item.item_id),
        .job_id = qstring(item.job_id),
        .photo_id = qstring(item.photo_id),
        .source_path = qstring(item.source_path),
        .output_path = native_path_input::qstring(item.output_path),
        .settings_json = qstring(item.settings_json),
        .recipe_commit_id = qstring(item.recipe_commit_id),
        .representation_id = qstring(item.representation_id),
        .recipe_snapshot_digest = qstring(item.recipe_snapshot_digest),
        .attempt_count = item.attempt_count,
    };
}

std::optional<BackendDurableExportItem>
ExportBackend::retryExportOutput(const QString& item_id, const bool destination_conflict) const {
    return backend_claim(
        session_->retry_durable_export_output(item_id.toStdString(), destination_conflict)
    );
}

std::optional<BackendDurableExportItem> ExportBackend::claimNextDurableExportItem() const {
    return backend_claim(session_->claim_next_durable_export_item());
}

class ExportBackend::RasterRun final {
  public:
    rust::Box<shadow::desktop::DurableExportRasterRun> bridge =
        shadow::desktop::new_durable_export_raster_run();
};

std::shared_ptr<ExportBackend::RasterRun> ExportBackend::beginRasterRun() const {
    return std::make_shared<RasterRun>();
}

BackendExportReceipt ExportBackend::executeDurableExportItem(
    const BackendDurableExportItem& item,
    RasterRun& raster_run,
    const std::atomic_bool* cancellation,
    const std::atomic_bool* pause
) const {
    auto& bridge = *raster_run.bridge;
    ExportRasterLookahead lookahead(cancellation, pause);
    std::uint8_t stage = 0;
    bool publication_recorded = false;
    bool rust_owns_item = false;
    try {
        // Decode the persisted settings before spending time on RAW render.
        // A malformed snapshot is a terminal item error, not a reason to
        // repeatedly render an image on every retry.
        const BackendExportOptions options =
            ExportSettingsCodec::fromDurableJson(item.settings_json);
        // A disconnected destination is retryable without spending a RAW render.
        // The actual staging and exclusive publication also check the live path.
        const QFileInfo output(item.output_path);
        if (!QFileInfo(output.absolutePath()).isDir()) {
            throw std::runtime_error(QCoreApplication::translate(
                "ExportBackend",
                "The export folder is unavailable."
            ).toStdString());
        }
        shadow::desktop::FfiDurableExportItem ffi_item;
        ffi_item.has_item = true;
        ffi_item.item_id = item.item_id.toStdString();
        ffi_item.job_id = item.job_id.toStdString();
        ffi_item.photo_id = item.photo_id.toStdString();
        ffi_item.source_path = item.source_path.toStdString();
        ffi_item.output_path = native_path_input::path(item.output_path);
        ffi_item.settings_json = item.settings_json.toStdString();
        ffi_item.recipe_commit_id = item.recipe_commit_id.toStdString();
        ffi_item.representation_id = item.representation_id.toStdString();
        ffi_item.recipe_snapshot_digest = item.recipe_snapshot_digest.toStdString();
        ffi_item.attempt_count = item.attempt_count;
        if (options.format == QStringLiteral("dng")) {
            bridge.clear();
            rust_owns_item = true;
            const auto receipt = session_->execute_durable_raw_dng_item(ffi_item);
            if (receipt.status == shadow::desktop::FfiRawDngExportStatus::OutputConflict) {
                throw ExportOutputConflict(item.output_path);
            }
            return {
                .destination_path = item.output_path,
                .width = receipt.width,
                .height = receipt.height,
                .byte_length = receipt.byte_length,
                .output_format = QStringLiteral("dng"),
                .receipt_json = qstring(receipt.receipt_json),
            };
        }

        session_->begin_durable_export_render(item.item_id.toStdString());
        stage = 1;
        const auto raster = bridge.prepare(*session_, ffi_item, options.tiff_bit_depth);

        session_->begin_durable_export_encoding(item.item_id.toStdString());
        stage = 2;

        session_->begin_durable_export_write(item.item_id.toStdString());
        stage = 3;
        qCDebug(exportPipelineLog) << "Export encoding started" << item.item_id;
        if (options.tiff_bit_depth == 8) {
            lookahead.start([this, &bridge, &item](const auto& stop) {
                const bool ready = bridge.prepare_next_photo(
                    *session_, item.job_id.toStdString(), item.photo_id.toStdString(), stop
                );
                if (ready) {
                    qCDebug(exportPipelineLog) << "Next photo raster ready during export"
                                               << item.item_id;
                }
                return ready;
            });
        }
        auto staged = stage_export_raster(raster->pixels(), item.output_path, options);
        qCDebug(exportPipelineLog) << "Export encoding finished" << item.item_id;
        auto& receipt = staged.receipt;
        auto frozen = QJsonDocument::fromJson(receipt.receipt_json.toUtf8()).object();
        frozen.insert("photoId", item.photo_id);
        frozen.insert("representationId", item.representation_id);
        frozen.insert("recipeCommitId", item.recipe_commit_id);
        frozen.insert("recipeSnapshotDigest", item.recipe_snapshot_digest);
        receipt.receipt_json =
            QString::fromUtf8(QJsonDocument(frozen).toJson(QJsonDocument::Compact));
        const auto sha256 = rust::Slice<const std::uint8_t>{
            reinterpret_cast<const std::uint8_t*>(staged.sha256.constData()),
            static_cast<std::size_t>(staged.sha256.size())
        };
        session_->record_durable_export_publication(
            item.item_id.toStdString(),
            item.attempt_count,
            receipt.output_format.toStdString(),
            receipt.byte_length,
            sha256,
            receipt.receipt_json.toStdString()
        );
        publication_recorded = true;
        if (staged.temporary->commit() != receipt.byte_length) {
            throw std::runtime_error("the export size changed after staging");
        }
        session_->finish_durable_export_publication(item.item_id.toStdString(), item.attempt_count);
        lookahead.finish();
        return std::move(staged.receipt);
    } catch (const ExportOutputConflict&) {
        lookahead.finish(true);
        bridge.clear();
        if (rust_owns_item) {
            throw;
        }
        // Preserve the immutable item for an explicit retry once its
        // destination becomes available.
        try {
            session_->pause_durable_export_conflict(item.item_id.toStdString());
        } catch (...) {
            // Leave the item in WritingTemp if the catalog itself is
            // temporarily unavailable; startup recovery will make it safe to
            // retry rather than losing the write conflict.
        }
        throw;
    } catch (const std::exception& error) {
        lookahead.finish(true);
        bridge.clear();
        if (publication_recorded) {
            // A recorded attempt may already have published its bytes.
            // Startup must compare the destination before changing its state.
            throw;
        }
        try {
            // The Preparing compare-and-swap also handles DNG errors before
            // Rust enters its first transition. Later DNG states stay owned by Rust.
            session_->fail_durable_export_item(
                item.item_id.toStdString(),
                ffi_durable_export_stage(stage),
                "desktop_export_failed",
                error.what(),
                true
            );
        } catch (...) {
            // The original renderer/encoder error remains more useful to the
            // caller. Recovery will convert any in-flight state to queued on
            // the next startup if recording the failure also failed.
        }
        throw;
    }
}

void ExportBackend::cancelDurableExportJob(const QString& job_id) const {
    session_->cancel_durable_export_job(job_id.toStdString());
}

BackendDurableExportProgress ExportBackend::durableExportProgress(const QString& job_id) const {
    const auto progress = session_->durable_export_progress(job_id.toStdString());
    return {
        .queued = progress.queued,
        .active = progress.active,
        .completed = progress.completed,
        .failed = progress.failed,
        .cancelled = progress.cancelled,
        .paused_conflict = progress.paused_conflict,
        .total = progress.total,
    };
}
