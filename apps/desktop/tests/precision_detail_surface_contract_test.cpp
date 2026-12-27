#include "edit_detail_dust_view.hpp"
#include "edit_preview_provider.hpp"

#include <QColor>
#include <QElapsedTimer>
#include <QGuiApplication>
#include <QImage>
#include <QQmlComponent>
#include <QQmlEngine>
#include <QQuickImageProvider>
#include <QQuickItem>
#include <QQuickTextureFactory>
#include <QQuickWindow>
#include <QThread>
#include <QVariantMap>
#include <cstdlib>
#include <iostream>
#include <memory>

namespace {

constexpr int width = 100;
constexpr int height = 80;
const auto center_id = QStringLiteral("detail/viewport-center-10-20?photo=4&recipe=9&viewport=2");
const auto repaired_id = QStringLiteral("detail/viewport-30-20?photo=4&recipe=10&viewport=3");
const auto dust_query = QStringLiteral("&diagnostic=dust");

EditPreviewStore::DetailPublication sample_tile(const QString& ticket, bool with_spot) {
    QByteArray pixels(width * height * 3, 120);
    if (with_spot) {
        for (int y = -4; y <= 4; ++y) {
            for (int x = -4; x <= 4; ++x) {
                if (x * x + y * y <= 16) {
                    const auto offset = ((40 + y) * width + 50 + x) * 3;
                    pixels[offset] = pixels[offset + 1] = pixels[offset + 2] = 106;
                }
            }
        }
    }
    return {ticket, std::move(pixels), QSize(width, height), width * 3};
}

bool check_dust_response(EditPreviewProvider& provider) {
    QSize size;
    const std::unique_ptr<QQuickTextureFactory> texture(
        provider.requestTexture(center_id + dust_query, &size, {})
    );
    if (!texture || size != QSize(width, height)) {
        return false;
    }
    const auto diagnostic = texture->image();
    const auto original = provider.requestImage(center_id, nullptr, {});
    int checks = 0;
    const auto cancelled = edit_detail_dust_view(original, [&] { return ++checks < 3; });
    return diagnostic.format() == QImage::Format_Grayscale8
           && diagnostic.pixelColor(50, 40).red() >= 160 && diagnostic.pixelColor(0, 0).red() == 0
           && diagnostic.pixelColor(99, 79).red() == 0
           && original.pixelColor(50, 40) == QColor(106, 106, 106)
           && original.pixelColor(20, 20) == QColor(120, 120, 120) && checks == 3
           && cancelled.isNull()
           && provider
                  .requestImage(
                      QStringLiteral("detail/viewport-10-20?photo=4&recipe=9&viewport=2")
                          + dust_query,
                      nullptr,
                      {}
                  )
                  .isNull()
           && provider.requestImage(center_id + QStringLiteral("&diagnostic=invalid"), nullptr, {})
                  .isNull();
}

} // namespace

class DelayedDetailProvider final : public QQuickImageProvider {
public:
    DelayedDetailProvider() : QQuickImageProvider(Image, ForceAsynchronousImageLoading) {}
    QImage requestImage(const QString& id, QSize* size, const QSize&) override {
        if (id.startsWith(QStringLiteral("slow"))) QThread::msleep(120);
        QImage image(8, 8, QImage::Format_RGB32); image.fill(Qt::red);
        *size = image.size(); return image;
    }
};

int main(int argc, char** argv) {
    QGuiApplication application(argc, argv);
    QQmlEngine engine;
    engine.addImageProvider(QStringLiteral("detail-test"), new DelayedDetailProvider);
    const auto store = std::make_shared<EditPreviewStore>();
    auto* provider = new EditPreviewProvider(store);
    engine.addImageProvider(QStringLiteral("shadow-edit"), provider);
    store->publishDetails({sample_tile(QStringLiteral("viewport-center-10-20"), true)}, {4, 9, 2});
    if (!check_dust_response(*provider)) {
        std::cerr << "dust response, RGB preservation, ticket validation or cancellation failed\n";
        return EXIT_FAILURE;
    }
    QQmlComponent component(&engine, QUrl::fromLocalFile(
        QStringLiteral(SHADOW_DESKTOP_SOURCE_DIR "/qml/PrecisionDetailSurface.qml")));
    std::unique_ptr<QObject> root(component.createWithInitialProperties({
        {QStringLiteral("tile"), QVariantMap{}}, {QStringLiteral("displayScale"), 2.0}}));
    if (!root) { std::cerr << component.errorString().toStdString(); return EXIT_FAILURE; }
    QQuickWindow window;
    auto* item = qobject_cast<QQuickItem*>(root.get()); item->setParentItem(window.contentItem());
    window.resize(400, 300); window.show();
    const auto tile = [](const QString& source, int x) {
        return QVariantMap{
            {QStringLiteral("source"), source},
            {QStringLiteral("x"), x},
            {QStringLiteral("y"), 20},
            {QStringLiteral("width"), width},
            {QStringLiteral("height"), height}
        };
    };
    const auto wait = [](auto predicate) {
        QElapsedTimer timer; timer.start();
        while (!predicate() && timer.elapsed() < 2000) {
            QCoreApplication::processEvents(); QThread::msleep(1);
        }
        return predicate();
    };
    const auto active = [&]() {
        return root->findChild<QQuickItem*>(root->property("activeSlot").toInt() == 0
            ? QStringLiteral("firstDetailSlot") : QStringLiteral("secondDetailSlot"));
    };
    bool ok = true;
    root->setProperty("tile", tile("image://detail-test/first", 10));
    ok &= wait([&] { return root->property("ready").toBool(); });
    ok &= active()->x() == 20.0;
    root->setProperty("tile", tile("image://detail-test/slow-second", 200));
    QCoreApplication::processEvents();
    ok &= root->property("ready").toBool() && active()->x() == 20.0;
    ok &= wait([&] { return root->property("pendingSlot").toInt() == -1; });
    ok &= active()->x() == 400.0;
    // The pixels and rectangle advance together; a superseded async load must
    // never replace a newer viewport or reuse its placement for old pixels.
    root->setProperty("tile", tile("image://detail-test/slow-third", 300));
    root->setProperty("tile", tile("image://detail-test/latest", 400));
    ok &= wait([&] { return root->property("pendingSlot").toInt() == -1; });
    ok &= active()->x() == 800.0;
    root->setProperty("tile", QVariantMap{});
    ok &= !root->property("ready").toBool();
    if (!ok) std::cerr << "detail pixels and placement did not remain one atomic presentation\n";

    auto* dust = root->findChild<QQuickItem*>(QStringLiteral("detailDustView"));
    if (!dust) {
        std::cerr << "missing dust view\n";
        return EXIT_FAILURE;
    }
    const auto prefix = QStringLiteral("image://shadow-edit/");
    const auto hidden = [&] {
        return !dust->isVisible() && dust->property("source").toUrl().isEmpty();
    };
    const auto showing = [&](const QString& id, int x) {
        return dust->isVisible() && !dust->isEnabled()
               && dust->property("source").toUrl() == QUrl(prefix + id + dust_query)
               && dust->x() == 2 * x && dust->y() == 40 && dust->width() == 2 * width
               && dust->height() == 2 * height;
    };
    root->setProperty("tile", tile(prefix + center_id, 10));
    ok &= wait([&] { return root->property("ready").toBool(); }) && hidden();
    root->setProperty("dustViewEnabled", true);
    ok &= wait([&] { return showing(center_id, 10); });
    root->setProperty("dustViewEnabled", false);
    ok &= hidden() && root->property("ready").toBool();
    root->setProperty("dustViewEnabled", true);
    ok &= wait([&] { return showing(center_id, 10); });
    root->setProperty("tile", tile(QStringLiteral("image://detail-test/slow-pan"), 20));
    ok &= hidden() && active()->x() == 20;

    // A repair clears the previous tile before replacement. Never retain
    // its highlighted spot or let the superseded pan republish it.
    store->clearDetails({4, 10, 3});
    root->setProperty("tile", QVariantMap{});
    ok &= hidden() && !root->property("ready").toBool();
    store->publishDetails({sample_tile(QStringLiteral("viewport-30-20"), false)}, {4, 10, 3});
    root->setProperty("tile", tile(prefix + repaired_id, 30));
    ok &= wait([&] { return showing(repaired_id, 30); });
    const auto repaired = provider->requestImage(repaired_id + dust_query, nullptr, {});
    ok &= !repaired.isNull() && repaired.pixelColor(50, 40).red() == 0;
    ok &= provider->requestImage(center_id + dust_query, nullptr, {}).isNull();
    store->clearDetails({5, 0, 0});
    root->setProperty("tile", QVariantMap{});
    ok &= hidden() && provider->requestImage(repaired_id + dust_query, nullptr, {}).isNull();
    if (!ok)
        std::cerr << "dust view did not follow the selected detail tile and generation\n";
    return ok ? EXIT_SUCCESS : EXIT_FAILURE;
}
