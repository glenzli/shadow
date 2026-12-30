#include "reference_look.hpp"

#include <QColorSpace>
#include <algorithm>
#include <cmath>
#include <numbers>
#include <tuple>
#include <utility>
#include <vector>

namespace ReferenceLook {
namespace {

bool inRange(double value, double minimum, double maximum) {
    return std::isfinite(value) && value >= minimum && value <= maximum;
}

struct Sample final {
    double lightness;
    double a;
    double b;
};

struct Band final {
    Sample center{};
    bool supported = false;
};

using Signature = std::array<Band, 3>;

Sample oklab(QRgb pixel) {
    static const auto decode = [] {
        std::array<double, 256> linear{};
        for (std::size_t i = 0; i < linear.size(); ++i) {
            double v = double(i) / 255.0;
            linear[i] = v <= 0.04045 ? v / 12.92 : std::pow((v + 0.055) / 1.055, 2.4);
        }
        return linear;
    }();
    const double r = decode[static_cast<std::size_t>(qRed(pixel))];
    const double g = decode[static_cast<std::size_t>(qGreen(pixel))];
    const double b = decode[static_cast<std::size_t>(qBlue(pixel))];
    const double l = std::cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b);
    const double m = std::cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b);
    const double s = std::cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b);
    return {
        0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
        1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
        0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s,
    };
}

double median(std::vector<Sample>& samples, double Sample::*member) {
    const auto middle = samples.begin() + static_cast<std::ptrdiff_t>(samples.size() / 2);
    std::nth_element(samples.begin(), middle, samples.end(), [member](auto a, auto b) {
        return a.*member < b.*member;
    });
    return (*middle).*member;
}

Sample centerOf(std::vector<Sample>& samples) {
    return {median(samples, &Sample::lightness), median(samples, &Sample::a),
            median(samples, &Sample::b)};
}

Signature signature(const QImage& input) {
    constexpr int edge = 256;
    constexpr int tiles = 6;
    QImage image = input.size().width() > edge || input.size().height() > edge
                       ? input.scaled(edge, edge, Qt::KeepAspectRatio, Qt::SmoothTransformation)
                       : input;
    const QColorSpace srgb(QColorSpace::SRgb);
    if (image.colorSpace().isValid() && image.colorSpace() != srgb)
        image = image.convertedToColorSpace(srgb);
    image = image.convertToFormat(QImage::Format_ARGB32);
    Signature result{};
    if (image.width() < 24 || image.height() < 24)
        return result;

    // Equal weight per supported tile keeps a large colored object from
    // dominating the neutral evidence. Dark and clipped pixels are unreliable.
    std::array<std::vector<Sample>, 3> anchors;
    for (int tile_y = 0; tile_y < tiles; ++tile_y) {
        for (int tile_x = 0; tile_x < tiles; ++tile_x) {
            std::array<std::vector<Sample>, 3> samples;
            for (int y = tile_y * image.height() / tiles;
                 y < (tile_y + 1) * image.height() / tiles; y += 2) {
                const auto* row = reinterpret_cast<const QRgb*>(image.constScanLine(y));
                for (int x = tile_x * image.width() / tiles;
                     x < (tile_x + 1) * image.width() / tiles; x += 2) {
                    const QRgb p = row[x];
                    if (qAlpha(p) < 250 || std::max({qRed(p), qGreen(p), qBlue(p)}) >= 251)
                        continue;
                    auto sample = oklab(p);
                    if (sample.lightness < 0.20 || sample.lightness > 0.94)
                        continue;
                    // This ratio cancels luminance changes of neutral surfaces
                    // under a common illuminant in linear RGB.
                    sample.a /= sample.lightness;
                    sample.b /= sample.lightness;
                    if (std::hypot(sample.a, sample.b) > 0.095)
                        continue;
                    const std::size_t index = sample.lightness < 0.45 ? 0U
                        : sample.lightness < 0.72 ? 1U : 2U;
                    samples[index].push_back(sample);
                }
            }
            for (std::size_t index = 0; index < samples.size(); ++index) {
                if (samples[index].size() >= 7)
                    anchors[index].push_back(centerOf(samples[index]));
            }
        }
    }

    for (std::size_t index = 0; index < anchors.size(); ++index) {
        auto& band = anchors[index];
        if (band.size() < 4)
            continue;
        const Sample center = centerOf(band);
        const auto consensus = std::ranges::count_if(band, [&](const Sample& sample) {
            return std::hypot(sample.a - center.a, sample.b - center.b) < 0.022;
        });
        if (consensus * 4 >= static_cast<std::ptrdiff_t>(band.size()) * 3)
            result[index] = {center, true};
    }
    return result;
}

} // namespace

bool valid(const Parameters& look) {
    if (!inRange(look.contrast, 0.0, 8.0) || !inRange(look.saturation, 0.0, 8.0)
        || !inRange(look.blending, 0.0, 1.0) || !inRange(look.balance, -1.0, 1.0))
        return false;
    for (const auto& wheel : look.wheels) {
        if (!inRange(wheel.hue, 0.0, 360.0) || !inRange(wheel.saturation, 0.0, 1.0)
            || !inRange(wheel.luminance, -1.0, 1.0))
            return false;
    }
    const auto& curve = look.lightness_curve;
    if (curve.isEmpty())
        return true;
    if (curve.size() < 4 || curve.size() > 512 || curve.size() % 2 != 0
        || curve.first() != 0.0 || curve[curve.size() - 2] != 1.0)
        return false;
    double previous = -1.0;
    for (qsizetype index = 0; index < curve.size(); index += 2) {
        if (!inRange(curve[index], 0.0, 1.0) || !inRange(curve[index + 1], 0.0, 1.0)
            || curve[index] <= previous
            || (index > 0 && !std::isfinite((curve[index + 1] - curve[index - 1])
                                            / (curve[index] - previous))))
            return false;
        previous = curve[index];
    }
    return true;
}

bool hasEffect(const Parameters& look) {
    return look.contrast != 1.0 || look.saturation != 1.0 || !look.lightness_curve.isEmpty()
        || std::ranges::any_of(look.wheels, [](auto wheel) {
               return wheel.saturation != 0.0 || wheel.luminance != 0.0;
           });
}

Parameters fromNode(const BackendGradeNode& node) {
    const auto& p = node.fine;
    return {
        node.basic.contrast_factor, node.basic.saturation_factor, p.grading_blending,
        p.grading_balance,
        {Wheel{p.shadows_hue, p.shadows_saturation, p.shadows_luminance},
         Wheel{p.midtones_hue, p.midtones_saturation, p.midtones_luminance},
         Wheel{p.highlights_hue, p.highlights_saturation, p.highlights_luminance}},
        p.oklab_lightness_curve_points,
    };
}

void setNodeParameters(BackendGradeNode& node, const Parameters& look) {
    node.basic.contrast_factor = look.contrast;
    node.basic.saturation_factor = look.saturation;
    auto& p = node.fine;
    p.grading_blending = look.blending;
    p.grading_balance = look.balance;
    std::tie(p.shadows_hue, p.shadows_saturation, p.shadows_luminance)
        = std::tie(look.wheels[0].hue, look.wheels[0].saturation, look.wheels[0].luminance);
    std::tie(p.midtones_hue, p.midtones_saturation, p.midtones_luminance)
        = std::tie(look.wheels[1].hue, look.wheels[1].saturation, look.wheels[1].luminance);
    std::tie(p.highlights_hue, p.highlights_saturation, p.highlights_luminance)
        = std::tie(look.wheels[2].hue, look.wheels[2].saturation, look.wheels[2].luminance);
    p.oklab_lightness_curve_points = look.lightness_curve;
}

FitResult fit(const QImage& reference, const QImage& target) {
    const auto from = signature(reference);
    const auto to = signature(target);
    if (!from[1].supported || !to[1].supported)
        return {};

    Parameters look;
    bool compared = false;
    for (const std::size_t index : {0U, 2U}) {
        if (!from[index].supported || !to[index].supported)
            continue;
        compared = true;
        const auto r = from[index].center;
        const auto t = to[index].center;
        const double a = (r.a - from[1].center.a) - (t.a - to[1].center.a);
        const double b = (r.b - from[1].center.b) - (t.b - to[1].center.b);
        const double difference = std::hypot(a, b);
        if (difference < 0.009)
            continue;
        const double hue = std::atan2(b, a) * 180.0 / std::numbers::pi;
        // Underfit the relative cast because a single rendition cannot
        // identify the original lighting or the colors of missing objects.
        look.wheels[index] = {
            hue < 0.0 ? hue + 360.0 : hue,
            std::min(0.32, difference * t.lightness / 0.09),
            0.0,
        };
    }
    if (!compared)
        return {};
    return {hasEffect(look) ? FitState::Matched : FitState::AlreadyClose, std::move(look)};
}

} // namespace ReferenceLook
