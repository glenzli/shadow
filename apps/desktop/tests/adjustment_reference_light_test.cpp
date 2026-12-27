#include "adjustment_reference_light.hpp"

#include <QImage>
#include <QTest>

using namespace AdjustmentReferenceLight;

namespace {
QImage grayRamp(int start, int range) {
    QImage result(96, 64, QImage::Format_RGB32);
    for (int y = 0; y < result.height(); ++y)
        for (int x = 0; x < result.width(); ++x) {
            const int gray = start + x * range / (result.width() - 1);
            result.setPixel(x, y, qRgb(gray, gray, gray));
        }
    return result;
}
} // namespace

class ReferenceLightTest final : public QObject {
    Q_OBJECT

  private slots:
    void estimatesIndependentExposureAndChecksTheRender() {
        const auto reference = measure(grayRamp(70, 130));
        const auto darker = measure(grayRamp(43, 118));
        const auto lighter = measure(grayRamp(111, 130));
        QVERIFY(reference.usable);
        QVERIFY(exposureStops(reference, darker) > .15);
        QVERIFY(exposureStops(reference, lighter) < -.15);
        QCOMPARE(exposureStops(reference, reference), 0.);
        QCOMPARE(exposureStops(reference, measure(grayRamp(5, 20))), 0.);
        QCOMPARE(exposureStops(reference, measure(grayRamp(109, 0))), 0.);
        QVERIFY(approachesReference(reference, darker, measure(grayRamp(60, 126))));
        QVERIFY(!approachesReference(reference, darker, measure(grayRamp(134, 120))));
        QVERIFY(!protectsHighlights(lighter, measure(grayRamp(128, 127))));
    }

    void anchorsColorToEachPhotosNeutral() {
        const auto intent = whiteBalanceIntent({true, 5200, -2}, {true, 5650, 4});
        QVERIFY(intent.has_value());
        const auto indoor = destinationWhiteBalance(*intent, {true, 3200, 2});
        const auto outdoors = destinationWhiteBalance(*intent, {true, 6600, -8});
        QVERIFY(indoor.available && outdoors.available);
        QVERIFY(indoor.temperature_kelvin > 3200 && indoor.temperature_kelvin < 3600);
        QVERIFY(outdoors.temperature_kelvin > 6600);
        QCOMPARE(indoor.tint, 8);
        QCOMPARE(outdoors.tint, -2);
        QVERIFY(!destinationWhiteBalance(*intent, {}).available);
        QVERIFY(!whiteBalanceIntent({}, {true, 5650, 4}));
        QVERIFY(!whiteBalanceIntent({true, 1000, 0}, {true, 5650, 4}));
    }

    void measuresGlobalExposureBeforeCreativeAndLocalAdjustments() {
        BackendGradeStack stack;
        BackendGradeNode look;
        look.grade_node_id = QStringLiteral("existing");
        look.contrast_render_op_id = QStringLiteral("existing-contrast");
        look.basic.exposure_stops = .6;
        look.basic.saturation_factor = .9;
        look.opacity = .7;
        stack.grade_nodes.push_back(look);
        look.local_mask_components.push_back({});
        stack.grade_nodes.push_back(look);
        const auto photometry = lightingStack(stack);
        QCOMPARE(photometry.grade_nodes.size(), 1);
        const auto& retained = photometry.grade_nodes.constFirst();
        QCOMPARE(retained.grade_node_id, QStringLiteral("existing"));
        QCOMPARE(retained.contrast_render_op_id, look.contrast_render_op_id);
        QCOMPARE(retained.basic.exposure_stops, .6);
        QCOMPARE(retained.basic.saturation_factor, BackendGradeNode{}.basic.saturation_factor);
        QCOMPARE(retained.opacity, .7);
    }

    void untouchedPhotoStillHasAValidGradeStackForMeasurement() {
        BackendGradeStack stack;
        BackendGradeNode node;
        node.grade_node_id = QStringLiteral("untouched");
        node.contrast_render_op_id = QStringLiteral("contrast");
        stack.grade_nodes.push_back(node);
        const auto measured = lightingStack(stack);
        QCOMPARE(measured.grade_nodes.size(), 1);
        QCOMPARE(measured.grade_nodes.constFirst(), node);
    }
};

QTEST_GUILESS_MAIN(ReferenceLightTest)
#include "adjustment_reference_light_test.moc"
