#pragma once

#include <QCache>
#include <QHash>
#include <QMutex>
#include <QQuickImageProvider>
#include <QStringList>
#include <QThreadPool>

#include <atomic>
#include <memory>

class DesktopBackend;
class ReviewModel;
struct ReviewVisualRequest;

class ThumbnailProvider final : public QQuickAsyncImageProvider {
    Q_OBJECT

public:
    ThumbnailProvider(std::shared_ptr<DesktopBackend> backend, const ReviewModel* model);
    ~ThumbnailProvider() override;

    [[nodiscard]] QQuickImageResponse* requestImageResponse(
        const QString& id, const QSize& requested_size
    ) override;
    [[nodiscard]] QImage requestImage(
        const QString& id,
        QSize* size,
        const QSize& requested_size
    ) override;

    Q_INVOKABLE void prepareBrowsing(
        const QStringList& visual_sources, int pixel_edge, int visible_source_count
    );

private:
  struct PrefetchRequest {
      std::atomic_bool cancelled{false};
      std::atomic_bool started{false};
  };

    [[nodiscard]] QImage loadImage(
        const QString& id, QSize* size, const QSize& requested_size,
        const std::atomic_bool* cancelled
    );
    [[nodiscard]] static QString cacheKey(
        const ReviewVisualRequest& request,
        const QSize& requested_size
    );
    [[nodiscard]] static int imageCacheCost(const QImage& image) noexcept;
    [[nodiscard]] QImage cachedImage(
        const ReviewVisualRequest& request, const QSize& requested_size
    );

    std::shared_ptr<DesktopBackend> backend_;
    const ReviewModel* model_;
    // Qt can call requestImage concurrently. Keep an explicit decoded-image
    // LRU above the persistent JPEG proxy cache so gallery resizing/scrolling
    // never repeatedly decodes the same on-disk preview.
    QCache<QString, QImage> decoded_image_cache_;
    QMutex decoded_image_cache_mutex_;
    QThreadPool thumbnail_workers_;
    QThreadPool large_preview_worker_;
    QThreadPool prefetch_workers_;
    QStringList prefetch_ids_;
    int prefetch_edge_ = 0;
    qsizetype prefetch_visible_count_ = 0;
    QHash<QString, std::shared_ptr<PrefetchRequest>> prefetch_requests_;
};
