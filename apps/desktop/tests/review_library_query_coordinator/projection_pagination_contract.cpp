#include "library_query_fixture.hpp"

#include <atomic>

#include <QSet>

namespace review_library_query_test {

void run_projection_pagination_contracts() {
    auto state = std::make_shared<QueryBackendState>();
    ReviewModel model;
    ReviewLibraryQueryCoordinator coordinator(operations(state), model);
    QVector<BackendReviewDecisionState> decisions;
    coordinator.setDecisionReconciler([&decisions](BackendReviewDecisionState state) {
        decisions.push_back(std::move(state));
    });
    int query_starts = 0;
    int initial_page_presentations = 0;
    QObject::connect(
        &coordinator,
        &ReviewLibraryQueryCoordinator::queryStarted,
        [&query_starts](const BackendLibraryPhotoFilter& filter, const quint64 generation) {
            require(
                filter.camera_key == QStringLiteral("paginate") && generation == 2,
                "the reset publishes one immutable filter and generation"
            );
            ++query_starts;
        }
    );
    QObject::connect(
        &coordinator,
        &ReviewLibraryQueryCoordinator::initialPagePresented,
        [&initial_page_presentations](
            const BackendLibraryPhotoFilter& filter,
            const quint64 generation
        ) {
            require(
                filter.camera_key == QStringLiteral("paginate") && generation == 2,
                "the presented page retains its immutable filter and generation"
            );
            ++initial_page_presentations;
        }
    );

    BackendLibraryPhotoFilter filter;
    filter.camera_key = QStringLiteral("paginate");
    coordinator.requestReset(filter, BackendLibraryPhotoOrder::FileNameAscending);
    wait_until(
        [&coordinator]() { return !coordinator.refreshing() && coordinator.itemCount() == 2; },
        "the first page and count reach one ready projection"
    );
    require(
        query_starts == 1 && initial_page_presentations == 1 && model.rowCount() == 1
            && coordinator.hasMore() && decisions.size() == 1
            && decisions.front().photo_id == QStringLiteral("photo-1")
            && decisions.front().rating == 3,
        "the first page projects its row, decision, count, and continuation"
    );
    require(
        model.data(model.index(0, 0), ReviewModel::LocationIdRole).toString()
                == QStringLiteral("photo-1-location")
            && !model.data(model.index(0, 0), ReviewModel::SourceAvailableRole).toBool(),
        "the page projection must preserve the exact location and missing-source state"
    );
    require(coordinator.loadMore(true), "an admitted continuation starts");
    wait_until(
        [&coordinator, &model]() { return !coordinator.loadingMore() && model.rowCount() == 2; },
        "the continuation appends its distinct row"
    );
    require(
        !coordinator.hasMore() && decisions.size() == 2,
        "the terminal page closes pagination and reconciles its decision"
    );
    {
        std::lock_guard lock(state->mutex);
        require(
            state->page_calls.size() == 2 && state->page_calls.front().limit == 96
                && state->page_calls.front().order == BackendLibraryPhotoOrder::FileNameAscending
                && state->page_calls.back().order == BackendLibraryPhotoOrder::FileNameAscending
                && state->page_calls.back().cursor_photo_id == QStringLiteral("photo-1"),
            "both page calls share the bound and the append uses the exact cursor"
        );
    }

    {
        auto reordering = std::make_shared<QueryBackendState>();
        ReviewModel reorder_model;
        ReviewLibraryQueryCoordinator reorder(operations(reordering), reorder_model);
        reorder.requestReset(filter, BackendLibraryPhotoOrder::FileNameAscending);
        wait_until(
            [&]() { return !reorder.refreshing() && reorder.hasMore(); },
            "the ordinary first page has a continuation"
        );
        require(
            !reorder.keepsUnloadedSelection(),
            "an ordinary reset does not retain unmatched selection targets"
        );

        reorder.requestReorder(filter, BackendLibraryPhotoOrder::FileNameDescending);
        wait_until(
            [&]() { return !reorder.refreshing() && reorder.hasMore(); },
            "an atomic reorder presents a new first page"
        );
        require(
            reorder.keepsUnloadedSelection(),
            "reordering the same scope retains unloaded selections while a continuation exists"
        );
        {
            std::lock_guard lock(reordering->mutex);
            require(
                reordering->page_calls.size() == 2
                    && reordering->page_calls.back().order
                           == BackendLibraryPhotoOrder::FileNameDescending,
                "reordering schedules one page with the final order"
            );
        }
        reorder.setScanRunning(true);
        reorder.clearForImportStart();
        require(
            !reorder.hasMore() && reorder.keepsUnloadedSelection(),
            "temporarily closing pagination at import start does not discard off-page selection"
        );
        reorder.finishImport();
        reorder.setScanRunning(false);
        wait_until(
            [&]() { return !reorder.refreshing() && reorder.hasMore(); },
            "the background import reconciles the same ordered scope"
        );
        require(
            reorder.keepsUnloadedSelection(),
            "finishing an import in the same scope preserves the reorder selection"
        );
        require(reorder.loadMore(true), "the reordered continuation can be loaded");
        wait_until(
            [&]() { return !reorder.loadingMore() && !reorder.hasMore(); },
            "the complete reordered scope replaces the partial observation"
        );
        require(!reorder.keepsUnloadedSelection(), "a complete scope needs no pending selection");

        reorder.requestReorder(filter, BackendLibraryPhotoOrder::FileNameAscending);
        wait_until(
            [&]() { return !reorder.refreshing() && reorder.hasMore(); },
            "a second reorder again has an incomplete result"
        );
        BackendLibraryPhotoFilter different_scope = filter;
        different_scope.has_minimum_rating = true;
        different_scope.minimum_rating = 5;
        reorder.scheduleReset(different_scope, BackendLibraryPhotoOrder::FileNameAscending);
        require(
            !reorder.keepsUnloadedSelection(),
            "requesting a filter immediately drops retention from the old scope"
        );
        {
            std::lock_guard lock(reordering->mutex);
            reordering->blocked_page_call = static_cast<int>(reordering->page_calls.size()) + 1;
            reordering->block_first_page = true;
        }
        reorder.requestReset(different_scope, BackendLibraryPhotoOrder::FileNameAscending);
        wait_for_first_page(reordering);
        reorder.requestReorder(different_scope, BackendLibraryPhotoOrder::FileNameDescending);
        release_first_page(reordering);
        wait_until(
            [&]() { return !reorder.refreshing() && reorder.hasMore(); },
            "the newest order presents the new filter scope"
        );
        require(
            !reorder.keepsUnloadedSelection(),
            "sorting before the new filter is presented cannot retain the previous scope"
        );
    }

    {
        auto refreshed = std::make_shared<QueryBackendState>();
        refreshed->bulk_rows = 300;
        ReviewModel refresh_model;
        ReviewLibraryQueryCoordinator refresh(operations(refreshed), refresh_model);
        BackendLibraryPhotoFilter bulk;
        bulk.camera_key = QStringLiteral("bulk");
        const auto order = BackendLibraryPhotoOrder::FileNameAscending;
        refresh.requestReset(bulk, order);
        wait_until([&]() { return refresh_model.rowCount() == 96; }, "first Library page loads");
        require(refresh.loadMore(true), "selecting later photos can load another page");
        wait_until([&]() { return refresh_model.rowCount() == 192; }, "second Library page loads");

        const QString selected = QStringLiteral("bulk-126");
        const QString representation = selected + QStringLiteral("-representation");
        {
            std::lock_guard lock(refreshed->mutex);
            refreshed->visual_revision = QStringLiteral("-after-edit");
        }
        refresh.refreshLoadedProjection(bulk, order);
        wait_until([&]() { return !refresh.refreshing(); }, "passive Library refresh completes");
        const int row = refresh_model.rowOfPhoto(selected, representation);
        require(
            row >= 0 && refresh_model.rowCount() == 192 && refresh.hasMore()
                && refresh_model.data(refresh_model.index(row, 0), ReviewModel::VisualHandleRole)
                       == selected + QStringLiteral("-visual-after-edit"),
            "passive refresh keeps a selection beyond the first page and updates its preview"
        );
    }

    {
        const QString target = QStringLiteral("photo-94");
        const QString other = QStringLiteral("photo-95");
        const QString representation = target + QStringLiteral("-representation");
        const QString cursor = QStringLiteral("newer-2");
        std::atomic_bool drifted{false};
        std::atomic_bool targeted{false};
        std::atomic_bool cursor_preserved{false};
        ReviewModel model;
        ReviewLibraryQueryCoordinator coordinator(
            {
                .page =
                    [&](const BackendLibraryPhotoFilter& filter,
                        BackendLibraryPhotoOrder,
                        const BackendLibraryPhotoCursor& after,
                        std::uint32_t limit) {
                        BackendLibraryPhotoPage page;
                        if (filter.has_photo_ids) {
                            targeted = filter.camera_key == QStringLiteral("camera")
                                       && filter.photo_ids == QStringList{target} && limit == 1;
                            auto preview = item(target, target);
                            preview.source_available = true;
                            preview.has_visual = true;
                            page.items.push_back(std::move(preview));
                            return page;
                        }
                        if (!after.photo_id.isEmpty()) {
                            cursor_preserved = after.photo_id == cursor;
                            return page;
                        }
                        for (int row = 0; row < (drifted ? 94 : 96); ++row) {
                            const auto id = QStringLiteral("photo-%1").arg(row);
                            auto value = item(id, id);
                            value.source_available = true;
                            page.items.push_back(std::move(value));
                        }
                        if (drifted) {
                            page.items.push_back(
                                item(QStringLiteral("newer-1"), QStringLiteral("newer-1"))
                            );
                            page.items.push_back(item(cursor, cursor));
                            page.has_more = true;
                            page.next_cursor.photo_id = cursor;
                        }
                        return page;
                    },
                .count = [](const BackendLibraryPhotoFilter&) { return 96; },
            },
            model
        );
        BackendLibraryPhotoFilter filter;
        filter.camera_key = QStringLiteral("camera");
        coordinator.requestReset(filter, BackendLibraryPhotoOrder::CaptureTimeDescending);
        wait_until([&] { return !coordinator.pageRunning(); }, "first page before the next import");
        require(
            model.rowCount() == 96 && model.rowOfPhoto(target, representation) == 94,
            "fixtures start with a visible but unrendered retained photo"
        );
        coordinator.setScanRunning(true);
        coordinator.clearForImportStart();
        coordinator.setMissingVisiblePreviews({target, QStringLiteral("photo-0"), target});
        require(
            model.updateDecision(target, 20, QStringLiteral("picked"), 5),
            "a flag can precede arrival of the Gallery visual"
        );
        drifted = true;
        require(coordinator.refreshStreamingPrefix(true), "admit the drifting import prefix");
        wait_until([&] { return !coordinator.pageRunning(); }, "merge the current import viewport");
        const int row = model.rowOfPhoto(target, representation);
        const auto decision = model.decisionFor(target);
        require(
            targeted && row == 94
                && !model.data(model.index(row, 0), ReviewModel::VisualSourceRole)
                        .toString()
                        .isEmpty(),
            "the already loaded visible photo gets its preview even outside the ordered prefix"
        );
        require(
            model.rowCount() == 98 && model.containsPhoto(other) && decision
                && decision->head_sequence == 20 && decision->rating == 5,
            "the exact preview refresh preserves retained membership, position, and selection state"
        );
        require(coordinator.loadMore(true), "admit the original continuation");
        wait_until([&] { return !coordinator.pageRunning(); }, "settle the original continuation");
        require(
            cursor_preserved && model.rowCount() == 98,
            "the visual lookup cannot consume or replace the origin cursor"
        );
    }

    {
        auto live = std::make_shared<QueryBackendState>();
        live->bulk_rows = 300;
        ReviewModel live_model;
        ReviewLibraryQueryCoordinator live_coordinator(operations(live), live_model);
        QVector<BackendReviewDecisionState> live_decisions;
        live_coordinator.setDecisionReconciler([&](BackendReviewDecisionState value) {
            live_decisions.push_back(std::move(value));
        });
        live_coordinator.setScanRunning(true);
        BackendLibraryPhotoFilter live_filter;
        live_filter.camera_key = QStringLiteral("bulk");
        live_coordinator.requestReset(live_filter, BackendLibraryPhotoOrder::FileNameAscending);
        wait_until([&]() { return !live_coordinator.pageRunning(); }, "first live import page");
        require(
            live_model.rowCount() == 96 && live_coordinator.hasMore(),
            "the live first page retains its continuation"
        );
        {
            std::lock_guard lock(live->mutex);
            live->repeat_cursor_row = true;
        }
        require(live_coordinator.loadMore(true), "paging is admitted during import");
        wait_until(
            [&]() { return !live_coordinator.pageRunning(); },
            "live duplicate-aware append"
        );
        require(
            live_model.rowCount() == 192,
            "a moved cursor row is updated instead of duplicated"
        );
        {
            std::lock_guard lock(live->mutex);
            live->visual_revision = QStringLiteral("-refined");
            live->block_first_page = true;
            live->blocked_page_call = live->page_calls.size() + 1;
        }
        require(
            live_coordinator.refreshStreamingPrefix(true),
            "refresh the complete loaded window"
        );
        wait_until(
            [&]() {
                std::lock_guard lock(live->mutex);
                return live->first_page_entered;
            },
            "streaming refresh enters the backend"
        );
        require(
            !live_coordinator.refreshing() && !live_coordinator.loadingMore(),
            "background visual refresh leaves browsing admission available"
        );
        require(
            live_coordinator.loadMore(true),
            "a browse request queues behind the active refresh"
        );
        const auto picked_id = live_model.data(live_model.index(150, 0), ReviewModel::PhotoIdRole)
                                   .toString();
        live_coordinator.setDecisionBusy(true);
        require(live_model.updateDecision(picked_id, 500, QStringLiteral("picked"), 4),
                "a flag and rating may commit while the import page is in flight");
        live_decisions.clear();
        {
            std::lock_guard lock(live->mutex);
            live->release_first_page = true;
            live->condition.notify_all();
        }
        wait_until([&]() { return !live_coordinator.pageRunning(); },
                   "refresh projects while a decision is still active");
        require(live_model.rowCount() == 192, "queued append waits for the active decision");
        live_coordinator.setDecisionBusy(false);
        wait_until(
            [&]() { return !live_coordinator.pageRunning() && live_model.rowCount() == 288; },
            "the requested continuation runs after the visual refresh"
        );
        require(
            live_model.data(live_model.index(150, 0), ReviewModel::VisualHandleRole)
                .toString()
                .endsWith(QStringLiteral("-refined")),
            "preview upgrades beyond the first page reach already-loaded photos"
        );
        const auto picked = live_model.decisionFor(picked_id);
        require(picked && picked->head_sequence == 500 && picked->rating == 4
                    && picked->flag == QStringLiteral("picked"),
                "a late library snapshot keeps the committed flag and rating");
        bool reconciled_pick = false;
        for (const auto& value : live_decisions) {
            if (value.photo_id == picked_id) {
                require(value.head_sequence == 500, "undo sees the newer ledger head too");
                reconciled_pick = true;
            }
        }
        require(reconciled_pick, "the updated photo was present in the returned page");
        live_coordinator.setScanRunning(false);
        live_coordinator.finishImport();
        wait_until([&]() { return !live_coordinator.pageRunning(); }, "settle the imported window");
        require(
            live_model.rowCount() == 288 && live_coordinator.hasMore(),
            "import completion preserves the amount already browsed"
        );
        require(live_coordinator.loadMore(true), "finish browsing the imported library");
        wait_until([&]() { return !live_coordinator.pageRunning(); }, "last live page");
        QSet<QString> identities;
        for (int row = 0; row < live_model.rowCount(); ++row) {
            identities.insert(
                live_model.data(live_model.index(row, 0), ReviewModel::PhotoIdRole).toString()
            );
        }
        require(
            live_model.rowCount() == 300 && identities.size() == 300 && !live_coordinator.hasMore(),
            "live import paging retains every photo once across upgrade and completion"
        );
    }

    {
        auto live = std::make_shared<QueryBackendState>();
        ReviewModel model;
        ReviewLibraryQueryCoordinator coordinator(operations(live), model);
        BackendLibraryPhotoFilter filter;
        filter.camera_key = QStringLiteral("bulk");
        coordinator.requestReset(filter, BackendLibraryPhotoOrder::FileNameAscending);
        wait_until([&] { return !coordinator.pageRunning(); }, "empty Library is loaded");
        {
            const std::lock_guard lock(live->mutex);
            live->bulk_rows = 120;
            live->bulk_rows_without_visual = 120;
        }
        coordinator.setScanRunning(true);
        coordinator.clearForImportStart();
        require(coordinator.refreshStreamingPrefix(true), "load waiting placeholders");
        wait_until([&] { return !coordinator.pageRunning(); }, "placeholder page is available");
        {
            const std::lock_guard lock(live->mutex);
            live->bulk_rows_without_visual = 15;
        }
        require(coordinator.refreshStreamingPrefix(true), "publish the first usable previews");
        wait_until([&] { return !coordinator.pageRunning(); }, "first usable page is displayed");
        require(model.data(model.index(0, 0), ReviewModel::PhotoIdRole) == "bulk-15",
                "first usable previews move ahead of the placeholders once");
        {
            const std::lock_guard lock(live->mutex);
            live->bulk_rows_without_visual = 0;
        }
        require(coordinator.refreshStreamingPrefix(true), "fill the remaining previews");
        wait_until([&] { return !coordinator.pageRunning(); }, "the live page is updated");
        require(model.rowCount() == 96
                    && model.data(model.index(0, 0), ReviewModel::PhotoIdRole) == "bulk-15",
                "preview readiness must not move an already navigable row");
        require(coordinator.loadMore(true), "the source cursor survives live presentation order");
        wait_until([&] { return !coordinator.pageRunning(); }, "finish live continuation");
        require(model.rowCount() == 120, "live ordering must not lose continuation rows");
        coordinator.setScanRunning(false);
        coordinator.finishImport();
        wait_until([&] { return !coordinator.pageRunning(); }, "settle the configured order");
        require(model.data(model.index(0, 0), ReviewModel::PhotoIdRole) == "bulk-0",
                "the settled Library returns to its configured sort");
    }
}

} // namespace review_library_query_test
