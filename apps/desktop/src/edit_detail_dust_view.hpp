#pragma once

#include <QImage>
#include <QVector>

#include <algorithm>
#include <cstdlib>

// Display-only local contrast on the already developed, display-referred
// detail pixels. A sliding box needs only one column sum per source pixel
// across the tile. Clip the window at tile edges instead of padding with black.
template <typename IsCurrent>
[[nodiscard]] QImage edit_detail_dust_view(const QImage& rgb, IsCurrent is_current) {
    if (rgb.isNull() || rgb.format() != QImage::Format_RGB888 || !is_current()) {
        return {};
    }
    constexpr int radius = 12;
    const int width = rgb.width();
    const int height = rgb.height();
    QImage result(width, height, QImage::Format_Grayscale8);
    if (result.isNull()) {
        return {};
    }
    const auto luma = [](const uchar* pixel) {
        return (54 * pixel[0] + 183 * pixel[1] + 19 * pixel[2] + 128) >> 8;
    };
    QVector<int> columns(width, 0);
    const auto accumulate_row = [&](const int row, const int sign) {
        const auto* input = rgb.constScanLine(row);
        for (int x = 0; x < width; ++x) {
            columns[x] += sign * luma(input + 3 * x);
        }
    };
    for (int row = 0; row < std::min(radius, height); ++row) {
        accumulate_row(row, 1);
    }
    for (int y = 0; y < height; ++y) {
        if (y % 32 == 0 && !is_current()) {
            return {};
        }
        if (y > radius) {
            accumulate_row(y - radius - 1, -1);
        }
        if (y + radius < height) {
            accumulate_row(y + radius, 1);
        }
        const int rows = std::min(height, y + radius + 1) - std::max(0, y - radius);
        const auto* input = rgb.constScanLine(y);
        auto* output = result.scanLine(y);
        int sum = 0;
        for (int x = 0; x < std::min(radius, width); ++x) {
            sum += columns[x];
        }
        for (int x = 0; x < width; ++x) {
            if (x > radius) {
                sum -= columns[x - radius - 1];
            }
            if (x + radius < width) {
                sum += columns[x + radius];
            }
            const int count = rows * (std::min(width, x + radius + 1) - std::max(0, x - radius));
            const int mean = (sum + count / 2) / count;
            const int contrast = std::abs(luma(input + 3 * x) - mean);
            // Suppress small quantization steps. Spots of either polarity
            // and scene edges remain visible for the photographer to judge.
            output[x] = static_cast<uchar>(std::clamp((contrast - 2) * 16, 0, 255));
        }
    }
    return is_current() ? result : QImage{};
}
