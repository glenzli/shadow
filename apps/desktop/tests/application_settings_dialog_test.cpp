#include "ui_preferences.hpp"

#include <QCoreApplication>
#include <QGuiApplication>
#include <QMetaObject>
#include <QObject>
#include <QQmlComponent>
#include <QQmlEngine>
#include <QQuickItem>
#include <QQuickStyle>
#include <QQuickWindow>
#include <QSGRendererInterface>
#include <QTemporaryDir>
#include <QUrl>
#include <QVariant>
#include <QVariantMap>

#include <cmath>
#include <cstdlib>
#include <iostream>
#include <memory>

class FakeCacheMaintenance final : public QObject {
    Q_OBJECT

  public:
    Q_INVOKABLE void refreshInventory() {
        ++refresh_count;
    }

    Q_INVOKABLE void planSafeCleanup() {}
    Q_INVOKABLE void runPlannedCleanup() {}

    int refresh_count = 0;
};

namespace {

[[nodiscard]] bool require(const bool condition, const char* const message) {
    if (!condition) {
        std::cerr << "Application settings dialog contract failed: " << message << '\n';
    }
    return condition;
}

void set(QObject& object, const char* const name, const QVariant& value) {
    object.setProperty(name, value);
}

void drainBindings() {
    QCoreApplication::processEvents();
    QCoreApplication::sendPostedEvents();
    QCoreApplication::processEvents();
}

const QQuickItem* findItem(const QQuickItem* root, const QString& name) {
    if (root == nullptr || root->objectName() == name) {
        return root;
    }
    for (const auto* child : root->childItems()) {
        if (const auto* item = findItem(child, name)) {
            return item;
        }
    }
    return nullptr;
}

} // namespace

int main(int argc, char* argv[]) {
    QQuickStyle::setStyle(QStringLiteral("Basic"));
    QGuiApplication application(argc, argv);
    QQuickWindow::setGraphicsApi(QSGRendererInterface::Software);

    QTemporaryDir temporary;
    if (!require(temporary.isValid(), "an isolated shortcut preference file is available")) {
        return EXIT_FAILURE;
    }
    UiPreferences ui(application, temporary.filePath(QStringLiteral("ui.ini")));

    QObject ai;
    set(ai, "rawDenoiseExecutionAllowed", true);
    set(ai, "subjectMaskExecutionAllowed", true);
    set(ai, "peopleAnalysisExecutionAllowed", false);
    set(ai, "imageUnderstandingExecutionAllowed", true);
    set(ai, "imageUnderstandingBackgroundEnabled", false);
    set(ai, "imageUnderstandingScanScope", QStringLiteral("liked"));
    set(ai, "imageUnderstandingMinimumRating", 5);
    set(ai, "imageUnderstandingAutoApplyKeywords", false);
    set(ai, "rawDenoiseDefaultAmount", 100);
    set(ai, "modelStoragePath", QStringLiteral("/tmp/models"));
    set(ai, "modelStorageUrl", QUrl::fromLocalFile(QStringLiteral("/tmp/models")));

    QObject cache;
    set(cache, "diskLimitGiB", 20);
    set(cache, "automaticCleanupAllowed", false);
    set(cache, "cacheRootPath", QStringLiteral("/tmp/cache"));
    set(cache, "cacheRootUrl", QUrl::fromLocalFile(QStringLiteral("/tmp/cache")));

    FakeCacheMaintenance maintenance;
    set(maintenance, "busy", false);
    set(maintenance, "statusText", QString{});
    set(maintenance, "errorText", QString{});
    set(maintenance, "inventory", QVariantMap{});
    set(maintenance, "plannedSweep", QVariantMap{});
    set(maintenance, "hasPlan", false);
    set(maintenance, "overConfiguredLimit", false);

    QObject maps;
    set(maps, "secureStorageAvailable", true);
    set(maps, "googleApiKeyStored", false);
    set(maps, "libraryMapProvider", QStringLiteral("none"));
    set(maps, "googlePlacesAllowed", false);
    set(maps, "googleReverseGeocodingAllowed", false);
    set(maps, "mapStyle", QStringLiteral("roadmap"));
    set(maps, "statusCode", QString{});

    QObject editor;
    set(editor, "active", false);
    set(editor, "rawDenoiseNodeMaterialized", false);
    set(editor, "foundationAiDenoiseAvailable", false);
    set(editor, "foundationAiDenoiseStatusText", QString{});

    QObject people;
    set(people, "hasResults", false);
    set(people, "groups", QVariantList{});
    set(people, "busy", false);

    QObject image_understanding;
    set(image_understanding, "busy", false);
    set(image_understanding, "statusText", QString{});
    set(image_understanding, "errorText", QString{});
    set(image_understanding, "totalPhotos", 0);
    set(image_understanding, "progressPercent", 0);
    set(image_understanding, "canPause", false);
    set(image_understanding, "canResume", false);

    QQuickWindow window;
    window.resize(1200, 800);
    window.show();
    QQmlEngine engine;
    QQmlComponent component{&engine};
    component.loadFromModule(
        QStringLiteral("Shadow.ApplicationSettingsContract"),
        QStringLiteral("ApplicationSettingsDialog")
    );
    std::unique_ptr<QObject> dialog{component.createWithInitialProperties({
        {QStringLiteral("parent"), QVariant::fromValue(window.contentItem())},
        {QStringLiteral("preferences"), QVariant::fromValue(&ui)},
        {QStringLiteral("aiPreferences"), QVariant::fromValue(&ai)},
        {QStringLiteral("peopleAnalysisController"), QVariant::fromValue(&people)},
        {
            QStringLiteral("imageUnderstandingController"),
            QVariant::fromValue(&image_understanding),
        },
        {QStringLiteral("cachePreferences"), QVariant::fromValue(&cache)},
        {QStringLiteral("cacheMaintenanceController"), QVariant::fromValue(&maintenance)},
        {QStringLiteral("mapProviderPreferences"), QVariant::fromValue(&maps)},
        {QStringLiteral("editor"), QVariant::fromValue(&editor)},
        {QStringLiteral("hostWidth"), 1200.0},
        {QStringLiteral("hostHeight"), 800.0},
    })};
    if (!dialog) {
        std::cerr << component.errorString().toStdString();
        return EXIT_FAILURE;
    }

    if (!require(
            QMetaObject::invokeMethod(
                dialog.get(),
                "present",
                Q_ARG(QVariant, QVariant(QStringLiteral("ai")))
            ),
            "the dialog exposes a section-aware presentation entry"
        )) {
        return EXIT_FAILURE;
    }
    drainBindings();

    QObject* const done =
        dialog->findChild<QObject*>(QStringLiteral("applicationSettingsDoneButton"));
    QObject* const raw_permission =
        dialog->findChild<QObject*>(QStringLiteral("rawDenoiseExecutionPermissionSwitch"));
    QObject* const people_permission =
        dialog->findChild<QObject*>(QStringLiteral("peopleAnalysisExecutionPermissionSwitch"));
    QObject* const cache_limit = dialog->findChild<QObject*>(QStringLiteral("cacheLimitSlider"));
    QObject* const unlimited_cache =
        dialog->findChild<QObject*>(QStringLiteral("unlimitedCacheCheckBox"));
    QObject* const automatic_cleanup =
        dialog->findChild<QObject*>(QStringLiteral("automaticCacheCleanupSwitch"));
    QObject* const remote_address =
        dialog->findChild<QObject*>(QStringLiteral("remoteLibraryServerAddressField"));
    if (!require(
            dialog->property("selectedIndex").toInt() == 3,
            "AI can be opened directly from the shared settings entry"
        )
        || !require(
            done != nullptr && raw_permission != nullptr && people_permission != nullptr
                && cache_limit != nullptr,
            "the packaged dialog contains navigation, AI, and storage controls"
        )
        || !require(
            unlimited_cache != nullptr && automatic_cleanup != nullptr
                && raw_permission->property("shadowStyled").toBool()
                && unlimited_cache->property("shadowStyled").toBool()
                && automatic_cleanup->property("shadowStyled").toBool(),
            "settings toggles use the packaged Shadow control family"
        )
        || !require(
            remote_address == nullptr,
            "remote Library sources belong to Library Management rather than Settings"
        )
        || !require(
            std::abs(dialog->property("doneButtonRightInset").toDouble() - 16.0) < 0.5,
            "the Done action stays pinned to the right edge of the settings header"
        )) {
        return EXIT_FAILURE;
    }

    if (!require(
            QMetaObject::invokeMethod(
                dialog.get(),
                "selectSection",
                Q_ARG(QVariant, QVariant(2))
            ) && dialog->property("selectedIndex").toInt() == 2,
            "the shared settings shell opens Keyboard shortcuts"
        )) {
        return EXIT_FAILURE;
    }
    drainBindings();
    const auto* content = dialog->property("contentItem").value<QQuickItem*>();
    const auto* ratings = findItem(content, QStringLiteral("settingsRatingShortcuts"));
    if (!require(ratings != nullptr, "ratings share one section of the shortcut page")) {
        return EXIT_FAILURE;
    }
    for (int rating = 0; rating <= 5; ++rating) {
        const QString key = QString::number(rating);
        const auto* binding = findItem(ratings,
            QStringLiteral("shortcutBinding-rating") + key
        );
        if (!require(
                binding != nullptr && binding->property("text").toString() == key,
                "each rating in the strip retains an individual editable binding"
            )) {
            return EXIT_FAILURE;
        }
    }

    return require(
               QMetaObject::invokeMethod(
                   dialog.get(),
                   "selectSection",
                   Q_ARG(QVariant, QVariant(4))
               ) && dialog->property("selectedIndex").toInt() == 4,
               "the settings shell switches to storage without opening another menu"
           )
               ? EXIT_SUCCESS
               : EXIT_FAILURE;
}

#include "application_settings_dialog_test.moc"
