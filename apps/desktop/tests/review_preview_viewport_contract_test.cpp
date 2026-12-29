#include <QGuiApplication>
#include <QImage>
#include <QNativeGestureEvent>
#include <QPointingDevice>
#include <QQmlComponent>
#include <QQmlEngine>
#include <QQuickImageProvider>
#include <QQuickItem>
#include <QQuickStyle>
#include <QQuickWindow>
#include <QSemaphore>
#include <QTest>
#include <QVariantMap>
#include <atomic>
#include <cmath>
#include <cstdlib>
#include <iostream>
#include <memory>

class PreviewProvider final : public QQuickImageProvider {
  public:
    PreviewProvider() : QQuickImageProvider(Image) {}
    std::atomic<int> requests{0};
    QSemaphore finish_replacement;
    QSemaphore finish_original;
    QImage requestImage(const QString& id, QSize* size, const QSize&) override {
        ++requests;
        const bool replacing = id == QStringLiteral("replacement");
        if (replacing)
            (void)finish_replacement.tryAcquire(1, 3'000);
        if (id == QStringLiteral("original-delayed"))
            (void)finish_original.tryAcquire(1, 3'000);
        QImage image(replacing ? QSize(1800, 1200) : QSize(1200, 800), QImage::Format_RGB32);
        image.fill(Qt::darkBlue);
        *size = image.size();
        return image;
    }
};

int main(int argc, char** argv) {
    QGuiApplication app(argc, argv);
    QQuickStyle::setStyle(QStringLiteral("Basic"));
    QQmlEngine engine;
    auto* provider = new PreviewProvider;
    engine.addImageProvider(QStringLiteral("filmstrip-test"), provider);
    bool warnings = false;
    QObject::connect(&engine, &QQmlEngine::warnings, [&](const QList<QQmlError>& errors) {
        warnings = true;
        for (const auto& error : errors)
            std::cerr << error.toString().toStdString() << '\n';
    });
    QQmlComponent component(&engine);
    component.setData(
        R"QML(
import QtQuick
import Shadow.ReviewPreviewContract
ReviewPreviewViewport {
    id: mainViewport
    property alias peer: peerViewport
    property alias detailFixture: detailFixture
    width: 800; height: 500
    source: "image://filmstrip-test/one"
    autoTransform: false
    selectionKey: "photo-one/representation-one"
    onViewChanged: transform => peerViewport.applyView(transform)
    QtObject {
        id: detailFixture
        property var viewportDetail: ({})
        function requestViewportDetail(photoId, path, key, x, y, width, height) {
            viewportDetail = ({ key: key, busy: true })
        }
        function clearViewportDetail() {
            viewportDetail = ({})
        }
    }
    ReviewPreviewViewport {
        id: peerViewport
        parent: null
        width: 800; height: 500
        source: "image://filmstrip-test/peer"
        autoTransform: false
        selectionKey: "peer/representation-one"
        onViewChanged: transform => mainViewport.applyView(transform)
    }
}
)QML",
        QUrl{}
    );
    std::unique_ptr<QObject> root(component.create());
    if (!root) {
        std::cerr << component.errorString().toStdString();
        return EXIT_FAILURE;
    }
    QQuickWindow window;
    window.resize(800, 500);
    qobject_cast<QQuickItem*>(root.get())->setParentItem(window.contentItem());
    window.show();
    bool ok = QTest::qWaitFor([&] { return root->property("imageReady").toBool(); }, 3000);
    auto* peer = root->property("peer").value<QObject*>();
    ok &= peer && QTest::qWaitFor([&] { return peer->property("imageReady").toBool(); }, 3000);
    auto check = [&](bool condition, const char* message) {
        if (!condition)
            std::cerr << message << '\n';
        ok &= condition;
    };
    QTest::mouseDClick(&window, Qt::LeftButton, Qt::NoModifier, QPoint(350, 230));
    QTest::mouseRelease(&window, Qt::LeftButton, Qt::NoModifier, QPoint(350, 230));
    QCoreApplication::processEvents();
    check(!root->property("fitView").toBool(), "double-click did not zoom the preview");
    check(peer && !peer->property("fitView").toBool()
        && peer->property("zoomFactor") == root->property("zoomFactor"),
        "linked preview did not receive the same zoom");
    const auto* pan = root->findChild<QObject*>(QStringLiteral("reviewPreviewPan"));
    const double before_pan = pan->property("contentX").toDouble();
    QTest::mousePress(&window, Qt::LeftButton, Qt::NoModifier, QPoint(350, 230));
    QTest::mouseMove(&window, QPoint(390, 230), 30);
    QTest::mouseMove(&window, QPoint(440, 230), 30);
    QTest::mouseMove(&window, QPoint(490, 230), 30);
    QTest::qWait(50);
    QTest::mouseRelease(&window, Qt::LeftButton, Qt::NoModifier, QPoint(490, 230));
    QCoreApplication::processEvents();
    check(
        pan->property("contentX").toDouble() < before_pan,
        "zoomed preview did not pan with the mouse"
    );
    check(std::abs(peer->property("centerX").toDouble()
                   - root->property("centerX").toDouble()) < 1e-6,
          "linked panning did not preserve the normalized image center");
    const QPointingDevice device(
        QStringLiteral("trackpad"),
        92,
        QInputDevice::DeviceType::TouchPad,
        QPointingDevice::PointerType::Finger,
        QInputDevice::Capability::Position,
        2,
        0
    );
    auto gesture = [&](Qt::NativeGestureType type, double value) {
        const QPointF point(350, 230);
        QNativeGestureEvent event(type, &device, 2, point, point, point, value, QPointF{});
        QCoreApplication::sendEvent(&window, &event);
        QCoreApplication::processEvents();
    };
    const double before_pinch = root->property("zoomFactor").toDouble();
    gesture(Qt::BeginNativeGesture, 0);
    gesture(Qt::ZoomNativeGesture, 0.25);
    gesture(Qt::EndNativeGesture, 0);
    check(
        std::abs(root->property("zoomFactor").toDouble() - before_pinch * 1.25) < 1e-6,
        "native trackpad pinch did not reach the review preview"
    );
    check(provider->requests == 2, "linked display-only zoom re-requested image pixels");
    auto* image = root->findChild<QQuickItem*>(QStringLiteral("reviewPreviewImage"));
    const double magnified_width = image->width();
    const double magnified_center = root->property("centerX").toDouble();
    root->setProperty("source", QUrl(QStringLiteral("image://filmstrip-test/replacement")));
    check(QTest::qWaitFor([&] { return provider->requests > 2; }, 1'000),
          "replacement raster did not begin loading");
    check(image->isVisible() && std::abs(image->width() - magnified_width) < 1e-6,
          "same-photo preview load shrank the enlarged canvas");
    provider->finish_replacement.release();
    const bool replacement_ready = QTest::qWaitFor(
        [&] { return image->implicitWidth() == 1800; }, 3'000);
    check(replacement_ready, "higher-resolution preview did not arrive");
    check(std::abs(image->width() - magnified_width) < 1e-6
        && std::abs(root->property("centerX").toDouble() - magnified_center) < 1e-6,
        "same-photo texture upgrade changed the enlarged framing");
    auto* fit =
        qobject_cast<QQuickItem*>(root->findChild<QObject*>(QStringLiteral("reviewPreviewFit")));
    const QPoint fit_point =
        fit->mapToScene(QPointF(fit->width() / 2, fit->height() / 2)).toPoint();
    QTest::mouseClick(&window, Qt::LeftButton, Qt::NoModifier, fit_point);
    check(root->property("fitView").toBool(), "Fit button did not restore the complete image");
    check(peer->property("fitView").toBool(), "Fit did not restore both linked previews");
    QTest::mouseDClick(&window, Qt::LeftButton, Qt::NoModifier, QPoint(350, 230));
    root->setProperty("selectionKey", QStringLiteral("photo-two/representation-two"));
    check(
        root->property("fitView").toBool() && pan->property("contentX").toDouble() == 0,
        "a newly selected photo inherited the previous zoom or pan"
    );

    auto* detail = root->property("detailFixture").value<QObject*>();
    root->setProperty("detailController", QVariant::fromValue(detail));
    root->setProperty("detailPhotoId", QStringLiteral("photo-two"));
    root->setProperty("detailPath", QStringLiteral("/fixture.nef"));
    root->setProperty("source", QUrl(QStringLiteral("image://filmstrip-test/one")));
    check(QTest::qWaitFor([&] { return root->property("detailedImageReady").toBool(); }, 3'000),
          "the current preview did not open for original-detail inspection");
    auto* actual = root->findChild<QQuickItem*>(QStringLiteral("reviewPreviewActualSize"));
    if (!actual || !detail)
        return EXIT_FAILURE;
    QTest::mouseClick(&window, Qt::LeftButton, Qt::NoModifier,
        actual->mapToScene(QPointF(actual->width() / 2, actual->height() / 2)).toPoint());
    detail->setProperty("viewportDetail", QVariantMap{
        {QStringLiteral("key"), root->property("selectionKey")},
        {QStringLiteral("busy"), true},
    });

    const auto* zoom_controls = root->findChild<QQuickItem*>(QStringLiteral("reviewPreviewZoomControls"));
    const auto* detail_status = root->findChild<QQuickItem*>(QStringLiteral("reviewDetailStatus"));
    if (!zoom_controls || !detail_status)
        return EXIT_FAILURE;
    const auto* detail_text = detail_status->findChild<QObject*>(QStringLiteral("reviewDetailStatusText"));
    if (!detail_text)
        return EXIT_FAILURE;
    check(QTest::qWaitFor([&] {
        return detail_status->isVisible()
            && detail_status->y() > zoom_controls->y() + zoom_controls->height()
            && std::abs(detail_status->x() + detail_status->width()
                - zoom_controls->x() - zoom_controls->width()) < 0.5;
    }, 1'000), "original-detail progress is visible immediately below the zoom controls");
    detail->setProperty("viewportDetail", QVariantMap{
        {QStringLiteral("key"), root->property("selectionKey")},
        {QStringLiteral("busy"), false},
        {QStringLiteral("source"), QStringLiteral("image://filmstrip-test/original-delayed")},
        {QStringLiteral("x"), 0}, {QStringLiteral("y"), 0},
        {QStringLiteral("width"), 1200}, {QStringLiteral("height"), 800},
        {QStringLiteral("fullWidth"), 1200}, {QStringLiteral("fullHeight"), 800},
    });
    check(QTest::qWaitFor([&] { return root->property("originalDetailPending").toBool(); }, 1'000)
        && detail_status->isVisible()
        && detail_text->property("text").toString() == QStringLiteral("Loading original detail…"),
        "progress remains visible after the backend finishes while Qt loads the image");
    provider->finish_original.release();
    check(QTest::qWaitFor([&] { return root->property("showingOriginalDetail").toBool(); }, 3'000)
        && detail_text->property("text").toString() == QStringLiteral("Original detail"),
        "the current original tile replaces the progress label only after presentation readiness");
    return ok && !warnings ? EXIT_SUCCESS : EXIT_FAILURE;
}
