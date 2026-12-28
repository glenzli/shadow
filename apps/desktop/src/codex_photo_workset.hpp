#pragma once

#include "desktop_backend.hpp"
#include "people_scope_controller.hpp"

#include <QHash>
#include <QImage>
#include <QVariantList>

#include <atomic>

namespace codex_workset {

enum class Source { Selection, Filter, Folder, Album };

struct Entry final {
    BackendReviewDecisionState decision;
    QString title;
    QString source;
    QString canonical_source;
    QString visual_handle;
    qint64 bytes = 0;
    qint64 modified_ms = 0;
};

struct Request final {
    Source source;
    QString name;
    QVariantList selection;
    PeopleScopeSnapshot filter;
    BackendLibraryPhotoOrder order;
    QString location;
};

struct Prepared final {
    QString name;
    bool album_created = false;
    bool failed = false;
    int unavailable = 0;
    QVector<Entry> photos;
    QHash<QString, int> index_by_photo;
};

struct Sheet final {
    QByteArray jpeg;
    QList<int> pictured;
};

struct SheetEntry final {
    int workset_index;
    Entry photo;
};

[[nodiscard]] Prepared prepare(DesktopBackend& backend, Request request);
[[nodiscard]] bool sameSource(const Entry& entry);
[[nodiscard]] QString alias(int index);
[[nodiscard]] QString flagName(BackendReviewDecisionFlag flag);
[[nodiscard]] QByteArray shareableJpeg(const QImage& source, int maximum_edge);
[[nodiscard]] Sheet contactSheet(
    DesktopBackend& backend,
    const QVector<SheetEntry>& entries,
    const std::atomic_bool& cancelled
);

} // namespace codex_workset
