#include "review_controller.hpp"

// QML-facing photo decision and organization mutations.

namespace {

[[nodiscard]] bool decision_filter_matches(
    const BackendLibraryPhotoFilter& filter,
    const BackendReviewDecisionFlag flag,
    const int rating
) {
    const bool flag_matches = filter.flag == BackendLibraryFlagFilter::Any
        || (filter.flag == BackendLibraryFlagFilter::Unflagged
            && flag == BackendReviewDecisionFlag::Unflagged)
        || (filter.flag == BackendLibraryFlagFilter::Picked
            && flag == BackendReviewDecisionFlag::Picked)
        || (filter.flag == BackendLibraryFlagFilter::Rejected
            && flag == BackendReviewDecisionFlag::Rejected);
    return flag_matches && (!filter.has_minimum_rating || rating >= filter.minimum_rating);
}

[[nodiscard]] bool filters_decisions(const BackendLibraryPhotoFilter& filter) {
    return filter.flag != BackendLibraryFlagFilter::Any || filter.has_minimum_rating;
}

} // namespace

void ReviewController::setPhotoFlag(const QString& photo_id, const QString& flag) {
    if (remote_library_coordinator_.ownsPresentationPhoto(photo_id)) {
        const auto desired_flag = review_decision_flag_from_name(flag);
        const auto current = model_.decisionFor(photo_id);
        if (desired_flag && current
            && remote_library_coordinator_.setDecision(
                photo_id,
                *desired_flag,
                current->rating
            )) {
            emit decisionChanged(
                photo_id,
                0,
                review_decision_flag_name(*desired_flag),
                current->rating
            );
            emit decisionCommitted(photo_id);
        }
        return;
    }
    const bool admitted = !comparison_coordinator_.busy();
    static_cast<void>(decision_coordinator_.setFlag(photo_id, flag, admitted));
}

void ReviewController::setPhotoRating(const QString& photo_id, const int rating) {
    if (remote_library_coordinator_.ownsPresentationPhoto(photo_id)) {
        const auto current = model_.decisionFor(photo_id);
        const auto current_flag = current ? review_decision_flag_from_name(current->flag)
                                          : std::nullopt;
        if (current_flag
            && remote_library_coordinator_.setDecision(photo_id, *current_flag, rating)) {
            emit decisionChanged(photo_id, 0, current->flag, rating);
            emit decisionCommitted(photo_id);
        }
        return;
    }
    const bool admitted = !comparison_coordinator_.busy();
    static_cast<void>(decision_coordinator_.setRating(photo_id, rating, admitted));
}

void ReviewController::setPhotoColorLabel(const QString& photo_id, const QString& color_label) {
    if (remote_library_coordinator_.ownsPresentationPhoto(photo_id)) {
        const auto current = model_.libraryStateFor(photo_id);
        if (current
            && remote_library_coordinator_.setAffinity(
                photo_id,
                current->liked,
                color_label
            )) {
            emit colorLabelChanged(photo_id, color_label);
        }
        return;
    }
    organization_coordinator_.setColorLabel(
        photo_id,
        color_label,
        !comparison_coordinator_.busy() && !decision_coordinator_.busy()
    );
}

void ReviewController::setPhotoLiked(const QString& photo_id, const bool liked) {
    if (remote_library_coordinator_.ownsPresentationPhoto(photo_id)) {
        const auto current = model_.libraryStateFor(photo_id);
        if (current
            && remote_library_coordinator_.setAffinity(
                photo_id,
                liked,
                current->color_label
            )) {
            emit likedChanged(photo_id, liked);
        }
        return;
    }
    organization_coordinator_.setLiked(
        photo_id,
        liked,
        !comparison_coordinator_.busy() && !decision_coordinator_.busy()
    );
}

void ReviewController::togglePhotoLiked(const QString& photo_id) {
    // Comparison snapshots retain their selection identity. Resolve the
    // current Like value from the model so repeat toggles see each completed write.
    if (const auto current = model_.libraryStateFor(photo_id)) {
        setPhotoLiked(photo_id, !current->liked);
    }
}

void ReviewController::undoLastDecision() {
    const bool admitted = !comparison_coordinator_.busy();
    static_cast<void>(decision_coordinator_.undo(admitted));
}

void ReviewController::projectDecisionState(const BackendReviewDecisionState& state) {
    const auto previous = model_.decisionFor(state.photo_id);
    const auto previous_flag = previous && previous->head_sequence < state.head_sequence
        ? review_decision_flag_from_name(previous->flag)
        : std::nullopt;
    const QString flag = review_decision_flag_name(state.flag);
    const int rating = static_cast<int>(state.rating);
    const bool projected = model_.updateDecision(state.photo_id, state.head_sequence, flag, rating);
    (void)projected;
    emit decisionChanged(state.photo_id, state.head_sequence, flag, rating);
    const auto filter = currentLibraryFilter();
    const auto* album = album_coordinator_.selectedAlbum();
    const auto* condition = album && album->kind == BackendLibraryAlbumKind::Smart
        ? &album->query_filter
        : nullptr;
    const auto matches = [&](const BackendReviewDecisionFlag value, const int stars) {
        return decision_filter_matches(filter, value, stars)
            && (!condition || decision_filter_matches(*condition, value, stars));
    };
    const bool membership_changed = previous_flag
        ? matches(*previous_flag, previous->rating) != matches(state.flag, rating)
        : filters_decisions(filter) || (condition && filters_decisions(*condition));
    if (membership_changed || (!filter.album_id.isEmpty() && !album)) {
        scheduleFilterQuery();
        return;
    }

    // A global five-star badge can change even when the current results stay put.
    if (!previous_flag || (previous->rating == 5) != (rating == 5)) {
        refreshLibraryFacets();
    }
}
