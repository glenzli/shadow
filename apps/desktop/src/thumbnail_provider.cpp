#include "thumbnail_provider.hpp"

#include "desktop_backend.hpp"
#include "review_diagnostics.hpp"
#include "review_model.hpp"
#include "review_visual_request.hpp"

#include <QBuffer>
#include <QByteArrayView>
#include <QCryptographicHash>
#include <QDebug>
#include <QElapsedTimer>
#include <QImageReader>
#include <QMetaObject>
#include <QMutexLocker>
#include <QRunnable>
#include <QSet>
#include <QThread>

#include <algorithm>
#include <cstdint>
#include <limits>
#include <utility>

namespace {

constexpr int compact_preview_edge = 384;
constexpr int gallery_preview_edge = 768;
constexpr int prefetch_limit = 96;

[[nodiscard]] bool trace_compact_import_phase(
    const ReviewVisualRequest& request, const int edge, std::atomic_uint& samples
) {
    static const bool enabled = qEnvironmentVariableIsSet("SHADOW_DESKTOP_IMPORT_PHASE_TIMING");
    return enabled && request.lifetime == ReviewVisualLifetime::Grid
        && edge > 0 && edge <= compact_preview_edge
        && samples.fetch_add(1, std::memory_order_relaxed) < 96;
}

[[nodiscard]] QString import_phase_key(const ReviewVisualRequest& request) {
    return QString::number(static_cast<qulonglong>(qHash(request.ticket)), 16);
}

class ThumbnailResponse final : public QQuickImageResponse {
  public:
    void cancel() override {
        cancelled.store(true, std::memory_order_relaxed);
    }

    [[nodiscard]] QQuickTextureFactory* textureFactory() const override {
        return image_.isNull() ? nullptr : QQuickTextureFactory::textureFactoryForImage(image_);
    }

    void complete(QImage image) {
        image_ = std::move(image);
        emit finished();
    }

    std::atomic_bool cancelled{false};

  private:
    QImage image_;
};

[[nodiscard]] std::uint32_t unsigned_dimension(const int value) noexcept {
    return value > 0 ? static_cast<std::uint32_t>(value) : 0;
}

[[nodiscard]] QString rgba8888_hash(const QImage& image) {
    QCryptographicHash hash(QCryptographicHash::Sha256);
    const qsizetype row_bytes = static_cast<qsizetype>(image.width()) * 4;
    for (int row = 0; row < image.height(); ++row) {
        hash.addData(QByteArrayView(
            reinterpret_cast<const char*>(image.constScanLine(row)),
            row_bytes
        ));
    }
    return QString::fromLatin1(hash.result().toHex());
}

// JPEG decoder-side scaling is fast, but its DCT downsampling alone can leave
// high-frequency foliage, fabric, and architecture close to the aliasing
// boundary. Decode one bounded supersampled level first, then reduce it with
// Qt's smooth resampler. The final QML texture also has mipmaps, so the GPU
// never has to sample a 1024px source straight down to a small gallery card.
constexpr int thumbnail_decode_max_edge = 2'048;
constexpr int thumbnail_supersample_factor = 2;

[[nodiscard]] QSize thumbnail_target_size(
    const QSize& source_size,
    const QSize& requested_size
) {
    if (!source_size.isValid() || !requested_size.isValid()) {
        return source_size;
    }
    const QSize requested = source_size.scaled(requested_size, Qt::KeepAspectRatio);
    if (requested.width() >= source_size.width() || requested.height() >= source_size.height()) {
        return source_size;
    }
    return requested;
}

[[nodiscard]] QSize thumbnail_decode_size(
    const QSize& source_size,
    const QSize& target_size
) {
    if (!source_size.isValid() || !target_size.isValid() || target_size == source_size) {
        return source_size;
    }
    const qint64 requested_width = static_cast<qint64>(target_size.width())
        * thumbnail_supersample_factor;
    const qint64 requested_height = static_cast<qint64>(target_size.height())
        * thumbnail_supersample_factor;
    const QSize supersampled(
        static_cast<int>(std::min<qint64>(requested_width, thumbnail_decode_max_edge)),
        static_cast<int>(std::min<qint64>(requested_height, thumbnail_decode_max_edge))
    );
    const QSize bounded = source_size.scaled(supersampled, Qt::KeepAspectRatio);
    return bounded.width() >= source_size.width() || bounded.height() >= source_size.height()
        ? source_size : bounded;
}

[[nodiscard]] QImage antialiased_thumbnail_scale(QImage image, const QSize& target_size) {
    if (image.isNull() || !target_size.isValid() || image.size() == target_size) {
        return image;
    }
    // Successive roughly-half reductions provide a real low-pass stage before
    // the final resample, rather than exposing one large high-frequency ratio
    // to a single interpolation pass.
    while (image.width() > target_size.width() * 2
           || image.height() > target_size.height() * 2) {
        const QSize next_size(
            std::max(target_size.width(), (image.width() + 1) / 2),
            std::max(target_size.height(), (image.height() + 1) / 2)
        );
        image = image.scaled(next_size, Qt::IgnoreAspectRatio, Qt::SmoothTransformation);
    }
    return image.scaled(target_size, Qt::IgnoreAspectRatio, Qt::SmoothTransformation);
}

} // namespace

ThumbnailProvider::ThumbnailProvider(
    std::shared_ptr<DesktopBackend> backend,
    const ReviewModel* model
)
    : backend_(std::move(backend)),
      model_(model) {
    // Keep compact browsing requests independent of the sharper grid layer.
    // A Retina grid upgrade can occupy a decoder while the screen still has blanks.
    thumbnail_workers_.setMaxThreadCount(3);
    large_preview_worker_.setMaxThreadCount(1);
    prefetch_workers_.setMaxThreadCount(2);
    prefetch_workers_.setThreadPriority(QThread::LowPriority);
    decoded_image_cache_.setMaxCost(192 * 1024);
}

ThumbnailProvider::~ThumbnailProvider() {
    for (const auto& request : prefetch_requests_)
        request->cancelled.store(true, std::memory_order_relaxed);
    prefetch_workers_.clear();
    prefetch_workers_.waitForDone();
    thumbnail_workers_.waitForDone();
    large_preview_worker_.waitForDone();
}

void ThumbnailProvider::prepareBrowsing(
    const QStringList& visual_sources, const int pixel_edge, const int visible_source_count
) {
    const QString prefix = QStringLiteral("image://shadow/");
    QStringList ids;
    QSet<QString> unique;
    const bool bounded_edge = pixel_edge > 0 && pixel_edge <= gallery_preview_edge;
    qsizetype visible_count = 0;
    for (qsizetype index = 0; index < visual_sources.size(); ++index) {
        if (!bounded_edge)
            break;
        if (ids.size() >= prefetch_limit)
            break;
        const QString& source = visual_sources.at(index);
        if (!source.startsWith(prefix))
            continue;
        const auto id = source.mid(prefix.size());
        if (unique.contains(id))
            continue;
        const auto request = parseReviewVisualRequest(id);
        if (!request || request->lifetime != ReviewVisualLifetime::Grid)
            continue;
        unique.insert(id);
        ids.push_back(id);
        if (index < visible_source_count)
            ++visible_count;
    }
    if (ids == prefetch_ids_ && pixel_edge == prefetch_edge_ && visible_count == prefetch_visible_count_)
        return;
    auto previous = std::exchange(prefetch_requests_, {});
    const bool same_edge = pixel_edge == prefetch_edge_;
    prefetch_ids_ = ids;
    prefetch_edge_ = pixel_edge;
    prefetch_visible_count_ = visible_count;
    for (qsizetype index = 0; index < ids.size(); ++index) {
        const auto& id = ids.at(index);
        auto request = same_edge ? previous.take(id) : nullptr;
        // The foreground owns new visible demand. Keep its overlapping
        // speculative work alive if it was already requested nearby.
        if (index < visible_count && !request)
            continue;
        prefetch_requests_.insert(
            id,
            request ? std::move(request) : std::make_shared<PrefetchRequest>()
        );
    }
    for (const auto& request : previous)
        request->cancelled.store(true, std::memory_order_relaxed);
    // Reorder queued work for the newest view. Loads shared by both views keep
    // going, and take priority in cache before the next view asks for them.
    prefetch_workers_.clear();

    const QSize requested_size{pixel_edge, pixel_edge};
    for (qsizetype index = visible_count; index < ids.size(); ++index) {
        const auto& id = ids.at(index);
        const auto job = prefetch_requests_.value(id);
        if (job->started.load(std::memory_order_relaxed))
            continue;
        prefetch_workers_.start(QRunnable::create([this, id, requested_size, job] {
            if (job->cancelled.load(std::memory_order_relaxed)
                || job->started.exchange(true, std::memory_order_relaxed))
                return;
            const auto request = parseReviewVisualRequest(id);
            if (!request || !cachedImage(*request, requested_size).isNull())
                return;
            if (!loadImage(id, nullptr, requested_size, &job->cancelled).isNull())
                ReviewDiagnostics::instance().count(ReviewDiagnostics::Counter::ThumbnailPrefetched);
            else if (!job->cancelled.load(std::memory_order_relaxed))
                job->started.store(false, std::memory_order_relaxed);
        }));
    }
}

QQuickImageResponse* ThumbnailProvider::requestImageResponse(
    const QString& id, const QSize& requested_size
) {
    auto* response = new ThumbnailResponse();
    const auto request = parseReviewVisualRequest(id);
    const int edge = std::max(requested_size.width(), requested_size.height());
    static std::atomic_uint traced_requests{0};
    if (request && trace_compact_import_phase(*request, edge, traced_requests)) {
        QElapsedTimer clock;
        clock.start();
        qInfo().noquote() << "Import thumbnail admitted" << import_phase_key(*request)
                          << clock.msecsSinceReference();
    }
    if (request && request->lifetime == ReviewVisualLifetime::Grid) {
        QImage cached = cachedImage(*request, requested_size);
        if (!cached.isNull()) {
            ReviewDiagnostics::instance().count(ReviewDiagnostics::Counter::ThumbnailCacheHit);
            QMetaObject::invokeMethod(response, [response, cached = std::move(cached)]() mutable {
                response->complete(response->cancelled.load(std::memory_order_relaxed)
                                       ? QImage{} : std::move(cached));
            }, Qt::QueuedConnection);
            return response;
        }
    }
    const bool compact = edge > 0 && edge <= compact_preview_edge;
    auto& pool = compact ? thumbnail_workers_ : large_preview_worker_;
    // A user opening a full preview should jump ahead of pending grid upgrades.
    const int priority = edge > gallery_preview_edge || edge <= 0 ? 1 : 0;
    pool.start(QRunnable::create([this, id, requested_size, response] {
        response->complete(loadImage(id, nullptr, requested_size, &response->cancelled));
    }), priority);
    return response;
}

QImage ThumbnailProvider::cachedImage(
    const ReviewVisualRequest& request, const QSize& requested_size
) {
    const auto key = cacheKey(request, requested_size);
    const QMutexLocker lock(&decoded_image_cache_mutex_);
    const auto* cached = decoded_image_cache_.object(key);
    return cached ? *cached : QImage{};
}

QString ThumbnailProvider::cacheKey(
    const ReviewVisualRequest& request,
    const QSize& requested_size
) {
    const QString lifetime_key =
        request.lifetime == ReviewVisualLifetime::Grid
        ? QStringLiteral("grid")
        : QStringLiteral("comparison:") + QString::number(request.generation);
    return request.ticket + QLatin1Char(':') + lifetime_key
        + QLatin1Char(':') + QString::number(requested_size.width())
        + QLatin1Char('x') + QString::number(requested_size.height());
}

int ThumbnailProvider::imageCacheCost(const QImage& image) noexcept {
    const qsizetype bytes = image.sizeInBytes();
    const qsizetype kibibytes = std::max<qsizetype>(1, bytes / 1024);
    return kibibytes > std::numeric_limits<int>::max()
        ? std::numeric_limits<int>::max() : static_cast<int>(kibibytes);
}

QImage ThumbnailProvider::requestImage(
    const QString& id,
    QSize* size,
    const QSize& requested_size
) {
    return loadImage(id, size, requested_size, nullptr);
}

QImage ThumbnailProvider::loadImage(
    const QString& id, QSize* size, const QSize& requested_size,
    const std::atomic_bool* cancelled
) {
    auto& diagnostics = ReviewDiagnostics::instance();
    const bool diagnose = diagnostics.enabled();
    if (size != nullptr) {
        *size = {};
    }
    const auto request = parseReviewVisualRequest(id);
    if (!request) {
        return {};
    }
    const int requested_edge = std::max(requested_size.width(), requested_size.height());
    static std::atomic_uint traced_loads{0};
    const bool trace_phase = trace_compact_import_phase(*request, requested_edge, traced_loads);
    QElapsedTimer clock;
    if (diagnose || trace_phase)
        clock.start();
    const auto generation_is_current = [this, &request, cancelled]() {
        return (cancelled == nullptr || !cancelled->load(std::memory_order_relaxed))
            && (!request->requiresCurrentGeneration() || model_->isGenerationCurrent(request->generation));
    };
    if (!generation_is_current()) {
        return {};
    }
    const QString cache_key = cacheKey(*request, requested_size);
    const QImage cached_image = cachedImage(*request, requested_size);
    if (!cached_image.isNull()) {
        if (size != nullptr) {
            *size = cached_image.size();
        }
        diagnostics.count(ReviewDiagnostics::Counter::ThumbnailCacheHit);
        return cached_image;
    }

    BackendReviewVisual payload;
    try {
        payload = backend_->loadReviewVisual(request->ticket);
    } catch (const std::exception&) {
        diagnostics.failure(ReviewDiagnostics::Failure::ThumbnailLoad);
        return {};
    }
    if (payload.requires_frame_receipt != request->requiresFrameReceipt()) {
        diagnostics.failure(ReviewDiagnostics::Failure::ThumbnailReceipt);
        return {};
    }
    if (!generation_is_current()) {
        return {};
    }
    if (payload.bytes.isEmpty()) {
        diagnostics.failure(ReviewDiagnostics::Failure::ThumbnailLoad);
        return {};
    }

    const qint64 load_ms = diagnose || trace_phase ? clock.elapsed() : 0;
    diagnostics.record(ReviewDiagnostics::Stage::ThumbnailLoad, load_ms);
    QBuffer buffer;
    buffer.setData(payload.bytes);
    buffer.open(QIODevice::ReadOnly);
    QImageReader reader(&buffer);
    reader.setAutoTransform(true);
    const QSize original_size = reader.size();
    const QSize target_size = thumbnail_target_size(original_size, requested_size);
    const bool browsing = request->lifetime == ReviewVisualLifetime::Grid
        && requested_edge > 0 && requested_edge <= gallery_preview_edge;
    const QSize decode_size = browsing ? target_size : thumbnail_decode_size(original_size, target_size);
    if (decode_size.isValid() && decode_size != original_size) {
        reader.setScaledSize(decode_size);
    }
    QImage image = reader.read();
    if (image.isNull()) {
        diagnostics.failure(ReviewDiagnostics::Failure::ThumbnailDecode);
        return {};
    }
    if (!generation_is_current()) {
        return {};
    }
    // Do the final reduction after decoding. This is deliberately before the
    // decoded-image LRU so scroll/scale reuse returns the same antialiased
    // pixels instead of reintroducing per-frame sampling artifacts.
    const QSize effective_target = thumbnail_target_size(image.size(), requested_size);
    image = antialiased_thumbnail_scale(std::move(image), effective_target);
    if (image.isNull()) {
        diagnostics.failure(ReviewDiagnostics::Failure::ThumbnailDecode);
        return {};
    }
    if (!generation_is_current()) {
        return {};
    }
    const qint64 decode_ms = diagnose || trace_phase ? clock.elapsed() - load_ms : 0;
    diagnostics.record(ReviewDiagnostics::Stage::ThumbnailDecode, decode_ms, requested_edge);
    if (trace_phase)
        qInfo().noquote() << "Import thumbnail decoded" << import_phase_key(*request)
                          << clock.msecsSinceReference() << load_ms << decode_ms;

    if (payload.requires_frame_receipt) {
        image = image.convertToFormat(QImage::Format_RGBA8888);
        if (image.isNull()) {
            diagnostics.failure(ReviewDiagnostics::Failure::ThumbnailDecode);
            return {};
        }
        try {
            backend_->reportReviewVisualFrame(
                request->ticket,
                QString::fromLatin1(qVersion()),
                unsigned_dimension(requested_size.width()),
                unsigned_dimension(requested_size.height()),
                unsigned_dimension(image.width()),
                unsigned_dimension(image.height()),
                rgba8888_hash(image)
            );
        } catch (const std::exception&) {
            diagnostics.failure(ReviewDiagnostics::Failure::ThumbnailReceipt);
            return {};
        }
        if (!generation_is_current()) {
            return {};
        }
    }

    if (size != nullptr) {
        *size = image.size();
    }
    {
        const QMutexLocker lock(&decoded_image_cache_mutex_);
        decoded_image_cache_.insert(
            cache_key,
            new QImage(image),
            imageCacheCost(image)
        );
    }
    return image;
}
