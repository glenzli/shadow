#include "reference_look.hpp"
#include "reference_look_library.hpp"

#include <QColorSpace>
#include <QFile>
#include <QTemporaryDir>
#include <QtTest>
#include <algorithm>
#include <array>
#include <cmath>
#include <numbers>

namespace {

using Tint = std::array<double, 3>;

QImage neutralChart(
    const std::array<double, 3>& levels, const std::array<Tint, 3>& tints
) {
    QImage image(240, 180, QImage::Format_RGB32);
    image.setColorSpace(QColorSpace(QColorSpace::SRgb));
    const auto encode = [](double linear) {
        const double encoded = linear <= 0.0031308
            ? 12.92 * linear : 1.055 * std::pow(linear, 1.0 / 2.4) - 0.055;
        return std::clamp(qRound(255.0 * encoded), 0, 255);
    };
    for (int y = 0; y < image.height(); ++y) {
        const auto band = static_cast<std::size_t>(y / 60);
        auto* row = reinterpret_cast<QRgb*>(image.scanLine(y));
        for (int x = 0; x < image.width(); ++x) {
            const double shading = 0.93 + 0.12 * double(x) / double(image.width());
            const auto& tint = tints[band];
            const auto intensity = levels[band] * shading;
            row[x] = qRgb(encode(intensity * tint[0]), encode(intensity * tint[1]),
                         encode(intensity * tint[2]));
        }
    }
    return image;
}

constexpr std::array<double, 3> target_levels{0.046, 0.21, 0.56};
constexpr std::array<Tint, 3> neutral{Tint{1, 1, 1}, Tint{1, 1, 1}, Tint{1, 1, 1}};

} // namespace

class ReferenceLookTest final : public QObject {
    Q_OBJECT
private slots:
    void inferenceKeepsLightingIntent() {
        const auto target = neutralChart(target_levels, neutral);
        const std::array<Tint, 3> warm_light{Tint{1.18, 1.0, 0.82}, Tint{1.18, 1.0, 0.82},
                                            Tint{1.18, 1.0, 0.82}};
        const auto reference = neutralChart({0.032, 0.29, 0.66}, warm_light);
        const auto neutral_result = ReferenceLook::fit(reference, target);
        QCOMPARE(neutral_result.state, ReferenceLook::FitState::AlreadyClose);
        QCOMPARE(ReferenceLook::fit(target, target).state,
                 ReferenceLook::FitState::AlreadyClose);
        QVERIFY(!ReferenceLook::hasEffect(neutral_result.parameters));
    }

    void coherentSplitTonesProduceEditableWheels() {
        const auto target = neutralChart(target_levels, neutral);
        const auto reference = neutralChart(
            {0.06, 0.24, 0.57}, {Tint{0.83, 1.02, 1.34}, Tint{1.0, 1.0, 1.0}, Tint{1.22, 1.0, 0.74}}
        );
        const auto result = ReferenceLook::fit(reference, target);
        QCOMPARE(result.state, ReferenceLook::FitState::Matched);
        QVERIFY(ReferenceLook::valid(result.parameters));
        const auto& [shadow, middle, highlight] = result.parameters.wheels;
        QVERIFY(shadow.saturation > 0.05 && shadow.saturation <= 0.32);
        QVERIFY(highlight.saturation > 0.05 && highlight.saturation <= 0.32);
        QVERIFY(std::sin(shadow.hue * std::numbers::pi / 180.0) < -0.3);
        QVERIFY(std::sin(highlight.hue * std::numbers::pi / 180.0) > 0.3);
        QCOMPARE(middle.saturation, 0.0);
        BackendGradeNode node;
        ReferenceLook::setNodeParameters(node, result.parameters);
        QCOMPARE(node.basic.exposure_stops, 0.0);
        QCOMPARE(node.basic.white_balance_temperature, 0.0);
        QCOMPARE(node.basic.white_balance_tint, 0.0);
        QCOMPARE(node.basic.contrast_factor, 1.0);
        QVERIFY(node.local_mask_components.isEmpty());
        QVERIFY(ReferenceLook::fromNode(node) == result.parameters);
    }

    void unreliableReferencesAbstain() {
        const auto target = neutralChart(target_levels, neutral);
        QImage empty(240, 180, QImage::Format_ARGB32);
        for (const QColor fill : {QColor(Qt::white), QColor(Qt::blue), QColor(Qt::transparent)}) {
            empty.fill(fill);
            QCOMPARE(ReferenceLook::fit(empty, target).state,
                     ReferenceLook::FitState::InsufficientEvidence);
        }
        QCOMPARE(ReferenceLook::fit(QImage{}, target).state,
                 ReferenceLook::FitState::InsufficientEvidence);
    }

    void savedStylesRoundTripAndRejectUnreadableData() {
        QTemporaryDir profile;
        QVERIFY(profile.isValid());
        ReferenceLook::Parameters look;
        look.wheels[0] = {220.0, 0.12, 0.01};
        look.saturation = 0.94;
        look.lightness_curve = {0.0, 0.02, 0.4, 0.36, 1.0, 1.0};
        ReferenceLook::Library library(profile.path());
        QVERIFY(library.readable());
        QCOMPARE(library.save(QStringLiteral("Night"), look, 0.72),
                 ReferenceLook::LibraryResult::Saved);
        QCOMPARE(library.save(QStringLiteral(" night "), look, 1.0),
                 ReferenceLook::LibraryResult::DuplicateName);

        ReferenceLook::Library reopened(profile.path());
        QCOMPARE(reopened.styles().size(), 1);
        const auto entry = reopened.styles().front();
        QVERIFY(entry.parameters == look);
        QCOMPARE(entry.strength, 0.72);
        QVERIFY(reopened.remove(entry.id));
        QVERIFY(ReferenceLook::Library(profile.path()).styles().isEmpty());

        const auto path = profile.filePath(QStringLiteral("reference-looks.json"));
        QFile malformed(path);
        QVERIFY(malformed.open(QIODevice::WriteOnly));
        constexpr auto invalid = "{\"version\":27,\"styles\":[]}";
        QVERIFY(malformed.write(invalid) > 0);
        malformed.close();
        ReferenceLook::Library broken(profile.path());
        QVERIFY(!broken.readable());
        QCOMPARE(broken.save(QStringLiteral("Day"), look, 1.0),
                 ReferenceLook::LibraryResult::Unavailable);
        QVERIFY(malformed.open(QIODevice::ReadOnly));
        QCOMPARE(malformed.readAll(), QByteArray(invalid));
    }
};

QTEST_GUILESS_MAIN(ReferenceLookTest)
#include "reference_look_test.moc"
