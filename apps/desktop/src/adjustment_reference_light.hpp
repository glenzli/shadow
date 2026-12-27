#pragma once

#include "backend/edit_types.hpp"

#include <optional>

class QImage;

namespace AdjustmentReferenceLight {

struct Tone final {
    double middle = 0;
    double clipped = 0;
    bool usable = false;
};

struct WhiteBalanceIntent final {
    double mired_offset = 0;
    int tint_offset = 0;
};

struct Reference final {
    Tone tone;
    std::optional<WhiteBalanceIntent> white_balance;
};

[[nodiscard]] BackendGradeStack lightingStack(const BackendGradeStack&);
[[nodiscard]] Tone measure(const QImage& image);
[[nodiscard]] double exposureStops(const Tone& reference, const Tone& destination);
[[nodiscard]] bool protectsHighlights(const Tone& before, const Tone& after);
[[nodiscard]] bool
approachesReference(const Tone& reference, const Tone& before, const Tone& after);
[[nodiscard]] std::optional<WhiteBalanceIntent> whiteBalanceIntent(
    const BackendRawWhiteBalancePickerResult& neutral,
    const BackendRawWhiteBalancePickerResult& authored
);
[[nodiscard]] BackendRawWhiteBalancePickerResult destinationWhiteBalance(
    const WhiteBalanceIntent& reference,
    const BackendRawWhiteBalancePickerResult& neutral
);

} // namespace AdjustmentReferenceLight
