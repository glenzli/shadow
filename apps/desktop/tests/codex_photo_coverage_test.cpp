#include "codex_photo_coverage.hpp"

#include <cstdlib>
#include <iostream>

int main() {
    constexpr int photo_count = 6;
    codex_workset::PreviewCoverage coverage;
    coverage.presented(1);
    coverage.unavailable(2);
    coverage.unavailable(4);
    coverage.unavailable(1);
    if (coverage.sharedCount() != 1 || coverage.unavailableCount() != 2
        || coverage.unviewedCount(photo_count) != 3) {
        std::cerr << "A later failure must not discard a photo's known coverage\n";
        return EXIT_FAILURE;
    }
    if (!coverage.beginFollowup(photo_count, false) || !coverage.restricted()
        || coverage.page(0, 2, photo_count) != QList<int>{0, 3}
        || coverage.page(2, 2, photo_count) != QList<int>{5}
        || coverage.allows(1, photo_count) || coverage.allows(2, photo_count)
        || coverage.allows(6, photo_count)) {
        std::cerr << "The continuation must admit only unviewed photos under their original indices\n";
        return EXIT_FAILURE;
    }
    coverage.presented(0);
    coverage.unavailable(3);
    if (coverage.page(2, 2, photo_count) != QList<int>{5}) {
        std::cerr << "Progress within a turn must not move its pagination offsets\n";
        return EXIT_FAILURE;
    }
    coverage.fullTurn();
    if (!coverage.beginFollowup(photo_count, true)
        || coverage.page(0, 6, photo_count) != QList<int>{2, 3, 4}
        || coverage.allows(5, photo_count)) {
        std::cerr << "Retry must be limited to previously unavailable previews\n";
        return EXIT_FAILURE;
    }
    coverage.presented(2);
    if (!coverage.shared(2) || coverage.unavailableCount() != 2) {
        std::cerr << "A successful retry must move the photo to the covered set\n";
        return EXIT_FAILURE;
    }
    coverage.reset();
    if (coverage.restricted() || coverage.sharedCount() != 0 || coverage.unavailableCount() != 0
        || coverage.beginFollowup(photo_count, true)) {
        std::cerr << "Revocation must clear review history and any restricted turn\n";
        return EXIT_FAILURE;
    }
    return EXIT_SUCCESS;
}
