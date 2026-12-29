#include <QFile>
#include <QGuiApplication>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QQmlComponent>
#include <QQmlEngine>
#include <QQuickItem>
#include <QQuickStyle>
#include <QQuickWindow>
#include <QTest>
#include <QVariant>

#include <cstdlib>
#include <iostream>
#include <memory>

namespace {
bool require(bool condition, const char* message) {
    if (!condition)
        std::cerr << "Export workflow: " << message << '\n';
    return condition;
}

QQuickItem* visual_item(QQuickItem* root, const QString& name) {
    if (root->objectName() == name)
        return root;
    for (auto* child : root->childItems()) {
        if (auto* match = visual_item(child, name))
            return match;
    }
    return nullptr;
}

bool click(QQuickWindow* window, const QString& name) {
    auto* item = visual_item(window->contentItem(), name);
    if (!item || !item->isVisible() || !item->isEnabled()) {
        std::cerr << "Unavailable control: " << name.toStdString() << '\n';
        return false;
    }
    const auto position = item->mapToScene(item->boundingRect().center()).toPoint();
    QTest::mouseClick(window, Qt::LeftButton, Qt::NoModifier, position);
    QTest::qWait(35);
    return true;
}

QJsonObject submitted_options(QObject* dialog, QObject* exporter) {
    const QVariant destination = QUrl::fromLocalFile(QStringLiteral("/tmp/export"));
    QMetaObject::invokeMethod(dialog, "startInFolder", Q_ARG(QVariant, destination));
    const auto submitted = QJsonDocument::fromJson(exporter->property("submitted").toByteArray());
    return submitted.object();
}
} // namespace

int main(int argc, char* argv[]) {
    QGuiApplication app(argc, argv);
    QQuickStyle::setStyle(QStringLiteral("Basic"));
    QQmlEngine engine;
    QQmlComponent component(&engine);
    component.setData(
        R"QML(
        import QtQuick
        import QtQuick.Controls
        import Shadow.ExportWorkflowContract
        ApplicationWindow {
            width: 1000; height: 800; visible: true
            QtObject {
                id: exporter
                objectName: "exporter"
                property bool busy: false
                property bool cancellationRequested: false
                property int totalCount: 0
                property int currentCount: 0
                property string statusText: "Ready"
                property var errors: []
                property var retryableOutputs: []
                property string retryItem: ""
                property int retryFailedCalls: 0
                property var presets: [
                    {"id": "camera", "name": "Camera", "format": "dng"},
                    {"id": "proof", "name": "Proof", "format": "png"},
                    {"id": "web", "name": "Web", "format": "jpeg", "quality": 80, "maxEdge": 1280}
                ]
                property var watermarks: []
                property int cancelCalls: 0
                property string submitted: ""
                function startExport(targets, folder, options) {
                    submitted = JSON.stringify(options)
                }
                function cancelExport() { ++cancelCalls; cancellationRequested = true }
                function retryOutput(itemId) { retryItem = itemId }
                function retryFailedOutputs() { ++retryFailedCalls }
                signal exportFinished(int completed, int failed, bool cancelled, var paths, var errors)
            }
            ExportDialog {
                id: dialog
                exportController: exporter
            }
            ExportActivityButton {
                exportController: exporter
                onClicked: dialog.open()
            }
        }
    )QML",
        QUrl(QStringLiteral("qrc:/export-workflow-harness.qml"))
    );
    std::unique_ptr<QObject> root(component.create());
    if (!root) {
        std::cerr << component.errorString().toStdString();
        return EXIT_FAILURE;
    }
    auto* window = qobject_cast<QQuickWindow*>(root.get());
    auto* exporter = root->findChild<QObject*>(QStringLiteral("exporter"));
    auto* dialog = root->findChild<QObject*>(QStringLiteral("exportDialog"));
    auto* activity = root->findChild<QObject*>(QStringLiteral("exportActivityButton"));
    auto* background = root->findChild<QObject*>(QStringLiteral("exportBackgroundButton"));
    auto* cancel = root->findChild<QObject*>(QStringLiteral("exportCancelButton"));
    auto* sidebar = root->findChild<QObject*>(QStringLiteral("exportPresetSidebar"));
    auto* settings = root->findChild<QObject*>(QStringLiteral("exportSettingsPane"));
    auto* dng = root->findChild<QObject*>(QStringLiteral("exportDngFormat"));
    auto* selection = root->findChild<QObject*>(QStringLiteral("exportSelectionLabel"));
    auto* start = root->findChild<QObject*>(QStringLiteral("exportStartButton"));
    if (!require(
            window && exporter && dialog && activity && background && cancel && sidebar && settings
                && dng && selection && start,
            "production surfaces load"
        ))
        return EXIT_FAILURE;
    const QVariant original = QVariantList{QVariantMap{
        {"photoId", "original"},
        {"sourcePath", "original.nef"},
        {"representationId", "source-a"},
        {"recipeCommitId", "old-recipe"},
        {"versionName", "Proof <A>"}
    }};
    QMetaObject::invokeMethod(dialog, "present", Q_ARG(QVariant, original));
    QTest::qWait(200);
    if (!require(
            dialog->property("versionExport").toBool()
                && selection->property("text").toString().contains(QStringLiteral("Proof <A>"))
                && !dng->property("visible").toBool()
                && sidebar->property("currentPresetId") == QStringLiteral("proof")
                && settings->property("format") == QStringLiteral("png")
                && start->property("enabled").toBool(),
            "saved versions show their name and select the first raster preset"
        ))
        return EXIT_FAILURE;
    QMetaObject::invokeMethod(sidebar, "selectPresetId", Q_ARG(QVariant, QStringLiteral("camera")));
    if (!require(
            settings->property("format") == QStringLiteral("png"),
            "a custom RAW DNG preset cannot bypass the version restriction"
        ))
        return EXIT_FAILURE;
    auto* summary = root->findChild<QObject*>(QStringLiteral("exportFileCount"));
    if (!require(
            summary && click(window, "exportMultiplePresets")
                && sidebar->property("multiple").toBool()
                && !visual_item(window->contentItem(), "exportInclude-camera")
                && click(window, "exportPreset-web") && settings->property("quality").toInt() == 80,
            "the editor can open a raster preset while DNG remains unavailable to named versions"
        ))
        return EXIT_FAILURE;
    const auto* web_checkbox = visual_item(window->contentItem(), "exportInclude-web");
    if (!require(
            web_checkbox && !web_checkbox->property("checked").toBool()
                && sidebar->property("outputCount") == 1
                && submitted_options(dialog, exporter)["format"] == "png"
                && click(window, "exportInclude-web")
                && summary->property("text").toString() == "2 presets · 2 files",
            "editing an unchecked raster preset does not add it to a named version export"
        ))
        return EXIT_FAILURE;
    settings->setProperty("quality", 73);
    if (!require(click(window, "exportPreset-proof"), "choose the other preset for editing"))
        return EXIT_FAILURE;
    const auto selected = submitted_options(dialog, exporter)["outputs"].toArray();
    if (!require(
            selected.size() == 2 && selected[0].toObject()["format"] == "png"
                && selected[1].toObject()["format"] == "jpeg"
                && selected[1].toObject()["quality"].toInt() == 73
                && selected[1].toObject()["maxEdge"].toInt() == 1280,
            "each checked preset retains its own live draft"
        ))
        return EXIT_FAILURE;
    if (!require(click(window, "exportInclude-proof") && sidebar->property("outputCount") == 1
                    && sidebar->property("currentPresetId") == QStringLiteral("proof"),
                 "unchecking the edited preset preserves the focused settings"))
        return EXIT_FAILURE;
    const auto single = submitted_options(dialog, exporter);
    if (!require(!single.contains("outputs") && single["format"] == "jpeg"
                    && single["quality"].toInt() == 73 && click(window, "exportInclude-proof"),
                 "one checked preset exports its own settings while another is being edited"))
        return EXIT_FAILURE;
    exporter->setProperty("busy", true);
    exporter->setProperty("totalCount", 2);
    QTest::qWait(200);
    if (!require(
            dialog->property("visible").toBool()
                && summary->property("text").toString() == "2 files"
                && !visual_item(window->contentItem(), "exportMultiplePresets")->isEnabled()
                && activity->property("visible").toBool(),
            "running export has a global progress entry"
        ))
        return EXIT_FAILURE;
    QMetaObject::invokeMethod(background, "clicked");
    QTest::qWait(200);
    if (!require(
            !dialog->property("visible").toBool() && exporter->property("cancelCalls").toInt() == 0,
            "continue editing hides the dialog without cancelling"
        ))
        return EXIT_FAILURE;
    const QVariant changed =
        QVariantList{QVariantMap{{"photoId", "other"}, {"representationId", "source-b"}}};
    QMetaObject::invokeMethod(dialog, "present", Q_ARG(QVariant, changed));
    QTest::qWait(200);
    if (!require(
            dialog->property("targets") == original,
            "a new selection cannot replace the running export targets"
        ))
        return EXIT_FAILURE;
    QTest::keyClick(window, Qt::Key_Escape);
    QTest::qWait(200);
    if (!require(
            !dialog->property("visible").toBool() && exporter->property("cancelCalls").toInt() == 0,
            "Escape returns to editing without cancelling"
        ))
        return EXIT_FAILURE;
    QMetaObject::invokeMethod(activity, "clicked");
    QTest::qWait(200);
    if (!require(dialog->property("visible").toBool(), "global progress reopens the running job"))
        return EXIT_FAILURE;
    QMetaObject::invokeMethod(cancel, "clicked");
    if (!require(
            exporter->property("cancelCalls").toInt() == 1,
            "only the explicit cancel action requests cancellation"
        ))
        return EXIT_FAILURE;
    exporter->setProperty("busy", false);
    exporter->setProperty("cancellationRequested", false);
    exporter->setProperty("currentCount", 1);
    exporter->setProperty("statusText", QStringLiteral("Exported 1 photo"));
    QMetaObject::invokeMethod(
        exporter,
        "exportFinished",
        Q_ARG(int, 1),
        Q_ARG(int, 0),
        Q_ARG(bool, false),
        Q_ARG(QVariant, QVariantList{}),
        Q_ARG(QVariant, QVariantList{})
    );
    QTest::qWait(200);
    if (!require(
            dialog->property("visible").toBool()
                && activity->property("text") == QStringLiteral("Exported 1 photo"),
            "completion keeps its receipt visible and globally reachable"
        ))
        return EXIT_FAILURE;
    QMetaObject::invokeMethod(dialog, "present", Q_ARG(QVariant, changed));
    if (!require(
            !dialog->property("versionExport").toBool() && dng->property("visible").toBool()
                && !sidebar->property("multiple").toBool()
                && sidebar->property("currentPresetId") == QStringLiteral("camera")
                && settings->property("format") == QStringLiteral("dng"),
            "normal Review export restores source-stage choices after a version export"
        ))
        return EXIT_FAILURE;
    QTest::qWait(60);
    if (!require(
            click(window, "exportMultiplePresets") && click(window, "exportInclude-web"),
            "normal exports allow mixed RAW and raster outputs"
        ))
        return EXIT_FAILURE;
    const auto mixed = submitted_options(dialog, exporter)["outputs"].toArray();
    if (!require(
            mixed.size() == 2 && mixed[0].toObject()["format"] == "dng"
                && mixed[1].toObject()["quality"].toInt() == 80,
            "a fresh selection resets temporary drafts and preserves preset order"
        ))
        return EXIT_FAILURE;
    QTest::keyClick(window, Qt::Key_Escape);
    exporter->setProperty("totalCount", 0);
    exporter->setProperty("retryableOutputs", QVariantList{QVariantMap{
        {"itemId", "older-frozen-item"}, {"path", "/exports/previous.jpg"}, {"destinationConflict", true}
    }, QVariantMap{
        {"itemId", "failed-frozen-item"}, {"path", "/exports/another.png"}, {"destinationConflict", false}
    }});
    QTest::qWait(90);
    if (!require(
            activity->property("visible").toBool() && click(window, "exportActivityButton"),
            "a conflict from a prior session is reachable with an otherwise empty queue"
        ))
        return EXIT_FAILURE;
    QTest::qWait(120);
    if (!require(
            click(window, "retryExportOutputButton")
                && exporter->property("retryItem") == QStringLiteral("older-frozen-item"),
            "the actual Retry button dispatches the selected frozen item"
        ))
        return EXIT_FAILURE;
    const auto* retryAll = visual_item(window->contentItem(), QStringLiteral("retryFailedExportsButton"));
    if (!require(
            retryAll && QFile::exists(QStringLiteral(":/icons/refresh.svg"))
                && retryAll->property("source").toUrl() == QUrl(QStringLiteral("qrc:/icons/refresh.svg"))
                && qFuzzyCompare(retryAll->width(), retryAll->height())
                && retryAll->property("accessibleName").toString() == QStringLiteral("Retry failed outputs")
                && retryAll->property("toolTipText") == retryAll->property("accessibleName"),
            "the compact retry control exposes a packaged icon and its full action label"
        ))
        return EXIT_FAILURE;
    if (!require(
            click(window, "retryFailedExportsButton")
                && exporter->property("retryFailedCalls").toInt() == 1,
            "failed outputs can be retried together from the export activity dialog"
        ))
        return EXIT_FAILURE;
    return EXIT_SUCCESS;
}
