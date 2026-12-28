#pragma once

#include <QList>
#include <QSet>

#include <algorithm>
#include <utility>

namespace codex_workset {

// Original workset indices remain the photo identities throughout a grant.
// The optional ordered turn subset is frozen even as its coverage changes.
class PreviewCoverage final {
  public:
    [[nodiscard]] int sharedCount() const { return static_cast<int>(shared_.size()); }
    [[nodiscard]] int unavailableCount() const { return static_cast<int>(unavailable_.size()); }
    [[nodiscard]] int unviewedCount(int count) const {
        return count - sharedCount() - unavailableCount();
    }

    [[nodiscard]] bool shared(int index) const { return shared_.contains(index); }

    void presented(int index) {
        unavailable_.remove(index);
        shared_.insert(index);
    }

    void unavailable(int index) {
        if (!shared(index))
            unavailable_.insert(index);
    }

    [[nodiscard]] bool beginFollowup(int count, bool retry_unavailable) {
        QList<int> subset;
        if (retry_unavailable) {
            subset = unavailable_.values();
            std::ranges::sort(subset);
        } else {
            subset.reserve(unviewedCount(count));
            for (int index = 0; index < count; ++index) {
                if (!shared(index) && !unavailable_.contains(index))
                    subset.append(index);
            }
        }
        if (subset.isEmpty())
            return false;
        subset_ = std::move(subset);
        return true;
    }

    [[nodiscard]] bool restricted() const { return !subset_.isEmpty(); }

    [[nodiscard]] bool allows(int index, int count) const {
        return index >= 0 && index < count
               && (!restricted() || std::ranges::binary_search(subset_, index));
    }

    [[nodiscard]] int turnCount(int count) const {
        return restricted() ? static_cast<int>(subset_.size()) : count;
    }

    [[nodiscard]] QList<int> page(int offset, int limit, int count) const {
        const int total = turnCount(count);
        if (offset < 0 || offset >= total || limit <= 0)
            return {};
        const int length = std::min(limit, total - offset);
        if (restricted())
            return subset_.sliced(offset, length);
        QList<int> indices;
        indices.reserve(length);
        for (int i = 0; i < length; ++i)
            indices.append(offset + i);
        return indices;
    }

    void fullTurn() { subset_.clear(); }

    void reset() {
        fullTurn();
        shared_.clear();
        unavailable_.clear();
    }

  private:
    QSet<int> shared_;
    QSet<int> unavailable_;
    QList<int> subset_;
};

} // namespace codex_workset
