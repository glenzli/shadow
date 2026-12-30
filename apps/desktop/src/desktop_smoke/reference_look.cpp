#include "desktop_smoke/reference_look.hpp"

#include "edit_controller.hpp"
#include "export_controller.hpp"
#include "review_controller.hpp"

#include <QAbstractItemModel>
#include <QApplication>
#include <QDir>
#include <QElapsedTimer>
#include <QFile>
#include <QJsonDocument>
#include <QJsonObject>
#include <QMouseEvent>
#include <QQmlApplicationEngine>
#include <QQuickItem>
#include <QQuickWindow>
#include <QTimer>

#include <cmath>

namespace DesktopSmoke {
namespace {

QQuickItem* visibleItem(QQuickItem* item, const QString& name) {
    if (!item || !item->isVisible())
        return nullptr;
    if (item->objectName() == name)
        return item;
    for (auto* child : item->childItems())
        if (auto* match = visibleItem(child, name))
            return match;
    return nullptr;
}

class ReferenceLookSmoke final : public QObject {
public:
    ReferenceLookSmoke(QApplication& app, QQuickWindow& window, ReviewController& review,
                       EditController& editor)
        : QObject(&app), app_(app), window_(window), review_(review), editor_(editor),
          look_(window.property("referenceLookController").value<QObject*>()),
          exporter_(qobject_cast<ExportController*>(window.property("exportController").value<QObject*>())),
          directory_(qEnvironmentVariable("SHADOW_DESKTOP_REFERENCE_LOOK_OUTPUT")),
          reference_(qEnvironmentVariable("SHADOW_DESKTOP_REFERENCE_LOOK_FILE")) {
        deadline_.start();
        connect(&timer_, &QTimer::timeout, this, &ReferenceLookSmoke::step);
        if (exporter_)
            connect(exporter_, &ExportController::exportFinished, this, &ReferenceLookSmoke::exported);
        timer_.start(25);
    }

private:
    enum class Stage {
        Import, Open, Expose, Entry, Choose, Compare, Strength, Save, Cancel,
        Reopen, Apply, Styled, ExportStyled, Undo, ExportOriginal, Done
    };

    QObject* byName(const QString& name) {
        return window_.findChild<QObject*>(name);
    }

    bool pointer(const QString& name, bool press) {
        const auto* item = visibleItem(window_.contentItem(), name);
        if (!item || !item->isEnabled())
            return false;
        const auto pos = item->mapToScene(item->boundingRect().center());
        QMouseEvent event(press ? QEvent::MouseButtonPress : QEvent::MouseButtonRelease,
                          pos, window_.mapToGlobal(pos), Qt::LeftButton,
                          press ? Qt::LeftButton : Qt::NoButton, Qt::NoModifier);
        QCoreApplication::sendEvent(&window_, &event);
        return true;
    }

    bool click(const QString& name) {
        return pointer(name, true) && pointer(name, false);
    }

    bool settled() const {
        return editor_.active() && !editor_.busy() && !editor_.autosavePending()
            && !editor_.previewSource().isEmpty();
    }

    QString lookText(const char* name) const {
        return look_->property(name).toString();
    }

    void fail(const char* message) {
        timer_.stop();
        qCritical() << "Reference look smoke" << static_cast<int>(stage_) << message
                    << (look_ ? lookText("status") : QString{}) << editor_.statusText();
        app_.exit(EXIT_FAILURE);
    }

    void step();
    void exportPhoto(bool styled);
    void exported(int completed, int failed, bool cancelled, const QStringList& paths,
                  const QStringList& errors);

    QApplication& app_;
    QQuickWindow& window_;
    ReviewController& review_;
    EditController& editor_;
    QObject* look_;
    ExportController* exporter_;
    QDir directory_;
    QString reference_;
    QVariantMap photo_;
    QVariantMap png_options_;
    QTimer timer_;
    QElapsedTimer deadline_, strength_time_;
    qint64 strength_ms_ = 0;
    qsizetype before_count_ = 0;
    QString style_id_, before_source_, after_source_;
    QString styled_path_;
    Stage stage_ = Stage::Import;
    bool reopened_choice_ = false;
};

void ReferenceLookSmoke::step() {
    if (deadline_.elapsed() > 115'000 || !look_ || !exporter_ || editor_.autosaveFailed())
        return fail("unavailable or timed out");
    auto* const dialog = byName("referenceLookDialog");
    auto* const picker = byName("referenceLookStyles");
    switch (stage_) {
    case Stage::Import: {
        if (review_.scanning() || !review_.model()->rowCount())
            return;
        const auto index = review_.model()->index(0, 0);
        const auto roles = review_.model()->roleNames();
        for (auto it = roles.cbegin(); it != roles.cend(); ++it)
            photo_.insert(QString::fromLatin1(it.value()), review_.model()->data(index, it.key()));
        auto* workspace = byName("reviewWorkspace");
        if (!workspace || !QMetaObject::invokeMethod(workspace, "selectPhoto",
                Q_ARG(QVariant, photo_), Q_ARG(QVariant, int(Qt::NoModifier)))
            || !QMetaObject::invokeMethod(workspace, "openSelectedPhoto"))
            return fail("could not open Precision through Review");
        stage_ = Stage::Open;
        break;
    }
    case Stage::Open:
        if (!settled() || editor_.photoId() != photo_.value("photoId").toString())
            return;
        before_count_ = editor_.gradeNodes().size();
        editor_.setExposureStops(0.15);
        stage_ = Stage::Expose;
        break;
    case Stage::Expose:
        if (settled() && click("referenceLookEntry"))
            stage_ = Stage::Entry;
        break;
    case Stage::Entry:
        if (!dialog || !dialog->property("opened").toBool() || !picker)
            return;
        if (!reference_.isEmpty()) {
            auto* picker_file = byName("referenceLookFileDialog");
            if (!picker_file || !picker_file->setProperty("selectedFile", QUrl::fromLocalFile(reference_))
                || !QMetaObject::invokeMethod(picker_file, "accepted"))
                return fail("file picker acceptance failed");
        } else if (!picker->setProperty("currentIndex", 1)
                   || !QMetaObject::invokeMethod(picker, "activated", Q_ARG(int, 1))) {
            return fail("built-in style selection failed");
        }
        stage_ = Stage::Choose;
        break;
    case Stage::Choose:
        if (look_->property("busy").toBool())
            return;
        if (!look_->property("canApply").toBool())
            return fail("style preview unavailable");
        before_source_ = lookText("originalSource");
        after_source_ = lookText("previewSource");
        if (before_source_.isEmpty() || before_source_ == after_source_
            || !pointer("compareReferenceLook", true))
            return fail("styled and original previews are not distinguishable");
        stage_ = Stage::Compare;
        break;
    case Stage::Compare: {
        auto* image = byName("referenceLookPreview");
        if (!image || image->property("source").toString() != before_source_
            || !pointer("compareReferenceLook", false))
            return fail("holding Compare did not show the baseline");
        auto* slider = byName("referenceLookStrength");
        strength_time_.start();
        if (!slider || !QMetaObject::invokeMethod(slider, "edited", Q_ARG(double, 0.36)))
            return fail("strength control unavailable");
        stage_ = Stage::Strength;
        break;
    }
    case Stage::Strength:
        if (!look_->property("canApply").toBool())
            return;
        strength_ms_ = strength_time_.elapsed();
        if (lookText("previewSource") == after_source_ || !click("nameReferenceLookStyle"))
            return fail("strength did not update the preview");
        if (const auto capture = qEnvironmentVariable("SHADOW_DESKTOP_REFERENCE_LOOK_CAPTURE"); !capture.isEmpty())
            (void)window_.grabWindow().save(capture);
        stage_ = Stage::Save;
        break;
    case Stage::Save: {
        auto* name = byName("referenceLookStyleName");
        if (!name || !name->setProperty("text", QStringLiteral("Acceptance style"))
            || !click("saveReferenceLookStyle"))
            return fail("could not save a personal style");
        const auto list = look_->property("styles").toList();
        style_id_ = list.isEmpty() ? QString{} : list.constLast().toMap().value("id").toString();
        if (style_id_.isEmpty() || !list.constLast().toMap().value("custom").toBool()
            || !click("cancelReferenceLook"))
            return fail("saved style missing or cancel unavailable");
        stage_ = Stage::Cancel;
        break;
    }
    case Stage::Cancel:
        if (dialog && dialog->property("opened").toBool())
            return;
        if (editor_.gradeNodes().size() != before_count_ || std::abs(editor_.exposureStops() - 0.15) > 0.001)
            return fail("cancel changed the existing grade");
        if (click("referenceLookEntry"))
            stage_ = Stage::Reopen;
        break;
    case Stage::Reopen:
        if (!dialog || !dialog->property("opened").toBool() || !picker)
            return;
        if (!reopened_choice_) {
            const auto items = look_->property("styles").toList();
            const int index = static_cast<int>(items.size() - 1);
            if (index < 0 || items[index].toMap().value("id").toString() != style_id_
                || !picker->setProperty("currentIndex", index)
                || !QMetaObject::invokeMethod(picker, "activated", Q_ARG(int, index)))
                return fail("saved style selection failed");
            reopened_choice_ = true;
        }
        if (look_->property("canApply").toBool()) {
            if (!click("applyReferenceLook"))
                return fail("style could not be applied through the dialog");
            stage_ = Stage::Apply;
        } else if (!look_->property("busy").toBool()) {
            return fail("saved style did not produce a preview");
        }
        break;
    case Stage::Apply:
        if (editor_.gradeNodes().size() != before_count_ + 1
            || std::abs(editor_.gradeNodeStrength() - 0.36) > 0.001)
            return fail("applying did not append the previewed node and strength");
        editor_.selectGradeNode(0);
        if (std::abs(editor_.exposureStops() - 0.15) > 0.001)
            return fail("applying overwrote the original exposure");
        stage_ = Stage::Styled;
        break;
    case Stage::Styled:
        if (settled())
            exportPhoto(true);
        break;
    case Stage::Undo:
        if (!settled())
            return;
        if (editor_.gradeNodes().size() != before_count_ || std::abs(editor_.exposureStops() - 0.15) > 0.001)
            return fail("undo did not restore the original work");
        exportPhoto(false);
        break;
    case Stage::ExportStyled:
    case Stage::ExportOriginal:
    case Stage::Done:
        break;
    }
}

void ReferenceLookSmoke::exportPhoto(bool styled) {
    for (const auto& entry : exporter_->presets()) {
        const auto preset = entry.toMap();
        if (preset.value("id").toString() == QStringLiteral("builtin-png")) {
            png_options_ = preset;
            break;
        }
    }
    const auto subdir = styled ? QStringLiteral("styled") : QStringLiteral("original");
    if (!directory_.isAbsolute() || !directory_.exists() || png_options_.isEmpty()
        || !directory_.mkpath(subdir))
        return fail("PNG preset or output folder is unavailable");
    stage_ = styled ? Stage::ExportStyled : Stage::ExportOriginal;
    exporter_->startExport({photo_}, QUrl::fromLocalFile(directory_.absoluteFilePath(subdir)), png_options_);
    if (!exporter_->busy())
        fail("export was not admitted");
}

void ReferenceLookSmoke::exported(
    int completed, int failed, bool cancelled, const QStringList& paths, const QStringList& errors
) {
    if (stage_ != Stage::ExportStyled && stage_ != Stage::ExportOriginal)
        return;
    if (cancelled || failed || completed != 1 || paths.size() != 1) {
        qCritical() << errors;
        return fail("export did not produce exactly one output");
    }
    if (stage_ == Stage::ExportStyled) {
        styled_path_ = paths.front();
        editor_.undo();
        stage_ = Stage::Undo;
        return;
    }
    const QImage styled(styled_path_);
    const QImage original(paths.front());
    if (styled.isNull() || styled.size() != original.size() || styled == original)
        return fail("styled export and undo export do not differ as expected");
    qInfo().noquote() << "SHADOW_REFERENCE_LOOK" << QJsonDocument(QJsonObject{
        {"matched_external_reference", !reference_.isEmpty()},
        {"strength_preview_ms", strength_ms_}, {"width", styled.width()}, {"height", styled.height()},
        {"style_saved_and_reused", true}, {"cancel_preserved_edit", true}, {"export_after_undo_differs", true},
    }).toJson(QJsonDocument::Compact);
    stage_ = Stage::Done;
    timer_.stop();
    app_.quit();
}

} // namespace

void startReferenceLook(
    QApplication& app, QQmlApplicationEngine& engine, ReviewController& review, EditController& editor
) {
    auto* window = qobject_cast<QQuickWindow*>(engine.rootObjects().value(0));
    if (!window) {
        QTimer::singleShot(0, &app, [&app] { app.exit(EXIT_FAILURE); });
        return;
    }
    (void)new ReferenceLookSmoke(app, *window, review, editor);
}

} // namespace DesktopSmoke
