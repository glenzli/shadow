#include "codex_photo_workset.hpp"

#include <QBuffer>
#include <QDateTime>
#include <QDir>
#include <QFileInfo>
#include <QImageReader>
#include <QPainter>
#include <QSet>

#include <algorithm>
#include <cstring>
#include <stdexcept>

namespace codex_workset {
namespace {

constexpr int maximum_jpeg_bytes = 192 * 1024;

bool admit(Entry& entry, const QString& folder_prefix) {
    const QFileInfo file(entry.source);
    if (entry.decision.photo_id.isEmpty() || !file.isAbsolute() || !file.isFile())
        return false;
    entry.canonical_source = file.canonicalFilePath();
    if (entry.canonical_source.isEmpty() || !entry.canonical_source.startsWith(folder_prefix))
        return false;
    entry.bytes = file.size();
    entry.modified_ms = file.lastModified().toMSecsSinceEpoch();
    return true;
}

BackendReviewDecisionFlag selectedFlag(const QString& flag) {
    if (flag == QStringLiteral("picked"))
        return BackendReviewDecisionFlag::Picked;
    if (flag == QStringLiteral("rejected"))
        return BackendReviewDecisionFlag::Rejected;
    return BackendReviewDecisionFlag::Unflagged;
}

void addSelection(DesktopBackend& backend, const QVariantList& selection, Prepared& result) {
    QSet<QString> seen;
    for (const auto& value : selection) {
        const auto row = value.toMap();
        const auto id = row.value("photoId").toString();
        if (seen.contains(id))
            continue;
        Entry entry{
            .decision =
                {
                    .photo_id = id,
                    .head_sequence = row.value("decisionHeadSequence").toULongLong(),
                    .flag = selectedFlag(row.value("decisionFlag").toString()),
                    .rating = static_cast<std::uint8_t>(row.value("decisionRating").toUInt()),
                },
            .title = row.value("title").toString(),
            .source = row.value("sourcePath").toString(),
            .visual_handle = row.value("visualHandle").toString(),
        };
        if (row.value("isRemote").toBool() || !row.value("sourceAvailable", true).toBool()
            || row.value("representationId").toString().isEmpty() || !admit(entry, {})) {
            ++result.unavailable;
            continue;
        }
        if (!row.contains("decisionHeadSequence"))
            entry.decision = backend.reviewPhotoDecisionState(id);
        seen.insert(id);
        result.photos.append(std::move(entry));
    }
}

void addLibraryRows(
    DesktopBackend& backend,
    const Request& request,
    const QString& folder_prefix,
    Prepared& result
) {
    const auto& filter = request.filter;
    const QSet<QString> semantic(filter.semantic_keys.cbegin(), filter.semantic_keys.cend());
    const QSet<QString> categories(
        filter.smart_category_keys.cbegin(),
        filter.smart_category_keys.cend()
    );
    BackendLibraryPhotoCursor cursor;
    for (;;) {
        const auto page = backend.libraryPhotoPage(filter.filter, request.order, cursor, 512);
        for (const auto& row : page.items) {
            if ((filter.only_editable && !row.source_available)
                || filter.excluded_flag == flagName(row.decision_flag)
                || filter.excluded_color == row.color_label)
                continue;
            if (!semantic.isEmpty() || !categories.isEmpty()) {
                const auto key = row.photo_id + QChar{0x001f} + row.representation_id;
                if ((!semantic.isEmpty() && !semantic.contains(key))
                    || (!categories.isEmpty() && !categories.contains(key)))
                    continue;
            }
            Entry entry{
                .decision =
                    {row.photo_id,
                     row.decision_head_sequence,
                     row.decision_flag,
                     row.decision_rating},
                .title = row.title,
                .source = row.source_path,
                .visual_handle = row.visual_handle,
            };
            if (row.source_available && admit(entry, folder_prefix)) {
                result.photos.append(std::move(entry));
            } else if (folder_prefix.isEmpty()) {
                ++result.unavailable;
            }
        }
        if (!page.has_more)
            return;
        if (page.next_cursor.photo_id.isEmpty() || page.next_cursor.photo_id == cursor.photo_id)
            throw std::runtime_error("invalid Library continuation");
        cursor = page.next_cursor;
    }
}

QImage tile(DesktopBackend& backend, const Entry& entry, QSize bounds) {
    try {
        if (entry.visual_handle.isEmpty() || !sameSource(entry))
            return {};
        const auto visual = backend.loadReviewVisual(entry.visual_handle);
        if (visual.bytes.isEmpty() || visual.requires_frame_receipt)
            return {};
        QBuffer buffer;
        buffer.setData(visual.bytes);
        buffer.open(QIODevice::ReadOnly);
        QImageReader reader(&buffer);
        reader.setAutoTransform(true);
        const auto size = reader.size();
        if (size.isValid() && (size.width() > bounds.width() || size.height() > bounds.height()))
            reader.setScaledSize(size.scaled(bounds, Qt::KeepAspectRatio));
        auto image = reader.read();
        if (image.width() > bounds.width() || image.height() > bounds.height())
            image = image.scaled(bounds, Qt::KeepAspectRatio, Qt::SmoothTransformation);
        return sameSource(entry) ? image : QImage{};
    } catch (const std::exception&) {
        return {};
    }
}

} // namespace

Prepared prepare(DesktopBackend& backend, Request request) {
    Prepared result{.name = request.name};
    try {
        QString folder_prefix;
        if (request.source == Source::Folder) {
            const auto folder = QDir(request.location).canonicalPath();
            if (request.location.isEmpty() || folder.isEmpty())
                return {.failed = true};
            folder_prefix = folder.endsWith('/') ? folder : folder + '/';
        }
        if (request.source == Source::Album) {
            const auto albums = backend.libraryAlbums();
            const auto album =
                std::ranges::find(albums, request.location, &BackendLibraryAlbum::id);
            if (album == albums.end())
                return {.failed = true};
            result.name = album->name;
            request.filter.filter.album_id = album->id;
        }
        if (request.source == Source::Selection)
            addSelection(backend, request.selection, result);
        else
            addLibraryRows(backend, request, folder_prefix, result);
        result.index_by_photo.reserve(result.photos.size());
        for (int index = 0; index < result.photos.size(); ++index)
            result.index_by_photo.insert(result.photos.at(index).decision.photo_id, index);
        if (!result.photos.isEmpty() && request.source != Source::Album) {
            QStringList members;
            members.reserve(result.photos.size());
            for (const auto& entry : result.photos)
                members.append(entry.decision.photo_id);
            result.album_created =
                !backend.applyReviewBatch({}, result.name, members, /*record_undo=*/false)
                     .album_id.isEmpty();
        }
        return result;
    } catch (const std::exception&) {
        return {.failed = true};
    }
}

bool sameSource(const Entry& entry) {
    const QFileInfo file(entry.source);
    return file.isFile() && file.canonicalFilePath() == entry.canonical_source
           && file.size() == entry.bytes
           && file.lastModified().toMSecsSinceEpoch() == entry.modified_ms;
}

QString alias(int index) {
    return QStringLiteral("P%1").arg(index + 1);
}

QString flagName(BackendReviewDecisionFlag flag) {
    switch (flag) {
    case BackendReviewDecisionFlag::Picked:
        return QStringLiteral("picked");
    case BackendReviewDecisionFlag::Rejected:
        return QStringLiteral("rejected");
    case BackendReviewDecisionFlag::Unflagged:
        return QStringLiteral("unflagged");
    }
    return {};
}

QByteArray shareableJpeg(const QImage& source, int maximum_edge) {
    if (source.isNull())
        return {};
    auto image = source.convertToFormat(QImage::Format_RGB888);
    if (std::max(image.width(), image.height()) > maximum_edge)
        image =
            image.scaled(maximum_edge, maximum_edge, Qt::KeepAspectRatio, Qt::SmoothTransformation);
    // Copy pixels to a fresh raster so ICC, EXIF and decoder-supplied text never leave the app.
    QImage plain(image.size(), QImage::Format_RGB888);
    if (plain.isNull())
        return {};
    for (int y = 0; y < plain.height(); ++y)
        std::memcpy(
            plain.scanLine(y),
            image.constScanLine(y),
            static_cast<std::size_t>(image.width()) * 3
        );
    QByteArray bytes;
    QBuffer buffer(&bytes);
    if (!buffer.open(QIODevice::WriteOnly) || !plain.save(&buffer, "JPEG", 82)
        || bytes.size() > maximum_jpeg_bytes)
        return {};
    return bytes;
}

Sheet contactSheet(
    DesktopBackend& backend,
    const QVector<SheetEntry>& entries,
    const std::atomic_bool& cancelled
) {
    constexpr int columns = 3;
    constexpr int width = 300;
    constexpr int height = 212;
    const QSize tile_bounds(width - 12, height - 25);
    const int rows = (static_cast<int>(entries.size()) + columns - 1) / columns;
    QImage image(columns * width, rows * height, QImage::Format_RGB32);
    if (image.isNull())
        return {};
    image.fill(qRgb(22, 24, 27));
    QPainter painter(&image);
    Sheet result;
    for (int i = 0; i < entries.size(); ++i) {
        if (cancelled.load())
            return {};
        const auto& entry = entries[i];
        const auto raster = tile(backend, entry.photo, tile_bounds);
        if (raster.isNull())
            continue;
        const int x = (i % columns) * width;
        const int y = (i / columns) * height;
        painter.drawImage(
            x + (width - raster.width()) / 2,
            y + (tile_bounds.height() - raster.height()) / 2,
            raster
        );
        painter.setPen(Qt::white);
        painter.drawText(
            QRect(x, y + tile_bounds.height(), width, height - tile_bounds.height()),
            Qt::AlignCenter,
            alias(entry.workset_index)
        );
        result.pictured.append(entry.workset_index);
    }
    painter.end();
    if (!result.pictured.isEmpty() && !cancelled.load())
        result.jpeg = shareableJpeg(image, 960);
    return result;
}

} // namespace codex_workset
