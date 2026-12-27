#include "review_model.hpp"

#include "review_visual_request.hpp"

#include <QBitArray>
#include <QSet>
#include <QVariant>

#include <algorithm>
#include <utility>

namespace {

[[nodiscard]] bool is_decision_flag(const QString& flag) {
    return flag == QStringLiteral("unflagged") || flag == QStringLiteral("picked")
           || flag == QStringLiteral("rejected");
}

[[nodiscard]] bool is_color_label(const QString& color_label) {
    return color_label == QStringLiteral("none") || color_label == QStringLiteral("red")
           || color_label == QStringLiteral("yellow") || color_label == QStringLiteral("green")
           || color_label == QStringLiteral("blue") || color_label == QStringLiteral("purple");
}

[[nodiscard]] bool has_unique_stable_keys(const QVector<ReviewItem>& items) {
    QSet<QString> keys;
    keys.reserve(items.size());
    for (const auto& item : items) {
        if (item.photo_id.isEmpty() || keys.contains(item.photo_id)) {
            return false;
        }
        keys.insert(item.photo_id);
    }
    return true;
}

[[nodiscard]] bool needs_layout_reorder(
    const QVector<ReviewItem>& current,
    const QVector<ReviewItem>& desired,
    const QHash<QString, qsizetype>& current_rows,
    const QSet<QString>& desired_keys
) {
    // Each individual move can synchronously update visible Qt Quick delegates.
    // Count the moves in the incremental reconciliation without simulating them.
    constexpr int maximum_individual_moves = 8;
    if (current.size() <= maximum_individual_moves)
        return false;
    QBitArray placed(current.size());
    qsizetype first_remaining = 0;
    int moves = 0;
    for (const auto& item : desired) {
        const auto existing = current_rows.constFind(item.photo_id);
        if (existing == current_rows.cend())
            continue;
        while (first_remaining < current.size()
               && (placed.testBit(first_remaining)
                   || !desired_keys.contains(current.at(first_remaining).photo_id))) {
            ++first_remaining;
        }
        if (*existing != first_remaining && ++moves > maximum_individual_moves)
            return true;
        placed.setBit(*existing);
    }
    return false;
}

[[nodiscard]] bool presentation_before(
    const ReviewItem& left,
    const ReviewItem& right,
    const ReviewModel::PresentationSortKey key,
    const bool descending
) {
    int comparison = 0;
    if (key == ReviewModel::PresentationSortKey::Name) {
        comparison = QString::compare(left.title, right.title, Qt::CaseInsensitive);
    } else {
        const bool left_has_capture = left.captured_at_unix_seconds != 0;
        const bool right_has_capture = right.captured_at_unix_seconds != 0;
        if (left_has_capture != right_has_capture) {
            return left_has_capture;
        }
        if (left.captured_at_unix_seconds < right.captured_at_unix_seconds) {
            comparison = -1;
        } else if (left.captured_at_unix_seconds > right.captured_at_unix_seconds) {
            comparison = 1;
        }
    }
    if (comparison == 0) {
        comparison = QString::compare(left.photo_id, right.photo_id, Qt::CaseSensitive);
    }
    return descending ? comparison > 0 : comparison < 0;
}

void append_role(QList<int>& roles, const int role) {
    if (!roles.contains(role)) {
        roles.append(role);
    }
}

[[nodiscard]] QList<int> changed_roles(const ReviewItem& current, const ReviewItem& replacement) {
    QList<int> roles;
    if (current.photo_id != replacement.photo_id) {
        append_role(roles, ReviewModel::PhotoIdRole);
    }
    if (current.representation_id != replacement.representation_id) {
        append_role(roles, ReviewModel::RepresentationIdRole);
    }
    if (current.representation_count != replacement.representation_count) {
        append_role(roles, ReviewModel::RepresentationCountRole);
    }
    if (current.source_location_count != replacement.source_location_count) {
        append_role(roles, ReviewModel::SourceLocationCountRole);
    }
    if (current.has_raw_representation != replacement.has_raw_representation) {
        append_role(roles, ReviewModel::HasRawRepresentationRole);
    }
    if (current.has_raster_representation != replacement.has_raster_representation) {
        append_role(roles, ReviewModel::HasRasterRepresentationRole);
    }
    if (current.location_id != replacement.location_id) {
        append_role(roles, ReviewModel::LocationIdRole);
    }
    if (current.visual_handle != replacement.visual_handle) {
        append_role(roles, ReviewModel::VisualHandleRole);
        append_role(roles, ReviewModel::VisualSourceRole);
    }
    if (current.visual_source_override != replacement.visual_source_override) {
        append_role(roles, ReviewModel::VisualSourceRole);
    }
    if (current.visual_auto_transform != replacement.visual_auto_transform) {
        append_role(roles, ReviewModel::VisualAutoTransformRole);
    }
    if (current.is_remote != replacement.is_remote) {
        append_role(roles, ReviewModel::IsRemoteRole);
    }
    if (current.remote_offline != replacement.remote_offline) {
        append_role(roles, ReviewModel::RemoteOfflineRole);
    }
    if (current.remote_original_cached != replacement.remote_original_cached) {
        append_role(roles, ReviewModel::RemoteOriginalCachedRole);
    }
    if (current.remote_connection_id != replacement.remote_connection_id) {
        append_role(roles, ReviewModel::RemoteConnectionIdRole);
    }
    if (current.remote_server_id != replacement.remote_server_id) {
        append_role(roles, ReviewModel::RemoteServerIdRole);
    }
    if (current.remote_photo_id != replacement.remote_photo_id) {
        append_role(roles, ReviewModel::RemotePhotoIdRole);
    }
    if (current.remote_representation_id != replacement.remote_representation_id) {
        append_role(roles, ReviewModel::RemoteRepresentationIdRole);
    }
    if (current.remote_preview_unavailable_reason
        != replacement.remote_preview_unavailable_reason) {
        append_role(roles, ReviewModel::RemotePreviewUnavailableReasonRole);
        append_role(roles, ReviewModel::VisualErrorRole);
    }
    if (current.local_backing_photo_id != replacement.local_backing_photo_id) {
        append_role(roles, ReviewModel::LocalBackingPhotoIdRole);
    }
    if (current.local_backing_representation_id != replacement.local_backing_representation_id) {
        append_role(roles, ReviewModel::LocalBackingRepresentationIdRole);
    }
    if (current.title != replacement.title) {
        append_role(roles, ReviewModel::TitleRole);
    }
    if (current.source_path != replacement.source_path) {
        append_role(roles, ReviewModel::SourcePathRole);
    }
    if (current.source_available != replacement.source_available) {
        append_role(roles, ReviewModel::SourceAvailableRole);
    }
    if (current.visual_role != replacement.visual_role) {
        append_role(roles, ReviewModel::VisualRole);
    }
    if (current.has_visual != replacement.has_visual) {
        append_role(roles, ReviewModel::VisualErrorRole);
        append_role(roles, ReviewModel::VisualSourceRole);
    }
    if (current.visual_width != replacement.visual_width) {
        append_role(roles, ReviewModel::VisualWidthRole);
    }
    if (current.visual_height != replacement.visual_height) {
        append_role(roles, ReviewModel::VisualHeightRole);
    }
    if (current.has_metadata != replacement.has_metadata)
        append_role(roles, ReviewModel::HasMetadataRole);
    if (current.metadata_schema_version != replacement.metadata_schema_version)
        append_role(roles, ReviewModel::MetadataSchemaVersionRole);
    if (current.camera_make != replacement.camera_make)
        append_role(roles, ReviewModel::CameraMakeRole);
    if (current.camera_model != replacement.camera_model)
        append_role(roles, ReviewModel::CameraModelRole);
    if (current.lens_make != replacement.lens_make)
        append_role(roles, ReviewModel::LensMakeRole);
    if (current.lens_model != replacement.lens_model)
        append_role(roles, ReviewModel::LensModelRole);
    if (current.captured_at_unix_seconds != replacement.captured_at_unix_seconds)
        append_role(roles, ReviewModel::CapturedAtUnixSecondsRole);
    if (current.capture_day != replacement.capture_day)
        append_role(roles, ReviewModel::CaptureDayRole);
    if (current.place_name != replacement.place_name)
        append_role(roles, ReviewModel::PlaceNameRole);
    if (current.iso_speed != replacement.iso_speed)
        append_role(roles, ReviewModel::IsoSpeedRole);
    if (current.exposure_time_seconds != replacement.exposure_time_seconds)
        append_role(roles, ReviewModel::ExposureTimeSecondsRole);
    if (current.aperture_f_number != replacement.aperture_f_number)
        append_role(roles, ReviewModel::ApertureFNumberRole);
    if (current.focal_length_mm != replacement.focal_length_mm)
        append_role(roles, ReviewModel::FocalLengthMmRole);
    if (current.focal_length_35mm != replacement.focal_length_35mm)
        append_role(roles, ReviewModel::FocalLength35mmRole);
    if (current.raw_width != replacement.raw_width)
        append_role(roles, ReviewModel::RawWidthRole);
    if (current.raw_height != replacement.raw_height)
        append_role(roles, ReviewModel::RawHeightRole);
    if (current.image_width != replacement.image_width)
        append_role(roles, ReviewModel::ImageWidthRole);
    if (current.image_height != replacement.image_height)
        append_role(roles, ReviewModel::ImageHeightRole);
    if (current.has_orientation != replacement.has_orientation)
        append_role(roles, ReviewModel::HasOrientationRole);
    if (current.orientation != replacement.orientation)
        append_role(roles, ReviewModel::OrientationRole);
    if (current.has_coordinates != replacement.has_coordinates)
        append_role(roles, ReviewModel::HasCoordinatesRole);
    if (current.latitude_degrees != replacement.latitude_degrees)
        append_role(roles, ReviewModel::LatitudeRole);
    if (current.longitude_degrees != replacement.longitude_degrees)
        append_role(roles, ReviewModel::LongitudeRole);
    if (current.has_altitude != replacement.has_altitude)
        append_role(roles, ReviewModel::HasAltitudeRole);
    if (current.altitude_meters != replacement.altitude_meters)
        append_role(roles, ReviewModel::AltitudeMetersRole);
    if (current.sensor_bits != replacement.sensor_bits)
        append_role(roles, ReviewModel::SensorBitsRole);
    if (current.cfa_pattern != replacement.cfa_pattern)
        append_role(roles, ReviewModel::CfaPatternRole);
    if (current.dng_version != replacement.dng_version)
        append_role(roles, ReviewModel::DngVersionRole);
    if (current.has_technical_observation != replacement.has_technical_observation) {
        append_role(roles, ReviewModel::HasTechnicalObservationRole);
    }
    if (current.technical_input_width != replacement.technical_input_width) {
        append_role(roles, ReviewModel::TechnicalInputWidthRole);
    }
    if (current.technical_input_height != replacement.technical_input_height) {
        append_role(roles, ReviewModel::TechnicalInputHeightRole);
    }
    if (current.technical_preprocessing_version != replacement.technical_preprocessing_version) {
        append_role(roles, ReviewModel::TechnicalPreprocessingVersionRole);
    }
    if (current.technical_implementation_version != replacement.technical_implementation_version) {
        append_role(roles, ReviewModel::TechnicalImplementationVersionRole);
    }
    if (current.mean_luma != replacement.mean_luma) {
        append_role(roles, ReviewModel::MeanLumaRole);
    }
    if (current.p01_luma != replacement.p01_luma) {
        append_role(roles, ReviewModel::P01LumaRole);
    }
    if (current.p50_luma != replacement.p50_luma) {
        append_role(roles, ReviewModel::P50LumaRole);
    }
    if (current.p99_luma != replacement.p99_luma) {
        append_role(roles, ReviewModel::P99LumaRole);
    }
    if (current.near_black_fraction != replacement.near_black_fraction) {
        append_role(roles, ReviewModel::NearBlackFractionRole);
    }
    if (current.near_white_fraction != replacement.near_white_fraction) {
        append_role(roles, ReviewModel::NearWhiteFractionRole);
    }
    if (current.laplacian_variance != replacement.laplacian_variance) {
        append_role(roles, ReviewModel::LaplacianVarianceRole);
    }
    if (current.edge_energy != replacement.edge_energy) {
        append_role(roles, ReviewModel::EdgeEnergyRole);
    }
    if (current.decision_head_sequence != replacement.decision_head_sequence) {
        append_role(roles, ReviewModel::DecisionHeadSequenceRole);
    }
    if (current.decision_flag != replacement.decision_flag) {
        append_role(roles, ReviewModel::DecisionFlagRole);
    }
    if (current.decision_rating != replacement.decision_rating) {
        append_role(roles, ReviewModel::DecisionRatingRole);
    }
    if (current.liked != replacement.liked) {
        append_role(roles, ReviewModel::LikedRole);
    }
    if (current.color_label != replacement.color_label) {
        append_role(roles, ReviewModel::ColorLabelRole);
    }
    if (current.library_state_updated_at_ms != replacement.library_state_updated_at_ms) {
        append_role(roles, ReviewModel::LibraryStateUpdatedAtMsRole);
    }
    if (current.has_development_edits != replacement.has_development_edits) {
        append_role(roles, ReviewModel::HasDevelopmentEditsRole);
    }
    return roles;
}

} // namespace

ReviewModel::ReviewModel(QObject* parent) : QAbstractListModel(parent) {}

int ReviewModel::rowCount(const QModelIndex& parent) const {
    if (parent.isValid()) {
        return 0;
    }
    return static_cast<int>(items_.size());
}

QVariant ReviewModel::data(const QModelIndex& index, const int role) const {
    if (!index.isValid() || index.row() < 0 || index.row() >= items_.size()) {
        return {};
    }
    const auto& item = items_.at(index.row());
    switch (role) {
    case PhotoIdRole:
        return item.photo_id;
    case RepresentationIdRole:
        return item.representation_id;
    case RepresentationCountRole:
        return QVariant::fromValue(item.representation_count);
    case SourceLocationCountRole:
        return QVariant::fromValue(item.source_location_count);
    case HasRawRepresentationRole:
        return item.has_raw_representation;
    case HasRasterRepresentationRole:
        return item.has_raster_representation;
    case LocationIdRole:
        return item.location_id;
    case VisualHandleRole:
        return item.visual_handle;
    case TitleRole:
        return item.title;
    case SourcePathRole:
        return item.source_path;
    case SourceAvailableRole:
        return item.source_available;
    case VisualRole:
        return item.visual_role;
    case VisualErrorRole:
        if (item.has_visual) {
            return QString{};
        }
        return item.is_remote && !item.remote_preview_unavailable_reason.isEmpty()
                   ? item.remote_preview_unavailable_reason
                   : QStringLiteral("visual pending");
    case VisualWidthRole:
        return QVariant::fromValue(item.visual_width);
    case VisualHeightRole:
        return QVariant::fromValue(item.visual_height);
    case VisualSourceRole:
        if (!item.has_visual) {
            return QString{};
        }
        if (!item.visual_source_override.isEmpty()) {
            return item.visual_source_override;
        }
        return reviewVisualSource(
            item.visual_handle,
            generation_.load(std::memory_order_acquire),
            ReviewVisualLifetime::Grid
        );
    case VisualAutoTransformRole:
        return item.visual_auto_transform;
    case HasMetadataRole:
        return item.has_metadata;
    case MetadataSchemaVersionRole:
        return QVariant::fromValue(item.metadata_schema_version);
    case CameraMakeRole:
        return item.camera_make;
    case CameraModelRole:
        return item.camera_model;
    case LensMakeRole:
        return item.lens_make;
    case LensModelRole:
        return item.lens_model;
    case CapturedAtUnixSecondsRole:
        return QVariant::fromValue(item.captured_at_unix_seconds);
    case CaptureDayRole:
        return item.capture_day;
    case PlaceNameRole:
        return item.place_name;
    case IsoSpeedRole:
        return item.iso_speed;
    case ExposureTimeSecondsRole:
        return item.exposure_time_seconds;
    case ApertureFNumberRole:
        return item.aperture_f_number;
    case FocalLengthMmRole:
        return item.focal_length_mm;
    case FocalLength35mmRole:
        return item.focal_length_35mm;
    case RawWidthRole:
        return QVariant::fromValue(item.raw_width);
    case RawHeightRole:
        return QVariant::fromValue(item.raw_height);
    case ImageWidthRole:
        return QVariant::fromValue(item.image_width);
    case ImageHeightRole:
        return QVariant::fromValue(item.image_height);
    case HasOrientationRole:
        return item.has_orientation;
    case OrientationRole:
        return item.orientation;
    case HasCoordinatesRole:
        return item.has_coordinates;
    case LatitudeRole:
        return item.latitude_degrees;
    case LongitudeRole:
        return item.longitude_degrees;
    case HasAltitudeRole:
        return item.has_altitude;
    case AltitudeMetersRole:
        return item.altitude_meters;
    case SensorBitsRole:
        return QVariant::fromValue(item.sensor_bits);
    case CfaPatternRole:
        return item.cfa_pattern;
    case DngVersionRole:
        return item.dng_version;
    case HasTechnicalObservationRole:
        return item.has_technical_observation;
    case TechnicalInputWidthRole:
        return QVariant::fromValue(item.technical_input_width);
    case TechnicalInputHeightRole:
        return QVariant::fromValue(item.technical_input_height);
    case TechnicalPreprocessingVersionRole:
        return item.technical_preprocessing_version;
    case TechnicalImplementationVersionRole:
        return item.technical_implementation_version;
    case MeanLumaRole:
        return item.mean_luma;
    case P01LumaRole:
        return item.p01_luma;
    case P50LumaRole:
        return item.p50_luma;
    case P99LumaRole:
        return item.p99_luma;
    case NearBlackFractionRole:
        return item.near_black_fraction;
    case NearWhiteFractionRole:
        return item.near_white_fraction;
    case LaplacianVarianceRole:
        return item.laplacian_variance;
    case EdgeEnergyRole:
        return item.edge_energy;
    case DecisionHeadSequenceRole:
        return QVariant::fromValue(item.decision_head_sequence);
    case DecisionFlagRole:
        return item.decision_flag;
    case DecisionRatingRole:
        return item.decision_rating;
    case LikedRole:
        return item.liked;
    case ColorLabelRole:
        return item.color_label;
    case LibraryStateUpdatedAtMsRole:
        return QVariant::fromValue(item.library_state_updated_at_ms);
    case HasDevelopmentEditsRole:
        return item.has_development_edits;
    case IsRemoteRole:
        return item.is_remote;
    case RemoteOfflineRole:
        return item.remote_offline;
    case RemoteOriginalCachedRole:
        return item.remote_original_cached;
    case RemoteConnectionIdRole:
        return item.remote_connection_id;
    case RemoteServerIdRole:
        return item.remote_server_id;
    case RemotePhotoIdRole:
        return item.remote_photo_id;
    case RemoteRepresentationIdRole:
        return item.remote_representation_id;
    case RemotePreviewUnavailableReasonRole:
        return item.remote_preview_unavailable_reason;
    case LocalBackingPhotoIdRole:
        return item.local_backing_photo_id;
    case LocalBackingRepresentationIdRole:
        return item.local_backing_representation_id;
    default:
        return {};
    }
}

QHash<int, QByteArray> ReviewModel::roleNames() const {
    return {
        {PhotoIdRole, "photoId"},
        {RepresentationIdRole, "representationId"},
        {RepresentationCountRole, "representationCount"},
        {SourceLocationCountRole, "sourceLocationCount"},
        {HasRawRepresentationRole, "hasRawRepresentation"},
        {HasRasterRepresentationRole, "hasRasterRepresentation"},
        {LocationIdRole, "locationId"},
        {VisualHandleRole, "visualHandle"},
        {TitleRole, "title"},
        {SourcePathRole, "sourcePath"},
        {SourceAvailableRole, "sourceAvailable"},
        {VisualRole, "visualRole"},
        {VisualErrorRole, "visualError"},
        {VisualWidthRole, "visualWidth"},
        {VisualHeightRole, "visualHeight"},
        {VisualSourceRole, "visualSource"},
        {VisualAutoTransformRole, "visualAutoTransform"},
        {HasMetadataRole, "hasMetadata"},
        {MetadataSchemaVersionRole, "metadataSchemaVersion"},
        {CameraMakeRole, "cameraMake"},
        {CameraModelRole, "cameraModel"},
        {LensMakeRole, "lensMake"},
        {LensModelRole, "lensModel"},
        {CapturedAtUnixSecondsRole, "capturedAtUnixSeconds"},
        {CaptureDayRole, "captureDay"},
        {PlaceNameRole, "placeName"},
        {IsoSpeedRole, "isoSpeed"},
        {ExposureTimeSecondsRole, "exposureTimeSeconds"},
        {ApertureFNumberRole, "apertureFNumber"},
        {FocalLengthMmRole, "focalLengthMm"},
        {FocalLength35mmRole, "focalLength35mm"},
        {RawWidthRole, "rawWidth"},
        {RawHeightRole, "rawHeight"},
        {ImageWidthRole, "imageWidth"},
        {ImageHeightRole, "imageHeight"},
        {HasOrientationRole, "hasOrientation"},
        {OrientationRole, "orientation"},
        {HasCoordinatesRole, "hasCoordinates"},
        {LatitudeRole, "latitude"},
        {LongitudeRole, "longitude"},
        {HasAltitudeRole, "hasAltitude"},
        {AltitudeMetersRole, "altitudeMeters"},
        {SensorBitsRole, "sensorBits"},
        {CfaPatternRole, "cfaPattern"},
        {DngVersionRole, "dngVersion"},
        {HasTechnicalObservationRole, "hasTechnicalObservation"},
        {TechnicalInputWidthRole, "technicalInputWidth"},
        {TechnicalInputHeightRole, "technicalInputHeight"},
        {TechnicalPreprocessingVersionRole, "technicalPreprocessingVersion"},
        {TechnicalImplementationVersionRole, "technicalImplementationVersion"},
        {MeanLumaRole, "meanLuma"},
        {P01LumaRole, "p01Luma"},
        {P50LumaRole, "p50Luma"},
        {P99LumaRole, "p99Luma"},
        {NearBlackFractionRole, "nearBlackFraction"},
        {NearWhiteFractionRole, "nearWhiteFraction"},
        {LaplacianVarianceRole, "laplacianVariance"},
        {EdgeEnergyRole, "edgeEnergy"},
        {DecisionHeadSequenceRole, "decisionHeadSequence"},
        {DecisionFlagRole, "decisionFlag"},
        {DecisionRatingRole, "decisionRating"},
        {LikedRole, "liked"},
        {ColorLabelRole, "colorLabel"},
        {LibraryStateUpdatedAtMsRole, "libraryStateUpdatedAtMs"},
        {HasDevelopmentEditsRole, "hasDevelopmentEdits"},
        {IsRemoteRole, "isRemote"},
        {RemoteOriginalCachedRole, "remoteOriginalCached"},
        {RemoteOfflineRole, "remoteOffline"},
        {RemoteConnectionIdRole, "remoteConnectionId"},
        {RemoteServerIdRole, "remoteServerId"},
        {RemotePhotoIdRole, "remotePhotoId"},
        {RemoteRepresentationIdRole, "remoteRepresentationId"},
        {RemotePreviewUnavailableReasonRole, "remotePreviewUnavailableReason"},
        {LocalBackingPhotoIdRole, "localBackingPhotoId"},
        {LocalBackingRepresentationIdRole, "localBackingRepresentationId"},
    };
}

void ReviewModel::replace(QVector<ReviewItem> items, const quint64 generation) {
    beginResetModel();
    items_ = std::move(items);
    rebuildPhotoIndex();
    generation_.store(generation, std::memory_order_release);
    endResetModel();
}

void ReviewModel::rebuildPhotoIndex() {
    row_by_photo_id_.clear();
    row_by_photo_id_.reserve(items_.size());
    photo_index_valid_ = true;
    for (qsizetype row = 0; row < items_.size(); ++row) {
        const QString& photo_id = items_.at(row).photo_id;
        if (photo_id.isEmpty() || row_by_photo_id_.contains(photo_id)) {
            photo_index_valid_ = false;
        }
        row_by_photo_id_.insert(photo_id, row);
    }
}

std::optional<qsizetype> ReviewModel::rowForPhoto(const QString& photo_id) const {
    if (photo_index_valid_) {
        const auto found = row_by_photo_id_.constFind(photo_id);
        if (found == row_by_photo_id_.cend()) {
            return std::nullopt;
        }
        return *found;
    }
    for (qsizetype row = 0; row < items_.size(); ++row) {
        if (items_.at(row).photo_id == photo_id) {
            return row;
        }
    }
    return std::nullopt;
}

void ReviewModel::setGeneration(const quint64 generation) {
    // Only comparison requests depend on the query generation. Grid visuals
    // change through their signed artifact ticket during snapshot reconciliation.
    generation_.store(generation, std::memory_order_release);
}

void ReviewModel::append(QVector<ReviewItem> items) {
    if (items.isEmpty()) {
        return;
    }
    const auto first = items_.size();
    const auto last = first + items.size() - 1;
    beginInsertRows({}, static_cast<int>(first), static_cast<int>(last));
    items_.append(std::move(items));
    for (qsizetype row = first; row <= last; ++row) {
        const QString& photo_id = items_.at(row).photo_id;
        if (photo_id.isEmpty() || row_by_photo_id_.contains(photo_id)) {
            photo_index_valid_ = false;
        }
        row_by_photo_id_.insert(photo_id, row);
    }
    endInsertRows();
}

void ReviewModel::updateRow(const qsizetype row, ReviewItem&& replacement) {
    const auto roles = changed_roles(items_.at(row), replacement);
    if (roles.isEmpty())
        return;
    items_[row] = std::move(replacement);
    const auto changed = index(static_cast<int>(row), 0);
    emit dataChanged(changed, changed, roles);
}

bool ReviewModel::appendSnapshot(
    QVector<ReviewItem> items,
    const quint64 generation,
    const bool allow_existing
) {
    if (!isGenerationCurrent(generation) || !photo_index_valid_ || !has_unique_stable_keys(items)) {
        return false;
    }
    for (const auto& item : items) {
        if (!allow_existing && row_by_photo_id_.contains(item.photo_id)) {
            return false;
        }
    }
    if (allow_existing) {
        // Source metadata can move a photo across a live keyset cursor. Update its existing
        // row in place and append only new identities; a concurrent import cannot duplicate it.
        QVector<ReviewItem> additions;
        for (auto& item : items) {
            const auto row = rowForPhoto(item.photo_id);
            if (!row) {
                additions.push_back(std::move(item));
                continue;
            }
            updateRow(*row, std::move(item));
        }
        append(std::move(additions));
        return true;
    }
    append(std::move(items));
    return true;
}

bool ReviewModel::reconcileSnapshot(QVector<ReviewItem> items, const quint64 generation) {
    if (!isGenerationCurrent(generation) || !photo_index_valid_ || !has_unique_stable_keys(items)) {
        return false;
    }
    if (items_.isEmpty()) {
        append(std::move(items));
        return true;
    }

    QSet<QString> desired_keys;
    desired_keys.reserve(items.size());
    for (const auto& item : items) {
        desired_keys.insert(item.photo_id);
    }
    const bool use_layout = needs_layout_reorder(items_, items, row_by_photo_id_, desired_keys);

    // Structural signals may synchronously ask for a decision. Fall back to
    // the current vector until the index reflects the new ordering.
    photo_index_valid_ = false;
    qsizetype row = items_.size();
    while (row > 0) {
        --row;
        if (desired_keys.contains(items_.at(row).photo_id)) {
            continue;
        }

        const qsizetype last = row;
        while (row > 0 && !desired_keys.contains(items_.at(row - 1).photo_id)) {
            --row;
        }
        const qsizetype first = row;
        beginRemoveRows({}, static_cast<int>(first), static_cast<int>(last));
        items_.remove(first, last - first + 1);
        endRemoveRows();
    }

    if (use_layout) {
        reconcileLayout(std::move(items));
        return true;
    }

    for (qsizetype target_row = 0; target_row < items.size(); ++target_row) {
        auto& desired = items[target_row];
        if (target_row >= items_.size() || items_.at(target_row).photo_id != desired.photo_id) {
            const auto existing = std::find_if(
                items_.cbegin() + std::min(target_row, items_.size()),
                items_.cend(),
                [&desired](const ReviewItem& candidate) {
                    return candidate.photo_id == desired.photo_id;
                }
            );
            if (existing == items_.cend()) {
                beginInsertRows({}, static_cast<int>(target_row), static_cast<int>(target_row));
                items_.insert(target_row, std::move(desired));
                endInsertRows();
                continue;
            }

            const qsizetype source_row = existing - items_.cbegin();
            beginMoveRows(
                {},
                static_cast<int>(source_row),
                static_cast<int>(source_row),
                {},
                static_cast<int>(target_row)
            );
            items_.move(source_row, target_row);
            endMoveRows();
        }

        updateRow(target_row, std::move(desired));
    }
    rebuildPhotoIndex();
    return true;
}

void ReviewModel::reconcileLayout(QVector<ReviewItem> desired) {
    rebuildPhotoIndex();
    QVector<ReviewItem> additions;
    for (const auto& item : desired) {
        if (!row_by_photo_id_.contains(item.photo_id))
            additions.push_back(item);
    }
    append(std::move(additions));

    // Publish a single permutation for the retained membership. Preserve old
    // role data through the layout change so proxies can process the exact
    // role updates at the new indexes, including any change in filter status.
    QVector<ReviewItem> ordered;
    ordered.reserve(desired.size());
    QVector<int> destination_by_row(items_.size());
    for (qsizetype row = 0; row < desired.size(); ++row) {
        const auto source = row_by_photo_id_.value(desired.at(row).photo_id);
        ordered.push_back(items_.at(source));
        destination_by_row[source] = static_cast<int>(row);
    }
    emit layoutAboutToBeChanged({}, QAbstractItemModel::VerticalSortHint);
    // Proxies can create persistent indexes in their about-to-change handler.
    const auto previous = persistentIndexList();
    items_.swap(ordered);
    rebuildPhotoIndex();
    QModelIndexList moved;
    moved.reserve(previous.size());
    for (const auto& old : previous)
        moved.push_back(index(destination_by_row.at(old.row()), old.column()));
    changePersistentIndexList(previous, moved);
    emit layoutChanged({}, QAbstractItemModel::VerticalSortHint);

    for (qsizetype row = 0; row < desired.size(); ++row)
        updateRow(row, std::move(desired[row]));
}

bool ReviewModel::reconcilePrefixSnapshot(QVector<ReviewItem> items, const quint64 generation) {
    if (!isGenerationCurrent(generation) || !photo_index_valid_ || !has_unique_stable_keys(items)) {
        return false;
    }

    QSet<QString> prefix_keys;
    prefix_keys.reserve(items.size());
    for (const auto& item : items) {
        prefix_keys.insert(item.photo_id);
    }

    items.reserve(items.size() + items_.size());
    for (const auto& existing : items_) {
        if (!prefix_keys.contains(existing.photo_id)) {
            items.push_back(existing);
        }
    }
    return reconcileSnapshot(std::move(items), generation);
}

bool ReviewModel::replaceRemoteItems(QVector<ReviewItem> items) {
    if (items.isEmpty()
        && std::none_of(items_.cbegin(), items_.cend(), [](const ReviewItem& item) {
               return item.is_remote;
           })) {
        // A local page sets its own order, including the stable window during import.
        return true;
    }
    if (!has_unique_stable_keys(items)
        || std::any_of(items.cbegin(), items.cend(), [](const ReviewItem& item) {
               return !item.is_remote;
           })) {
        return false;
    }

    QSet<QString> local_keys;
    local_keys.reserve(items_.size());
    for (const auto& item : items_) {
        if (!item.is_remote) {
            local_keys.insert(item.photo_id);
        }
    }
    if (std::any_of(items.cbegin(), items.cend(), [&local_keys](const ReviewItem& item) {
            return local_keys.contains(item.photo_id);
        })) {
        return false;
    }

    QVector<ReviewItem> merged;
    merged.reserve(local_keys.size() + items.size());
    for (const auto& existing : items_) {
        if (!existing.is_remote) {
            merged.push_back(existing);
        }
    }
    merged.append(std::move(items));
    std::sort(
        merged.begin(),
        merged.end(),
        [this](const ReviewItem& left, const ReviewItem& right) {
            return presentation_before(
                left,
                right,
                presentation_sort_key_,
                presentation_sort_descending_
            );
        }
    );
    return reconcileSnapshot(std::move(merged), generation_.load(std::memory_order_acquire));
}

void ReviewModel::setPresentationOrder(const PresentationSortKey key, const bool descending) {
    if (presentation_sort_key_ == key && presentation_sort_descending_ == descending) {
        return;
    }
    presentation_sort_key_ = key;
    presentation_sort_descending_ = descending;
    if (items_.size() < 2) {
        return;
    }
    QVector<ReviewItem> ordered = items_;
    std::sort(
        ordered.begin(),
        ordered.end(),
        [this](const ReviewItem& left, const ReviewItem& right) {
            return presentation_before(
                left,
                right,
                presentation_sort_key_,
                presentation_sort_descending_
            );
        }
    );
    (void)reconcileSnapshot(std::move(ordered), generation_.load(std::memory_order_acquire));
}

bool ReviewModel::isGenerationCurrent(const quint64 generation) const noexcept {
    return generation_.load(std::memory_order_acquire) == generation;
}

int ReviewModel::rowOfPhoto(const QString& photo_id, const QString& representation_id) const {
    if (photo_id.isEmpty() || representation_id.isEmpty()) {
        return -1;
    }
    if (photo_index_valid_) {
        const auto row = rowForPhoto(photo_id);
        return row && items_.at(*row).representation_id == representation_id
                   ? static_cast<int>(*row)
                   : -1;
    }
    for (qsizetype row = 0; row < items_.size(); ++row) {
        const auto& item = items_.at(row);
        if (item.photo_id == photo_id && item.representation_id == representation_id) {
            return static_cast<int>(row);
        }
    }
    return -1;
}

QString ReviewModel::visualSourceFor(const QString& ticket) const {
    return reviewVisualSource(
        ticket,
        generation_.load(std::memory_order_acquire),
        ReviewVisualLifetime::Comparison
    );
}

QString ReviewModel::gridVisualSourceFor(const QString& ticket) const {
    return reviewVisualSource(
        ticket,
        generation_.load(std::memory_order_acquire),
        ReviewVisualLifetime::Grid
    );
}

std::optional<ReviewDecisionValue> ReviewModel::decisionFor(const QString& photo_id) const {
    const auto row = rowForPhoto(photo_id);
    if (!row) {
        return std::nullopt;
    }
    const auto& item = items_.at(*row);
    return ReviewDecisionValue{
        .head_sequence = item.decision_head_sequence,
        .flag = item.decision_flag,
        .rating = item.decision_rating,
    };
}

std::optional<ReviewLibraryStateValue> ReviewModel::libraryStateFor(const QString& photo_id) const {
    const auto row = rowForPhoto(photo_id);
    if (!row) {
        return std::nullopt;
    }
    const auto& item = items_.at(*row);
    return ReviewLibraryStateValue{
        .liked = item.liked,
        .color_label = item.color_label,
        .updated_at_ms = item.library_state_updated_at_ms,
    };
}

QVector<ReviewLocalSourceProbe> ReviewModel::localSourceProbes() const {
    QVector<ReviewLocalSourceProbe> probes;
    probes.reserve(items_.size());
    for (const auto& item : items_) {
        if (item.is_remote || item.photo_id.isEmpty() || item.location_id.isEmpty()
            || item.source_path.isEmpty()) {
            continue;
        }
        probes.push_back({
            .photo_id = item.photo_id,
            .location_id = item.location_id,
            .source_path = item.source_path,
        });
    }
    return probes;
}

bool ReviewModel::applyLocalSourceAvailability(
    const QVector<ReviewLocalSourceAvailability>& observations
) {
    QHash<QString, ReviewLocalSourceAvailability> by_photo;
    by_photo.reserve(observations.size());
    for (const auto& observation : observations) {
        if (observation.source.photo_id.isEmpty() || observation.source.location_id.isEmpty()
            || observation.source.source_path.isEmpty()) {
            continue;
        }
        by_photo.insert(observation.source.photo_id, observation);
    }

    bool any_changed = false;
    for (qsizetype row = 0; row < items_.size(); ++row) {
        auto& item = items_[row];
        if (item.is_remote) {
            continue;
        }
        const auto observation = by_photo.constFind(item.photo_id);
        if (observation == by_photo.cend() || observation->source.location_id != item.location_id
            || observation->source.source_path != item.source_path
            || observation->available == item.source_available) {
            continue;
        }
        item.source_available = observation->available;
        const QModelIndex changed = index(static_cast<int>(row), 0);
        emit dataChanged(changed, changed, {SourceAvailableRole});
        emit localSourceAvailabilityChanged(item.photo_id, item.source_available);
        any_changed = true;
    }
    return any_changed;
}

bool ReviewModel::updateDecision(
    const QString& photo_id,
    const quint64 head_sequence,
    const QString& flag,
    const int rating
) {
    if (photo_id.isEmpty() || !is_decision_flag(flag) || rating < 0 || rating > 5) {
        return false;
    }
    const auto indexed_row = photo_index_valid_ ? rowForPhoto(photo_id) : std::nullopt;
    if (photo_index_valid_ && !indexed_row) {
        return false;
    }
    const qsizetype first_row = indexed_row.value_or(0);
    const qsizetype last_row = indexed_row ? *indexed_row + 1 : items_.size();
    bool found = false;
    for (qsizetype row = first_row; row < last_row; ++row) {
        auto& item = items_[row];
        if (item.photo_id != photo_id) {
            continue;
        }
        found = true;
        if (item.decision_head_sequence == head_sequence && item.decision_flag == flag
            && item.decision_rating == rating) {
            continue;
        }
        item.decision_head_sequence = head_sequence;
        item.decision_flag = flag;
        item.decision_rating = rating;
        const QModelIndex changed = index(static_cast<int>(row), 0);
        emit dataChanged(
            changed,
            changed,
            {DecisionHeadSequenceRole, DecisionFlagRole, DecisionRatingRole}
        );
    }
    return found;
}

bool ReviewModel::updateLibraryState(
    const QString& photo_id,
    const bool liked,
    const QString& color_label,
    const std::int64_t updated_at_ms
) {
    if (photo_id.isEmpty() || !is_color_label(color_label)) {
        return false;
    }
    const auto indexed_row = photo_index_valid_ ? rowForPhoto(photo_id) : std::nullopt;
    if (photo_index_valid_ && !indexed_row) {
        return false;
    }
    const qsizetype first_row = indexed_row.value_or(0);
    const qsizetype last_row = indexed_row ? *indexed_row + 1 : items_.size();
    bool any_changed = false;
    for (qsizetype row = first_row; row < last_row; ++row) {
        auto& item = items_[row];
        if (item.photo_id != photo_id) {
            continue;
        }
        const bool state_changed = item.liked != liked || item.color_label != color_label
                                   || item.library_state_updated_at_ms != updated_at_ms;
        if (!state_changed) {
            continue;
        }
        item.liked = liked;
        item.color_label = color_label;
        item.library_state_updated_at_ms = updated_at_ms;
        const QModelIndex changed_index = index(static_cast<int>(row), 0);
        emit dataChanged(
            changed_index,
            changed_index,
            {LikedRole, ColorLabelRole, LibraryStateUpdatedAtMsRole}
        );
        any_changed = true;
    }
    return any_changed;
}
