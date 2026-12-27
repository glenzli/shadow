#include "adjustment_reference_light.hpp"

#include <QImage>
#include <algorithm>
#include <array>
#include <cmath>
#include <utility>
#include <vector>

namespace AdjustmentReferenceLight {
namespace {

constexpr int min_kelvin = 2'000;
constexpr int max_kelvin = 25'000;
constexpr int max_tint = 150;
constexpr double minimum_exposure_stops = .08;

bool valid(const BackendRawWhiteBalancePickerResult& value) {
    return value.available && value.temperature_kelvin >= min_kelvin
           && value.temperature_kelvin <= max_kelvin && std::abs(int(value.tint)) <= max_tint;
}

double mired(std::uint32_t kelvin) {
    return 1'000'000. / kelvin;
}

double distance(double first, double second) {
    return std::abs(std::log2(first / second));
}

BackendGradeNode exposure_only(const BackendGradeNode& node, double stops) {
    auto light = node; // Keep the complete render-operation identity.
    light.shared_layer_id.clear();
    light.shared_revision_id.clear();
    light.shared_follow_head = false;
    light.shared_revision_number = 0;
    light.shared_locally_modified = false;
    light.local_mask_components.clear();
    light.local_mask_invert = false;
    light.basic = {};
    light.fine = {};
    light.basic.exposure_stops = stops;
    return light;
}

} // namespace

BackendGradeStack lightingStack(const BackendGradeStack& stack) {
    auto result = stack;
    result.grade_nodes.clear();
    for (const auto& node : stack.grade_nodes) {
        if (!node.enabled || node.opacity <= 0. || node.basic.exposure_stops == 0.
            || !node.local_mask_components.isEmpty() || node.local_mask_invert)
            continue;
        // Compare photographic brightness before creative adjustments and
        // local grades, while retaining the existing exposure and framing.
        result.grade_nodes.push_back(exposure_only(node, node.basic.exposure_stops));
    }
    // Every renderable Recipe needs at least one node, including a photo
    // that has never been adjusted.
    if (result.grade_nodes.isEmpty() && !stack.grade_nodes.isEmpty())
        result.grade_nodes.push_back(exposure_only(stack.grade_nodes.constFirst(), 0.));
    return result;
}

Tone measure(const QImage& input) {
    if (input.isNull())
        return {};
    const auto image = input.scaled(224, 224, Qt::KeepAspectRatio, Qt::SmoothTransformation)
                           .convertToFormat(QImage::Format_RGB32);
    const auto count =
        static_cast<std::size_t>(image.width()) * static_cast<std::size_t>(image.height());
    static const auto linear = [] {
        std::array<double, 256> values{};
        for (std::size_t i = 0; i < values.size(); ++i) {
            const double encoded = double(i) / 255.;
            values[i] =
                encoded <= .04045 ? encoded / 12.92 : std::pow((encoded + .055) / 1.055, 2.4);
        }
        return values;
    }();
    std::vector<double> luminances;
    luminances.reserve(count);
    std::size_t clipped = 0;
    for (int y = 0; y < image.height(); ++y) {
        const auto* row = reinterpret_cast<const QRgb*>(image.constScanLine(y));
        for (int x = 0; x < image.width(); ++x) {
            const auto r = qRed(row[x]), g = qGreen(row[x]), b = qBlue(row[x]);
            clipped += std::max({r, g, b}) >= 253;
            luminances.push_back(
                .2126 * linear[static_cast<std::size_t>(r)]
                + .7152 * linear[static_cast<std::size_t>(g)]
                + .0722 * linear[static_cast<std::size_t>(b)]
            );
        }
    }
    if (luminances.empty())
        return {};
    const auto percentile = [&](double fraction) {
        auto point = luminances.begin()
                     + static_cast<std::ptrdiff_t>(fraction * double(luminances.size() - 1));
        std::nth_element(luminances.begin(), point, luminances.end());
        return *point;
    };
    const double middle = percentile(.50);
    const double low = percentile(.20);
    const double high = percentile(.80);
    return {
        middle,
        double(clipped) / double(count),
        middle >= .018 && middle <= .72 && high - low >= .025
    };
}

double exposureStops(const Tone& reference, const Tone& destination) {
    if (!reference.usable || !destination.usable)
        return 0.;
    // A display midpoint is influenced by subject and framing. Apply a
    // damped first estimate and verify its direction by rendering the result.
    const double stops =
        std::clamp(.80 * std::log2(reference.middle / destination.middle), -.65, .65);
    return std::abs(stops) < minimum_exposure_stops ? 0. : stops;
}

bool protectsHighlights(const Tone& before, const Tone& after) {
    return after.clipped <= before.clipped + std::max(.004, before.clipped * .1);
}

bool approachesReference(const Tone& reference, const Tone& before, const Tone& after) {
    return reference.usable && before.usable && after.usable
           && distance(reference.middle, after.middle) + .02
                  < distance(reference.middle, before.middle);
}

std::optional<WhiteBalanceIntent> whiteBalanceIntent(
    const BackendRawWhiteBalancePickerResult& neutral,
    const BackendRawWhiteBalancePickerResult& authored
) {
    if (!valid(neutral) || !valid(authored))
        return std::nullopt;
    // Preserve a restrained relative color intention across calibrated camera
    // white points. Kelvin differences are not perceptually uniform.
    return WhiteBalanceIntent{
        std::clamp(
            mired(authored.temperature_kelvin) - mired(neutral.temperature_kelvin),
            -24.,
            24.
        ),
        std::clamp(int(authored.tint) - int(neutral.tint), -12, 12)
    };
}

BackendRawWhiteBalancePickerResult destinationWhiteBalance(
    const WhiteBalanceIntent& reference,
    const BackendRawWhiteBalancePickerResult& neutral
) {
    if (!valid(neutral))
        return {};
    const double reciprocal = std::clamp(
        mired(neutral.temperature_kelvin) + reference.mired_offset,
        mired(max_kelvin),
        mired(min_kelvin)
    );
    return {
        true,
        static_cast<std::uint32_t>(std::lround(1'000'000. / reciprocal)),
        static_cast<std::int16_t>(
            std::clamp(int(neutral.tint) + reference.tint_offset, -max_tint, max_tint)
        )
    };
}

} // namespace AdjustmentReferenceLight
