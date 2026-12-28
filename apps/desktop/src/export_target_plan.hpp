#pragma once

#include "backend/export_backend.hpp"

#include <QDir>
#include <QFileInfo>
#include <QHash>
#include <QRegularExpression>
#include <QSet>
#include <QVariantList>

#include <algorithm>
#include <atomic>
#include <limits>
#include <stdexcept>
#include <utility>

// Map the frozen UI selection to queue inputs. A Review selection may already
// carry a representation id. Only a History request pins a Recipe and its
// source together, and it must never fall back to the current working copy.
struct ExportTargetPlan final {
    enum class Error {
        None,
        InvalidVersion,
        VersionRequiresRaster,
        FolderUnavailable,
        NoPhotos,
        InvalidSettings,
    };

    QVector<BackendDurableExportTarget> targets;
    Error error = Error::None;

    // The durable queue assigns consecutive positions: one complete run of
    // outputs per unique photo, in the same order as the job's recipe set.
    [[nodiscard]] static ExportTargetPlan prepareOutputs(
        const QVariantList& selection,
        const QDir& folder,
        const QVector<BackendExportOptions>& outputs,
        const std::atomic_bool* cancelled = nullptr
    ) {
        if (outputs.isEmpty()
            || selection.size() > std::numeric_limits<int>::max() / outputs.size())
            throw std::length_error("invalid export output count");
        ExportTargetPlan plan;
        plan.targets.reserve(selection.size() * outputs.size());
        QSet<QString> seen;
        QSet<QString> reserved_destinations;
        QHash<QString, qint64> next_copy_by_filename;
        for (const auto& value : selection) {
            const QVariantMap target = value.toMap();
            const QString photo = target.value(QStringLiteral("photoId")).toString();
            const QString source = target.value(QStringLiteral("sourcePath")).toString();
            const bool pinned = target.contains(QStringLiteral("recipeCommitId"))
                                || target.contains(QStringLiteral("versionName"));
            const QString commit = target.value(QStringLiteral("recipeCommitId")).toString();
            const QString representation =
                pinned ? target.value(QStringLiteral("representationId")).toString() : QString{};
            const QString version =
                target.value(QStringLiteral("versionName")).toString().trimmed();
            if (pinned) {
                if (selection.size() != 1 || photo.isEmpty() || source.isEmpty()
                    || commit.trimmed().isEmpty() || representation.trimmed().isEmpty()
                    || version.isEmpty()) {
                    return {.targets = {}, .error = Error::InvalidVersion};
                }
                if (std::any_of(outputs.cbegin(), outputs.cend(), [](const auto& output) {
                        return output.format == QStringLiteral("dng");
                    })) {
                    return {.targets = {}, .error = Error::VersionRequiresRaster};
                }
            }
            if (photo.isEmpty() || source.isEmpty() || seen.contains(photo)) {
                continue;
            }
            seen.insert(photo);
            QString stem = safe_stem(target.value(QStringLiteral("title")).toString(), source);
            if (pinned)
                stem += QStringLiteral("-") + safe_stem(version, {});
            for (const auto& output : outputs) {
                auto destination = unique_destination(
                    folder, stem, output, reserved_destinations, next_copy_by_filename, cancelled
                );
                if (destination.isEmpty())
                    return {};
                plan.targets.push_back({
                    .photo_id = photo,
                    .source_path = source,
                    .output_path = std::move(destination),
                    .recipe_commit_id = commit,
                    .representation_id = representation,
                });
            }
        }
        return plan;
    }

  private:
    [[nodiscard]] static QString safe_component(QString value) {
        static const QRegularExpression unsafe(QStringLiteral(R"([/\\:*?"<>|\x00-\x1f])"));
        return value.replace(unsafe, QStringLiteral("_"));
    }

    [[nodiscard]] static QString safe_stem(const QString& requested, const QString& source_path) {
        QString stem = requested.trimmed();
        if (stem.isEmpty()) {
            stem = QFileInfo(source_path).completeBaseName();
        }
        stem = safe_component(stem).trimmed();
        return stem.isEmpty() ? QStringLiteral("Shadow export") : stem;
    }

    [[nodiscard]] static QString bounded(QString value, qsizetype bytes) {
        value.truncate(bytes);
        if (!value.isEmpty() && value.back().isHighSurrogate())
            value.chop(1);
        while (value.toUtf8().size() > bytes)
            value.chop(value.back().isLowSurrogate() ? 2 : 1);
        return value;
    }

    [[nodiscard]] static QString unique_destination(
        const QDir& folder,
        const QString& stem,
        const BackendExportOptions& options,
        QSet<QString>& reserved_destinations,
        QHash<QString, qint64>& next_copy_by_filename,
        const std::atomic_bool* cancelled
    ) {
        const QString extension = options.format == QStringLiteral("png")   ? QStringLiteral(".png")
                                  : options.format == QStringLiteral("dng") ? QStringLiteral(".dng")
                                  : options.format == QStringLiteral("tiff")
                                      ? QStringLiteral(".tif")
                                      : QStringLiteral(".jpg");
        // Leave space for a collision number and extension on a 255-byte
        // filesystem. Both preset names and explicit suffixes are untrusted.
        constexpr qsizetype budget = 255 - 11 - 4;
        const auto suffix = bounded(safe_component(options.filename_suffix), budget - 4);
        const auto base = bounded(stem, budget - suffix.toUtf8().size()) + suffix;
        // A repeated filename continues where its last reservation ended. The exact
        // filename is the key because existing files can be case-sensitive.
        auto& copy = next_copy_by_filename[base + extension];
        if (copy == 0)
            copy = 1;
        for (;; ++copy) {
            if (cancelled && cancelled->load(std::memory_order_relaxed))
                return {};
            const auto number = copy == 1 ? QString{} : QStringLiteral("-") + QString::number(copy);
            const auto candidate = folder.filePath(base + number + extension);
            const auto key = candidate.normalized(QString::NormalizationForm_C).toCaseFolded();
            if (reserved_destinations.contains(key))
                continue;
            const QFileInfo entry(candidate);
            if (entry.exists() || entry.isSymLink())
                continue;
            reserved_destinations.insert(key);
            ++copy;
            return candidate;
        }
    }
};
