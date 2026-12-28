#include "review_library_query_coordinator.hpp"

#include "review_decision_coordinator.hpp"
#include "review_diagnostics.hpp"

#include <QtConcurrentRun>

#include <algorithm>
#include <initializer_list>
#include <limits>
#include <stdexcept>
#include <utility>

namespace {

constexpr std::uint32_t REVIEW_PAGE_SIZE = 96;
constexpr int FILTER_QUERY_DEBOUNCE_MS = 120;

[[nodiscard]] LocalizedUiMessage query_message(
    const char* const source,
    const std::initializer_list<LocalizedUiArgument> arguments = {}
) {
    return {"ReviewController", source, arguments};
}

[[nodiscard]] bool valid_continuation_cursor(
    const BackendLibraryPhotoOrder order,
    const BackendLibraryPhotoCursor& cursor
) {
    if (cursor.photo_id.isEmpty()) {
        return false;
    }
    switch (order) {
    case BackendLibraryPhotoOrder::CaptureTimeDescending:
    case BackendLibraryPhotoOrder::CaptureTimeAscending:
        return cursor.file_name.isEmpty();
    case BackendLibraryPhotoOrder::FileNameAscending:
    case BackendLibraryPhotoOrder::FileNameDescending:
        return !cursor.has_capture_time && !cursor.file_name.isEmpty();
    }
    return false;
}

} // namespace

ReviewLibraryQueryCoordinator::ReviewLibraryQueryCoordinator(
    Operations operations,
    ReviewModel& model,
    QObject* parent
) : QObject(parent), operations_(std::move(operations)), model_(&model) {
    if (!operations_.page || !operations_.count) {
        throw std::invalid_argument("all Review Library query operations are required");
    }
    model_->replace({}, generation_);
    debounce_timer_.setInterval(FILTER_QUERY_DEBOUNCE_MS);
    debounce_timer_.setSingleShot(true);
    debounce_timer_.setTimerType(Qt::CoarseTimer);
    connect(&debounce_timer_, &QTimer::timeout, this, &ReviewLibraryQueryCoordinator::beginReset);
    connect(
        &page_watcher_,
        &QFutureWatcher<PageTaskResult>::finished,
        this,
        &ReviewLibraryQueryCoordinator::finishPage
    );
    connect(
        &count_watcher_,
        &QFutureWatcher<CountTaskResult>::finished,
        this,
        &ReviewLibraryQueryCoordinator::finishCount
    );
}

ReviewLibraryQueryCoordinator::~ReviewLibraryQueryCoordinator() {
    debounce_timer_.stop();
    page_watcher_.waitForFinished();
    count_watcher_.waitForFinished();
}

bool ReviewLibraryQueryCoordinator::busy() const noexcept {
    return model_->rowCount() == 0 && (scan_running_ || page_running_ || terminal_refresh_active_);
}

bool ReviewLibraryQueryCoordinator::refreshing() const noexcept {
    return page_reset_running_ || terminal_refresh_active_;
}

bool ReviewLibraryQueryCoordinator::loadingMore() const noexcept {
    return page_running_ && active_page_kind_ == PageKind::Append && model_->rowCount() > 0;
}

bool ReviewLibraryQueryCoordinator::pageRunning() const noexcept {
    return page_running_;
}

bool ReviewLibraryQueryCoordinator::hasMore() const noexcept {
    return has_more_;
}

bool ReviewLibraryQueryCoordinator::keepsUnloadedSelection() const noexcept {
    return keep_unloaded_selection_;
}

void ReviewLibraryQueryCoordinator::stopKeepingUnloadedSelection() noexcept {
    keep_unloaded_selection_ = false;
}

int ReviewLibraryQueryCoordinator::itemCount() const noexcept {
    return boundedCount(total_items_);
}

quint64 ReviewLibraryQueryCoordinator::totalItems() const noexcept {
    return total_items_;
}

quint64 ReviewLibraryQueryCoordinator::generation() const noexcept {
    return generation_;
}

LocalizedUiMessage ReviewLibraryQueryCoordinator::statusMessage() const {
    return status_message_;
}

void ReviewLibraryQueryCoordinator::setDecisionReconciler(DecisionReconciler reconciler) {
    decision_reconciler_ = std::move(reconciler);
}

void ReviewLibraryQueryCoordinator::setScanRunning(const bool running) {
    if (scan_running_ == running) {
        return;
    }
    scan_running_ = running;
    if (!running) {
        missing_visible_previews_.clear();
    }
    emit workStateChanged();
    if (!scan_running_ && !page_running_) {
        requestReadyStatus();
    }
}

void ReviewLibraryQueryCoordinator::setMissingVisiblePreviews(const QStringList& photo_ids) {
    if (!scan_running_) {
        return;
    }
    auto visible = photo_ids.mid(0, REVIEW_PAGE_SIZE);
    visible.removeDuplicates();
    visible.removeIf([this](const QString& id) { return !model_->containsPhoto(id); });
    missing_visible_previews_ = std::move(visible);
}

void ReviewLibraryQueryCoordinator::setDecisionBusy(const bool busy) {
    if (decision_busy_ == busy) {
        return;
    }
    decision_busy_ = busy;
    if (decision_busy_ || page_running_)
        return;
    if (reset_pending_ && !debounce_timer_.isActive()) {
        beginReset();
    } else if (!reset_pending_ && append_pending_) {
        append_pending_ = false;
        if (has_more_)
            startPage(PageKind::Append);
    }
}

void ReviewLibraryQueryCoordinator::clearForImportStart() {
    debounce_timer_.stop();
    reset_pending_ = false;
    terminal_refresh_active_ = false;
    append_pending_ = false;
    missing_visible_previews_.clear();
    retained_import_window_ = true;
    initial_import_visual_pending_ = model_->rowCount() == 0;
    setHasMore(false);
    emit workStateChanged();
}

void ReviewLibraryQueryCoordinator::finishImport() {
    // A completed import can replace the membership of Recent Imports.
    if (requested_filter_.recent_imports || requested_filter_ != active_filter_)
        stopKeepingUnloadedSelection();
    queueReset(
        requested_filter_,
        requested_order_,
        std::max<int>(REVIEW_PAGE_SIZE, model_->rowCount()),
        true
    );
}

void ReviewLibraryQueryCoordinator::requestReset(
    BackendLibraryPhotoFilter filter,
    const BackendLibraryPhotoOrder order,
    const int target_rows,
    const bool retain_import_window
) {
    stopKeepingUnloadedSelection();
    queueReset(std::move(filter), order, target_rows, retain_import_window);
}

void ReviewLibraryQueryCoordinator::requestReorder(
    BackendLibraryPhotoFilter filter,
    const BackendLibraryPhotoOrder order
) {
    // A queued filter reset may still have the old rows on screen. Sorting
    // must not treat those rows as belonging to the newly requested scope.
    keep_unloaded_selection_ = active_filter_presented_ && filter == active_filter_
                               && (!reset_pending_ || keep_unloaded_selection_);
    queueReset(std::move(filter), order, REVIEW_PAGE_SIZE, false);
}

void ReviewLibraryQueryCoordinator::refreshLoadedProjection(
    BackendLibraryPhotoFilter filter,
    const BackendLibraryPhotoOrder order
) {
    requestReset(std::move(filter), order, model_->rowCount());
}

void ReviewLibraryQueryCoordinator::queueReset(
    BackendLibraryPhotoFilter filter,
    const BackendLibraryPhotoOrder order,
    const int target_rows,
    const bool retain_import_window
) {
    request_clock_.start();
    debounce_timer_.stop();
    requested_filter_ = std::move(filter);
    requested_order_ = order;
    terminal_refresh_active_ = !scan_running_;
    reset_pending_ = true;
    append_pending_ = false;
    reset_target_rows_ = std::max<int>(REVIEW_PAGE_SIZE, target_rows);
    retained_import_window_ = retain_import_window;
    emit workStateChanged();
    if (page_running_ || decision_busy_) {
        return;
    }
    beginReset();
}

void ReviewLibraryQueryCoordinator::scheduleReset(
    BackendLibraryPhotoFilter filter,
    const BackendLibraryPhotoOrder order
) {
    stopKeepingUnloadedSelection();
    request_clock_.start();
    requested_filter_ = std::move(filter);
    requested_order_ = order;
    reset_pending_ = true;
    append_pending_ = false;
    reset_target_rows_ = REVIEW_PAGE_SIZE;
    retained_import_window_ = false;
    debounce_timer_.start();
}

bool ReviewLibraryQueryCoordinator::loadMore(const bool admitted) {
    if (!admitted || !has_more_ || refreshing() || decision_busy_) {
        return false;
    }
    if (page_running_) {
        if (active_page_kind_ != PageKind::StreamingPrefix) {
            return false;
        }
        append_pending_ = true;
        return true;
    }
    startPage(PageKind::Append);
    return true;
}

bool ReviewLibraryQueryCoordinator::refreshStreamingPrefix(const bool admitted) {
    if (!admitted || page_running_ || decision_busy_) {
        return false;
    }
    startPage(PageKind::StreamingPrefix);
    return true;
}

ReviewLibraryQueryCoordinator::PageTaskResult ReviewLibraryQueryCoordinator::runPageTask(
    Operations operations,
    BackendLibraryPhotoFilter filter,
    const BackendLibraryPhotoOrder order,
    BackendLibraryPhotoCursor cursor,
    const quint64 generation,
    const quint64 request_id,
    const PageKind kind,
    const int target_rows,
    QSet<QString> loaded_photo_ids,
    QStringList missing_visible_previews
) {
    QElapsedTimer clock;
    clock.start();
    PageTaskResult result;
    result.generation = generation;
    result.request_id = request_id;
    result.kind = kind;
    try {
        const bool refresh_window =
            kind == PageKind::StreamingPrefix
            || (kind == PageKind::InitialReset && target_rows > static_cast<int>(REVIEW_PAGE_SIZE));
        BackendLibraryPhotoCursor next = std::move(cursor);
        QSet<QString> received;
        const bool fill_new_rows = kind == PageKind::Append && !loaded_photo_ids.isEmpty();
        int new_rows = 0;
        do {
            const auto remaining = std::max<qsizetype>(
                1,
                target_rows - (fill_new_rows ? new_rows : result.page.items.size())
            );
            const auto limit = refresh_window || fill_new_rows
                                   ? std::min<std::uint32_t>(
                                         REVIEW_PAGE_SIZE,
                                         static_cast<std::uint32_t>(remaining)
                                     )
                                   : REVIEW_PAGE_SIZE;
            auto page = operations.page(filter, order, next, limit);
            if (page.has_more
                && (page.items.isEmpty() || !valid_continuation_cursor(order, page.next_cursor)
                    || page.next_cursor.photo_id == next.photo_id)) {
                throw std::invalid_argument("the page exposed an invalid continuation cursor");
            }
            for (auto& item : page.items) {
                if (received.contains(item.photo_id)) {
                    if (!refresh_window && !fill_new_rows) {
                        throw std::invalid_argument("the page contained duplicate photo ids");
                    }
                    continue;
                }
                received.insert(item.photo_id);
                if (!loaded_photo_ids.contains(item.photo_id)) {
                    ++new_rows;
                }
                result.page.items.push_back(std::move(item));
            }
            result.page.has_more = page.has_more;
            result.page.next_cursor = std::move(page.next_cursor);
            next = result.page.next_cursor;
        } while (result.page.has_more
                 && ((refresh_window && result.page.items.size() < target_rows)
                     || (fill_new_rows && new_rows < static_cast<int>(REVIEW_PAGE_SIZE))));

        // A newly catalogued photo can push a retained visible row outside the prefix.
        // Resolve only those omissions, without extending the cursor or changing membership.
        missing_visible_previews.removeIf([&](const QString& id) {
            return received.contains(id)
                   || (filter.has_photo_ids && !filter.photo_ids.contains(id));
        });
        if (!missing_visible_previews.isEmpty()) {
            filter.has_photo_ids = true;
            filter.photo_ids = std::move(missing_visible_previews);
            try {
                auto previews = operations.page(
                    filter,
                    order,
                    {},
                    static_cast<std::uint32_t>(filter.photo_ids.size())
                );
                previews.items.removeIf([&](const BackendReviewItem& item) {
                    return !item.has_visual || item.visual_handle.isEmpty()
                           || item.decision_rating > 5
                           || !filter.photo_ids.removeOne(item.photo_id);
                });
                result.visible_previews = std::move(previews.items);
            } catch (const std::exception&) {
                // A preview lookup cannot fail a successful import page.
            }
        }
    } catch (const std::exception& error) {
        result.error = QString::fromUtf8(error.what());
    }
    result.backend_ms = clock.elapsed();
    return result;
}

ReviewLibraryQueryCoordinator::CountTaskResult ReviewLibraryQueryCoordinator::runCountTask(
    Operations operations,
    BackendLibraryPhotoFilter filter,
    const quint64 generation,
    const quint64 request_id
) {
    CountTaskResult result;
    result.generation = generation;
    result.request_id = request_id;
    try {
        result.count = operations.count(filter);
    } catch (const std::exception& error) {
        result.error = QString::fromUtf8(error.what());
    }
    return result;
}

QVector<ReviewItem> ReviewLibraryQueryCoordinator::reviewItems(QVector<BackendReviewItem> source) {
    QVector<ReviewItem> items;
    items.reserve(source.size());
    for (auto& item : source) {
        items.push_back({
            .photo_id = std::move(item.photo_id),
            .representation_id = std::move(item.representation_id),
            .representation_count = item.representation_count,
            .source_location_count = item.source_location_count,
            .has_raw_representation = item.has_raw_representation,
            .has_raster_representation = item.has_raster_representation,
            .location_id = std::move(item.location_id),
            .visual_handle = std::move(item.visual_handle),
            .decision_head_sequence = item.decision_head_sequence,
            .decision_flag = review_decision_flag_name(item.decision_flag),
            .decision_rating = static_cast<int>(item.decision_rating),
            .liked = item.liked,
            .color_label = std::move(item.color_label),
            .library_state_updated_at_ms = item.library_state_updated_at_ms,
            .has_development_edits = item.has_development_edits,
            .title = std::move(item.title),
            .source_path = std::move(item.source_path),
            .source_available = item.source_available,
            .visual_role = std::move(item.visual_role),
            .visual_width = item.visual_width,
            .visual_height = item.visual_height,
            .has_visual = item.has_visual,
            .has_metadata = item.has_metadata,
            .camera_make = std::move(item.camera_make),
            .camera_model = std::move(item.camera_model),
            .lens_make = std::move(item.lens_make),
            .lens_model = std::move(item.lens_model),
            .captured_at_unix_seconds = item.captured_at_unix_seconds,
            .capture_day = std::move(item.capture_day),
            .place_name = std::move(item.place_name),
            .iso_speed = item.iso_speed,
            .exposure_time_seconds = item.exposure_time_seconds,
            .aperture_f_number = item.aperture_f_number,
            .focal_length_mm = item.focal_length_mm,
            .focal_length_35mm = item.focal_length_35mm,
            .raw_width = item.raw_width,
            .raw_height = item.raw_height,
            .sensor_bits = item.sensor_bits,
            .cfa_pattern = std::move(item.cfa_pattern),
            .dng_version = std::move(item.dng_version),
            .has_technical_observation = item.has_technical_observation,
            .technical_input_width = item.technical_input_width,
            .technical_input_height = item.technical_input_height,
            .technical_preprocessing_version = std::move(item.technical_preprocessing_version),
            .technical_implementation_version = std::move(item.technical_implementation_version),
            .mean_luma = item.mean_luma,
            .p01_luma = item.p01_luma,
            .p50_luma = item.p50_luma,
            .p99_luma = item.p99_luma,
            .near_black_fraction = item.near_black_fraction,
            .near_white_fraction = item.near_white_fraction,
            .laplacian_variance = item.laplacian_variance,
            .edge_energy = item.edge_energy,
        });
    }
    return items;
}

int ReviewLibraryQueryCoordinator::boundedCount(const quint64 count) noexcept {
    return static_cast<int>(
        std::min<quint64>(count, static_cast<quint64>(std::numeric_limits<int>::max()))
    );
}

void ReviewLibraryQueryCoordinator::beginReset() {
    if (page_running_ || decision_busy_) {
        reset_pending_ = true;
        return;
    }
    missing_visible_previews_.clear();
    reset_pending_ = false;
    if (requested_filter_ != active_filter_)
        active_filter_presented_ = false;
    active_filter_ = requested_filter_;
    active_order_ = requested_order_;
    ++generation_;
    if (generation_ == 0) {
        ++generation_;
    }
    model_->setGeneration(generation_);
    next_cursor_ = {};
    setHasMore(false);
    if (!scan_running_) {
        terminal_refresh_active_ = true;
    }
    emit queryStarted(active_filter_, generation_);
    startPage(PageKind::InitialReset);
}

void ReviewLibraryQueryCoordinator::startPage(const PageKind kind) {
    if (page_running_ || decision_busy_) {
        return;
    }
    const bool reset = kind != PageKind::Append;
    QSet<QString> loaded_photo_ids;
    if (kind == PageKind::Append && (scan_running_ || retained_import_window_)) {
        for (int row = 0; row < model_->rowCount(); ++row) {
            loaded_photo_ids.insert(
                model_->data(model_->index(row, 0), ReviewModel::PhotoIdRole).toString()
            );
        }
    }
    active_page_kind_ = kind;
    page_running_ = true;
    page_reset_running_ = kind == PageKind::InitialReset;
    active_page_request_id_ = ++page_request_id_;
    emit workStateChanged();
    if (kind == PageKind::InitialReset) {
        emit resetPresentationStarted();
    } else {
        requestReadyStatus();
    }
    page_watcher_.setFuture(
        QtConcurrent::run(
            runPageTask,
            operations_,
            active_filter_,
            active_order_,
            reset ? BackendLibraryPhotoCursor{} : next_cursor_,
            generation_,
            active_page_request_id_,
            kind,
            kind == PageKind::StreamingPrefix ? std::max<int>(REVIEW_PAGE_SIZE, model_->rowCount())
            : kind == PageKind::Append        ? static_cast<int>(REVIEW_PAGE_SIZE)
                                              : reset_target_rows_,
            std::move(loaded_photo_ids),
            kind == PageKind::StreamingPrefix && !initial_import_visual_pending_
                ? missing_visible_previews_ : QStringList{}
        )
    );
}

void ReviewLibraryQueryCoordinator::finishPage() {
    QElapsedTimer projection_clock;
    projection_clock.start();
    PageTaskResult result = page_watcher_.result();
    auto& diagnostics = ReviewDiagnostics::instance();
    diagnostics.record(
        ReviewDiagnostics::Stage::PageBackend,
        result.backend_ms,
        static_cast<int>(result.page.items.size())
    );
    page_running_ = false;
    page_reset_running_ = false;
    const bool accepted = !reset_pending_ && result.generation == generation_
                          && result.request_id == active_page_request_id_;
    const auto continue_pending = [this]() {
        emit workStateChanged();
        if (reset_pending_ && !debounce_timer_.isActive()) {
            beginReset();
        }
    };
    if (!accepted) {
        diagnostics.count(ReviewDiagnostics::Counter::StalePage);
        continue_pending();
        return;
    }

    const auto finish_failure = [this, &result, &continue_pending](const QString& error) {
        ReviewDiagnostics::instance().failure(ReviewDiagnostics::Failure::Page);
        if (result.kind == PageKind::InitialReset && !scan_running_) {
            terminal_refresh_active_ = false;
        }
        publishStatus(query_message(
            scan_running_ ? QT_TRANSLATE_NOOP(
                                "ReviewController",
                                "Live Library refresh delayed · import is still safe and "
                                "continuing · %1"
                            )
                          : QT_TRANSLATE_NOOP(
                                "ReviewController",
                                "Library refresh failed · visible photos retained · %1"
                            ),
            {error}
        ));
        continue_pending();
    };

    if (!result.error.isEmpty()) {
        finish_failure(result.error);
        return;
    }
    if (result.page.has_more
        && (result.page.items.isEmpty()
            || !valid_continuation_cursor(active_order_, result.page.next_cursor))) {
        finish_failure(QStringLiteral("the page exposed an invalid continuation cursor"));
        return;
    }

    if (scan_running_) {
        for (auto& preview : result.visible_previews) {
            const int row = model_->rowOfPhoto(preview.photo_id, preview.representation_id);
            if (row < 0 || !preview.source_available) {
                continue;
            }
            const auto index = model_->index(row, 0);
            if (model_->data(index, ReviewModel::LocationIdRole).toString() == preview.location_id
                && model_->data(index, ReviewModel::SourcePathRole).toString()
                       == preview.source_path
                && model_->data(index, ReviewModel::SourceAvailableRole).toBool()
                && model_->data(index, ReviewModel::VisualSourceRole).toString().isEmpty()) {
                result.page.items.push_back(std::move(preview));
            }
        }
    }
    QVector<BackendReviewDecisionState> decision_states;
    decision_states.reserve(result.page.items.size());
    try {
        for (auto& item : result.page.items) {
            if (item.decision_rating > 5) {
                throw std::invalid_argument("Review page contains an invalid decision rating");
            }
            // A page started before a flag or rating committed can still carry useful
            // visual/metadata updates. Preserve the newer local ledger head in both
            // the displayed row and the decision session's undo reconciliation.
            const auto visible = model_->decisionFor(item.photo_id);
            if (visible && visible->head_sequence > item.decision_head_sequence) {
                item.decision_head_sequence = visible->head_sequence;
                item.decision_flag = review_decision_flag_from_name(visible->flag).value();
                item.decision_rating = static_cast<std::uint8_t>(visible->rating);
            }
            decision_states.push_back({
                .photo_id = item.photo_id,
                .head_sequence = item.decision_head_sequence,
                .flag = item.decision_flag,
                .rating = item.decision_rating,
            });
        }
        auto items = reviewItems(std::move(result.page.items));
        bool projected = false;
        switch (result.kind) {
        case PageKind::InitialReset:
            projected = retained_import_window_
                            ? model_->reconcilePrefixSnapshot(std::move(items), generation_)
                            : model_->reconcileSnapshot(std::move(items), generation_);
            break;
        case PageKind::StreamingPrefix: {
            // Bring the first usable previews forward once. Subsequent batches fill
            // the navigable window without moving its photos on every poll.
            const auto has_visual = [](const ReviewItem& item) { return item.has_visual; };
            if (initial_import_visual_pending_
                && std::any_of(items.cbegin(), items.cend(), has_visual)) {
                std::stable_partition(items.begin(), items.end(), has_visual);
                projected = model_->reconcilePrefixSnapshot(std::move(items), generation_);
                if (projected)
                    initial_import_visual_pending_ = false;
            } else {
                projected = model_->appendSnapshot(std::move(items), generation_, true);
            }
            break;
        }
        case PageKind::Append:
            projected = model_->appendSnapshot(
                std::move(items),
                generation_,
                scan_running_ || retained_import_window_
            );
            break;
        }
        if (!projected) {
            finish_failure(QStringLiteral("the page contained invalid or duplicate photo ids"));
            return;
        }
    } catch (const std::exception& error) {
        finish_failure(QString::fromUtf8(error.what()));
        return;
    }

    active_filter_presented_ = true;
    if (decision_reconciler_) {
        for (auto& state : decision_states) {
            decision_reconciler_(std::move(state));
        }
    }
    next_cursor_ = std::move(result.page.next_cursor);
    // Closing pagination while starting work says nothing about membership.
    // Only a complete accepted projection can rule out an unloaded selection.
    if (!result.page.has_more)
        stopKeepingUnloadedSelection();
    setHasMore(result.page.has_more);
    if (result.kind == PageKind::InitialReset && !scan_running_) {
        terminal_refresh_active_ = false;
    }
    diagnostics.record(
        ReviewDiagnostics::Stage::PageProjection,
        projection_clock.elapsed(),
        model_->rowCount()
    );
    if (result.kind == PageKind::InitialReset && request_clock_.isValid()) {
        diagnostics.record(
            ReviewDiagnostics::Stage::PageWait,
            request_clock_.elapsed(),
            model_->rowCount()
        );
        diagnostics.checkpoint();
    }
    emit decisionsReconciled();
    if (reset_pending_ && !debounce_timer_.isActive()) {
        emit workStateChanged();
        beginReset();
        return;
    }
    if (result.kind == PageKind::InitialReset) {
        startCount();
        emit initialPagePresented(active_filter_, generation_);
    }
    requestReadyStatus();
    emit workStateChanged();
    if (append_pending_ && !decision_busy_) {
        append_pending_ = false;
        if (has_more_) {
            startPage(PageKind::Append);
        }
    }
}

void ReviewLibraryQueryCoordinator::startCount() {
    if (count_running_) {
        count_pending_ = true;
        return;
    }
    count_running_ = true;
    active_count_request_id_ = ++count_request_id_;
    count_watcher_.setFuture(
        QtConcurrent::run(
            runCountTask,
            operations_,
            active_filter_,
            generation_,
            active_count_request_id_
        )
    );
}

void ReviewLibraryQueryCoordinator::finishCount() {
    const CountTaskResult result = count_watcher_.result();
    count_running_ = false;
    const bool accepted = !reset_pending_ && result.generation == generation_
                          && result.request_id == active_count_request_id_;
    if (accepted && result.error.isEmpty()) {
        if (total_items_ != result.count) {
            total_items_ = result.count;
            emit itemCountChanged();
        }
    } else if (accepted) {
        publishStatus(query_message(
            QT_TRANSLATE_NOOP("ReviewController", "Could not count Library photos · %1"),
            {result.error}
        ));
    }
    if (count_pending_ || !accepted) {
        count_pending_ = false;
        // The next initial page owns Catalog priority and schedules its count.
        // Do not enqueue an obsolete aggregate ahead of pending navigation.
        if (!reset_pending_ && !page_reset_running_) {
            startCount();
        }
        return;
    }
    if (!scan_running_ && !page_running_) {
        requestReadyStatus();
    }
}

void ReviewLibraryQueryCoordinator::setHasMore(const bool has_more) {
    if (has_more_ == has_more) {
        return;
    }
    has_more_ = has_more;
    emit hasMoreChanged();
}

void ReviewLibraryQueryCoordinator::publishStatus(LocalizedUiMessage status) {
    status_message_ = std::move(status);
    emit statusMessageChanged();
}

void ReviewLibraryQueryCoordinator::requestReadyStatus() {
    emit readyStatusRequested();
}
