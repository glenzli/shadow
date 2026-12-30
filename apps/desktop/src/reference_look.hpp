#pragma once

#include "backend/edit_types.hpp"

#include <array>

namespace ReferenceLook {

struct Wheel final {
    double hue = 0.0;
    double saturation = 0.0;
    double luminance = 0.0;

    bool operator==(const Wheel&) const = default;
};

// These controls belong to a global grade, downstream of camera development.
struct Parameters final {
    double contrast = 1.0;
    double saturation = 1.0;
    double blending = 0.5;
    double balance = 0.0;
    std::array<Wheel, 3> wheels{};
    QVector<double> lightness_curve;

    bool operator==(const Parameters&) const = default;
};

enum class FitState { Matched, AlreadyClose, InsufficientEvidence };

struct FitResult final {
    FitState state = FitState::InsufficientEvidence;
    Parameters parameters;
};

[[nodiscard]] bool valid(const Parameters& look);
[[nodiscard]] bool hasEffect(const Parameters& look);
[[nodiscard]] Parameters fromNode(const BackendGradeNode& node);
void setNodeParameters(BackendGradeNode& node, const Parameters& look);
[[nodiscard]] FitResult fit(const QImage& reference, const QImage& target);

} // namespace ReferenceLook
