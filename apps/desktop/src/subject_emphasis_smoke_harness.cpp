#include "subject_emphasis_smoke_harness.hpp"
#include "edit_controller.hpp"
#include "edit_subject_emphasis_controller.hpp"
#include "pipeline_run_controller.hpp"

#include <QCoreApplication>
#include <QDebug>
#include <QDir>
#include <QElapsedTimer>
#include <QFile>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QQmlApplicationEngine>
#include <QQuickItem>
#include <QQuickWindow>
#include <QTimer>
#ifdef SHADOW_DESKTOP_UI_SMOKE
#include <QTest>
#endif
#include <cmath>
#include <memory>

namespace {
enum class Stage {
    Start,
    Cancelled,
    Automatic,
    InterruptDescription,
    Box,
    Points,
    Description,
    Semantic,
    Preview,
    Drag,
    Applied,
    Undone,
    Redone,
    Strength,
    Exporting
};

struct AcceptanceState {
    Stage stage = Stage::Start;
    BackendGradeStack before, enhanced;
    QString initial_mask, initial_preview;
    QElapsedTimer elapsed, step;
    qint64 first_preview_ms = -1;
    std::uint64_t mask_generation = 0;
    double applied_strength = 1.0;
    bool had_undo = false;
};

QByteArray imageBytes(const QString& url) {
    const auto comma = url.indexOf(QLatin1Char(','));
    return comma < 0 ? QByteArray{} : QByteArray::fromBase64(url.sliced(comma + 1).toLatin1());
}

bool recordFrame(const QDir& evidence, const QString& name, const QString& url) {
    if (url.isEmpty())
        return false;
    if (evidence.path().isEmpty() || evidence.path() == QStringLiteral("."))
        return true;
    QFile output(evidence.filePath(name));
    const auto bytes = imageBytes(url);
    return !bytes.isEmpty() && output.open(QIODevice::WriteOnly)
           && output.write(bytes) == bytes.size();
}

void dragBox(QQuickItem& canvas, EditSubjectEmphasisController& feature, const QJsonObject& box) {
    const auto x = box.value(QStringLiteral("x")).toDouble();
    const auto y = box.value(QStringLiteral("y")).toDouble();
    const auto endX = x + box.value(QStringLiteral("width")).toDouble();
    const auto endY = y + box.value(QStringLiteral("height")).toDouble();
    feature.setPromptMode(1);
#ifdef SHADOW_DESKTOP_UI_SMOKE
    const auto point = [&](double u, double v) {
        return canvas.mapToScene({u * canvas.width(), v * canvas.height()}).toPoint();
    };
    QTest::mousePress(canvas.window(), Qt::LeftButton, Qt::NoModifier, point(x, y));
    QTest::mouseMove(canvas.window(), point(endX, endY));
    QTest::mouseRelease(canvas.window(), Qt::LeftButton, Qt::NoModifier, point(endX, endY));
#else
    (void)canvas;
    feature.setBox(x, y, endX, endY);
#endif
}

void addPoints(
    QQuickItem& canvas,
    EditSubjectEmphasisController& feature,
    const QJsonArray& points
) {
    for (const auto& value : points) {
        const auto point = value.toObject();
        const auto x = point.value(QStringLiteral("x")).toDouble();
        const auto y = point.value(QStringLiteral("y")).toDouble();
        feature.setPromptMode(
            point.value(QStringLiteral("label")) == QStringLiteral("foreground") ? 2 : 3
        );
#ifdef SHADOW_DESKTOP_UI_SMOKE
        QTest::mouseClick(
            canvas.window(),
            Qt::LeftButton,
            Qt::NoModifier,
            canvas.mapToScene({x * canvas.width(), y * canvas.height()}).toPoint()
        );
#else
        (void)canvas;
        feature.addPoint(x, y);
#endif
    }
}
} // namespace

void installSubjectEmphasisSmokeHarness(
    QQmlApplicationEngine& engine,
    PipelineRunController& pipeline,
    EditController& editor
) {
    const QString query = qEnvironmentVariable("SHADOW_SUBJECT_EMPHASIS_SMOKE_QUERY");
    if (query.isEmpty() && !qEnvironmentVariableIsSet("SHADOW_SUBJECT_EMPHASIS_SMOKE_AUTO"))
        return;
    const QDir evidence(qEnvironmentVariable("SHADOW_SUBJECT_EMPHASIS_SMOKE_EVIDENCE"));
    const auto guides =
        QJsonDocument::fromJson(qgetenv("SHADOW_SUBJECT_EMPHASIS_SMOKE_GUIDES")).object();
    const auto box = guides.value(QStringLiteral("box")).toObject();
    const auto points = guides.value(QStringLiteral("points")).toArray();
    const bool interrupt_description =
        qEnvironmentVariableIsSet("SHADOW_SUBJECT_EMPHASIS_SMOKE_INTERRUPT_DESCRIPTION");
    auto* const feature = qobject_cast<EditSubjectEmphasisController*>(editor.subjectEmphasis());
    const bool guidedOnly = qEnvironmentVariableIsSet("SHADOW_SUBJECT_EMPHASIS_SMOKE_GUIDED_ONLY")
                            || !feature->automaticAvailable();
    auto* const timer = new QTimer(&pipeline);
    timer->setInterval(12);
    auto state = std::make_shared<AcceptanceState>();
    state->elapsed.start();
    QObject::connect(
        timer,
        &QTimer::timeout,
        &pipeline,
        [&,
         query,
         evidence,
         box,
         points,
         feature,
         guidedOnly,
         interrupt_description,
         timer,
         state] {
            const auto fail = [&](const QString& message) {
                qCritical().noquote()
                    << "Subject emphasis acceptance failed at stage"
                    << static_cast<int>(state->stage) << message << feature->status()
                    << feature->previewError() << pipeline.errorText()
                    << "active/editable/navigation/locked:" << feature->active()
                    << pipeline.currentPhotoEditable() << pipeline.navigationEnabled()
                    << editor.stateBusy();
                timer->stop();
                QCoreApplication::exit(3);
            };
            const auto expectPristine = [&] {
                return editor.gradeStackForInterchange() == state->before
                       && editor.canUndo() == state->had_undo;
            };
            const auto metric = [&](const char* name, qint64 ms) {
                qInfo().noquote() << "Subject emphasis metric" << name << ms;
            };
            const auto next = [&](Stage stage) {
                state->stage = stage;
                state->step.restart();
            };
            const auto openDraft = [&] {
                if (guidedOnly)
                    feature->startGuided();
                else
                    feature->analyze();
            };
            const auto exportPhoto = [&] {
                qInfo() << "Subject emphasis acceptance passed" << state->elapsed.elapsed() << "ms";
                next(Stage::Exporting);
                if (pipeline.interactive()
                    && !pipeline.configureExport(
                        QUrl::fromLocalFile(
                            qEnvironmentVariable("SHADOW_SUBJECT_EMPHASIS_SMOKE_OUTPUT")
                        ),
                        {{QStringLiteral("format"), QStringLiteral("jpeg")}}
                    )) {
                    fail(QStringLiteral("export destination unavailable"));
                    return;
                }
                pipeline.complete();
            };
            if (pipeline.finished()) {
                timer->stop();
                pipeline.cancel();
                return;
            }
            if (state->elapsed.elapsed() > 240000 || editor.autosaveFailed()) {
                fail(QStringLiteral("timeout or autosave failed"));
                return;
            }
            const bool awaiting_description = state->stage == Stage::InterruptDescription;
            if (!editor.active() || (pipeline.busy() && !feature->active())
                || (!awaiting_description && (feature->busy() || editor.busy()))
                || editor.autosavePending())
                return;
            auto* const workspace =
                engine.rootObjects().front()->findChild<QObject*>("pipelinePrecisionWorkspace");
            if (!workspace || !workspace->property("previewFrameReady").toBool())
                return;
            auto* const canvas = workspace->findChild<QQuickItem*>("subjectEmphasisPromptSurface");
            auto* const overlay =
                workspace->findChild<QQuickItem*>("subjectEmphasisCandidateOverlay");
            auto* const graded = workspace->findChild<QQuickItem*>("subjectEmphasisGradePreview");

            switch (state->stage) {
            case Stage::Start:
                if (!pipeline.currentPhotoEditable() || !pipeline.navigationEnabled())
                    return;
                editor.selectFoundationNode();
                if (editor.stateBusy() || !editor.canAddGradeNode())
                    return;
                state->before = editor.gradeStackForInterchange();
                state->had_undo = editor.canUndo();
                openDraft();
                if (!feature->active() || !pipeline.currentPhotoEditable()
                    || pipeline.navigationEnabled()) {
                    fail(QStringLiteral("subject draft did not reserve its photo"));
                    return;
                }
                feature->cancel();
                next(Stage::Cancelled);
                return;
            case Stage::Cancelled:
                if (feature->active() || !expectPristine()) {
                    fail(QStringLiteral("cancel changed the Recipe or history"));
                    return;
                }
                if (!pipeline.navigationEnabled() || !editor.canAddGradeNode())
                    return;
                next(Stage::Automatic);
                openDraft();
                return;
            case Stage::Automatic:
                if (!expectPristine() || feature->analyzed() || !feature->active() || !canvas) {
                    fail(QStringLiteral("automatic selection was not a pristine Vision draft"));
                    return;
                }
                if (guidedOnly && (feature->hasMask() || feature->promptMode() != 1)) {
                    fail(QStringLiteral("manual entry should begin without automatic selection"));
                    return;
                }
                metric(
                    guidedOnly           ? "vision_skipped"
                    : feature->hasMask() ? "vision_mask_ms"
                                         : "vision_no_mask_ms",
                    guidedOnly ? 1 : state->step.elapsed()
                );
                state->mask_generation = feature->maskGeneration();
                if (feature->hasMask())
                    recordFrame(evidence, QStringLiteral("vision-mask.png"), feature->maskSource());
                if (interrupt_description) {
                    auto* const details =
                        workspace->findChild<QQuickItem*>("subjectEmphasisFindByDescription");
                    auto* const describe =
                        workspace->findChild<QQuickItem*>("subjectEmphasisDescribe");
                    if (!details || !describe || (!feature->hasMask() && box.isEmpty())
                        || !QMetaObject::invokeMethod(details, "clicked") || !describe->isEnabled()
                        || !QMetaObject::invokeMethod(describe, "clicked")
                        || !feature->describing()) {
                        fail(QStringLiteral("could not start optional description from the panel"));
                        return;
                    }
                    state->initial_mask = feature->maskSource();
                    next(Stage::InterruptDescription);
                } else if (!query.isEmpty()) {
                    next(Stage::Description);
                    feature->describe();
                } else if (!box.isEmpty()) {
                    next(Stage::Box);
                    dragBox(*canvas, *feature, box);
                } else if (!points.isEmpty()) {
                    next(Stage::Points);
                    addPoints(*canvas, *feature, points);
                    feature->refine();
                } else if (!feature->hasMask()) {
                    if (feature->canApply() || feature->promptMode() != 1) {
                        fail(QStringLiteral("missing Vision mask did not offer guidance"));
                        return;
                    }
                    feature->cancel();
                    exportPhoto();
                } else {
                    next(Stage::Preview);
                }
                return;
            case Stage::InterruptDescription: {
                if (state->step.elapsed() < 800)
                    return;
                auto* const describe = workspace->findChild<QQuickItem*>("subjectEmphasisDescribe");
                auto* const box_button =
                    workspace->findChild<QQuickItem*>("subjectEmphasisBoxMode");
                if (!expectPristine() || !feature->describing() || feature->selectionBusy()
                    || !describe || !describe->isEnabled() || !box_button
                    || !box_button->isEnabled() || state->initial_mask != feature->maskSource()) {
                    fail(QStringLiteral("optional description blocked the selection controls"));
                    return;
                }
                if (!box.isEmpty()) {
                    next(Stage::Box);
                    dragBox(*canvas, *feature, box);
                    if (feature->describing() || !feature->selectionBusy()
                        || feature->promptBox().isEmpty()) {
                        fail(QStringLiteral("canvas did not immediately take over description"));
                        return;
                    }
                    metric("description_replaced_by_box", 1);
                } else {
                    if (!QMetaObject::invokeMethod(describe, "clicked") || feature->describing()
                        || feature->maskGeneration() != state->mask_generation
                        || feature->maskSource() != state->initial_mask) {
                        fail(QStringLiteral("stopping the description changed the staged mask"));
                        return;
                    }
                    metric("description_stopped_with_mask_intact", 1);
                    next(Stage::Preview);
                }
                return;
            }
            case Stage::Box:
                if (!expectPristine() || feature->promptBox().isEmpty() || !feature->hasMask()
                    || feature->maskGeneration() == state->mask_generation) {
                    fail(QStringLiteral("box gesture did not produce a selection"));
                    return;
                }
                metric("sam_box_ms", state->step.elapsed());
                state->mask_generation = feature->maskGeneration();
                recordFrame(evidence, QStringLiteral("box-mask.png"), feature->maskSource());
                next(Stage::Points);
                addPoints(*canvas, *feature, points);
                if (feature->promptPoints().size() != points.size()) {
                    fail(QStringLiteral("some canvas points were lost"));
                    return;
                }
                feature->refine();
                return;
            case Stage::Points:
                if (!expectPristine() || !feature->hasMask()
                    || feature->promptPoints().size() != points.size()
                    || feature->maskGeneration() == state->mask_generation) {
                    fail(QStringLiteral("SAM point refinement did not complete"));
                    return;
                }
                metric("sam_points_ms", state->step.elapsed());
                recordFrame(evidence, QStringLiteral("refined-mask.png"), feature->maskSource());
                next(Stage::Preview);
                return;
            case Stage::Description:
                if (!expectPristine() || !feature->analyzed() || feature->description().isEmpty()) {
                    fail(QStringLiteral("explicit Qwen description was not returned"));
                    return;
                }
                metric("qwen_on_demand_ms", state->step.elapsed());
                next(Stage::Semantic);
                feature->selectSubject(query);
                return;
            case Stage::Semantic:
                if (!expectPristine() || !feature->hasMask()
                    || feature->maskGeneration() == state->mask_generation) {
                    fail(QStringLiteral("semantic selection did not complete"));
                    return;
                }
                metric("semantic_mask_ms", state->step.elapsed());
                next(Stage::Preview);
                return;
            case Stage::Preview:
                if (!expectPristine() || !feature->previewError().isEmpty() || !feature->hasMask()
                    || (interrupt_description && feature->analyzed())) {
                    fail(QStringLiteral("invalid draft preview"));
                    return;
                }
                if (!feature->canApply()
                    || (feature->hasAdjustment()
                        && (!graded || graded->property("status").toInt() != 1)))
                    return;
                if (!feature->showMask()) {
                    feature->setShowMask(true);
                    return;
                }
                if (!overlay || overlay->property("status").toInt() != 1)
                    return;
                recordFrame(evidence, QStringLiteral("candidate-mask.png"), feature->maskSource());
                if (feature->hasAdjustment()) {
                    metric("grade_after_mask_ms", state->step.elapsed());
                    state->initial_mask = feature->maskSource();
                    state->initial_preview = feature->previewSource();
                    recordFrame(evidence, QStringLiteral("grade-100.jpg"), state->initial_preview);
                    feature->setShowMask(false);
                    next(Stage::Drag);
                    return;
                }
                next(Stage::Applied);
                feature->apply();
                return;
            case Stage::Drag: {
                const auto ms = state->step.elapsed();
                if (state->first_preview_ms < 0
                    && feature->previewSource() != state->initial_preview)
                    state->first_preview_ms = ms;
                if (ms < 260) {
                    feature->setStrength(1.0 - 0.60 * double(ms) / 260.0);
                    return;
                }
                if (feature->strength() != 0.4) {
                    feature->setStrength(0.4);
                    return;
                }
                if (!feature->canApply() || graded->property("status").toInt() != 1)
                    return;
                if (state->first_preview_ms < 0
                    || feature->previewSource() == state->initial_preview
                    || feature->maskSource() != state->initial_mask || !expectPristine()) {
                    fail(QStringLiteral("grade preview did not change independently of the mask"));
                    return;
                }
                state->applied_strength = feature->strength();
                metric("strength_first_frame_ms", state->first_preview_ms);
                metric("strength_settle_after_260ms_drag_ms", ms - 260);
                recordFrame(evidence, QStringLiteral("grade-40.jpg"), feature->previewSource());
                next(Stage::Applied);
                feature->apply();
                return;
            }
            case Stage::Applied:
                state->enhanced = editor.gradeStackForInterchange();
                if (!feature->applied()
                    || state->enhanced.grade_nodes.size() != state->before.grade_nodes.size() + 1
                    || state->enhanced.grade_nodes.last().local_mask_components.size() != 1
                    || std::abs(state->enhanced.grade_nodes.last().basic.exposure_stops) > 0.2
                    || std::abs(
                           state->enhanced.grade_nodes.last().opacity - state->applied_strength
                       ) > 1e-6) {
                    fail(
                        QStringLiteral("apply did not create the previewed editable mask and grade")
                    );
                    return;
                }
                next(Stage::Undone);
                editor.undo();
                return;
            case Stage::Undone:
                if (editor.gradeStackForInterchange() != state->before || feature->applied()) {
                    fail(QStringLiteral("one undo did not restore the original draft"));
                    return;
                }
                next(Stage::Redone);
                editor.redo();
                return;
            case Stage::Redone:
                if (editor.gradeStackForInterchange() != state->enhanced || !feature->applied()) {
                    fail(QStringLiteral("redo did not restore the same mask and grade"));
                    return;
                }
                editor.beginParameterEdit(QStringLiteral("node/strength"));
                feature->setStrength(0.6);
                editor.endParameterEdit(QStringLiteral("node/strength"));
                next(Stage::Strength);
                return;
            case Stage::Strength:
                state->enhanced.grade_nodes.last().opacity = 0.6;
                if (editor.gradeStackForInterchange() != state->enhanced) {
                    fail(QStringLiteral("post-apply strength changed more than node opacity"));
                    return;
                }
                exportPhoto();
                return;
            default:
                return;
            }
        }
    );
    timer->start();
}
