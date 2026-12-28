#include "raw_white_balance_smoke_harness.hpp"
#include "edit_controller.hpp"
#include "edit_performance_diagnostics.hpp"
#include "pipeline_run_controller.hpp"

#include <QCoreApplication>
#include <QDebug>
#include <QElapsedTimer>
#include <QMouseEvent>
#include <QPointer>
#include <QPointingDevice>
#include <QQmlApplicationEngine>
#include <QQuickItem>
#include <QQuickWindow>
#include <QTimer>
#include <QUrlQuery>
#include <QWindow>

#include <algorithm>
#include <cmath>
#include <memory>

namespace {

constexpr int pointer_steps = 48;
constexpr qint64 pointer_interval_ms = 16;

void pointer_event(
    QWindow& window,
    const QPointingDevice& mouse,
    const QEvent::Type type,
    const QPointF position,
    const qint64 timestamp
) {
    const auto button = type == QEvent::MouseMove ? Qt::NoButton : Qt::LeftButton;
    const auto buttons = type == QEvent::MouseButtonRelease ? Qt::NoButton : Qt::LeftButton;
    QMouseEvent event(type, position, window.mapToGlobal(position), button, buttons,
                      Qt::NoModifier, &mouse);
    event.setTimestamp(static_cast<quint64>(timestamp));
    QCoreApplication::sendEvent(&window, &event);
}

QString ready_generation(const QObject& workspace) {
    return workspace.property("readyPreviewGeneration").toString();
}

bool settled_preview(const QObject& workspace, const EditController& editor) {
    const auto generation = ready_generation(workspace);
    const auto histogram = editor.histogram();
    return !generation.isEmpty()
           && QUrlQuery(QUrl(editor.previewSource())).queryItemValue("generation") == generation
           && histogram.value("generation").toString() == generation
           && histogram.value("valid").toBool() && !histogram.value("updating").toBool()
           && !histogram.value("stale").toBool();
}

struct WhiteBalanceDrag {
    QPointer<QWindow> window;
    QPointer<QQuickItem> slider_input;
    QPointer<QQuickItem> handle_press;
    const QPointingDevice* mouse = nullptr;
    QPointF start;
    QPointF target;
    int steps = 0;
    int target_value = 0;
    int value_tolerance = 0;
    qint64 began_ms = 0;
    qint64 input_ms = 0;
    qint64 released_ms = -1;
    qint64 first_authored_ms = -1;
    int handle_release_step = -1;
    QString last_generation;
    QList<qint64> visible_ms;

    bool begin(QObject& workspace, const char* name, const qint64 now, const QPointingDevice& input) {
        auto* field = workspace.findChild<QQuickItem*>(QString::fromLatin1(name));
        auto* slider =
            field ? field->findChild<QQuickItem*>("shadowAdjustmentSliderInput") : nullptr;
        auto* handle =
            slider ? slider->findChild<QQuickItem*>("shadowInlineSliderHandle") : nullptr;
        if (!handle || !handle->isVisible() || !slider->isEnabled() || !slider->window()) {
            return false;
        }
        for (auto* parent = handle->parentItem(); parent; parent = parent->parentItem()) {
            const auto offset = parent->property("contentY");
            if (!offset.isValid() || !parent->property("contentHeight").isValid()) {
                continue;
            }
            const auto y = handle->mapToItem(parent, handle->boundingRect().center()).y();
            if (y < 0 || y >= parent->height()) {
                parent->setProperty("contentY", offset.toDouble() + y - parent->height() / 2.);
            }
        }
        const auto travel = slider->property("availableWidth").toDouble() - handle->width();
        if (travel <= 0.) {
            return false;
        }
        const auto center = handle->mapToItem(slider, handle->boundingRect().center());
        const double destination =
            slider->property("visualPosition").toDouble() > 0.50 ? 0.22 : 0.77;
        const auto target_x = slider->property("leftPadding").toDouble() + handle->width() / 2.
                              + destination * travel;
        const auto minimum = slider->property("from").toDouble();
        const auto range = slider->property("to").toDouble() - minimum;
        const auto step = slider->property("stepSize").toDouble();
        const auto logical = slider->property("mirrored").toBool() ? 1. - destination : destination;
        target_value = qRound(minimum + qRound(logical * range / step) * step);
        value_tolerance = qRound(std::ceil(range / travel + step));
        start = slider->mapToScene(center);
        target = slider->mapToScene(QPointF(target_x, center.y()));
        window = slider->window();
        mouse = &input;
        slider_input = slider;
        last_generation = ready_generation(workspace);
        began_ms = now;
        input_ms = now;
        pointer_event(*window, *mouse, QEvent::MouseButtonPress, start, now);
        for (auto* child : handle->childItems()) {
            if (child->property("pressed").toBool()) {
                handle_press = child;
                break;
            }
        }
        return slider->property("pressed").toBool() || handle_press;
    }

    void observe(const QObject& workspace, const EditController& editor, const qint64 now) {
        if (released_ms >= 0 || !window) {
            return;
        }
        const auto generation = ready_generation(workspace);
        if (!generation.isEmpty() && generation != last_generation) {
            last_generation = generation;
            if (visible_ms.isEmpty())
                log_edit_preview_phase("first-canvas-frame", generation.toULongLong());
            visible_ms.push_back(now - began_ms);
        }
        if (now - input_ms < pointer_interval_ms) {
            return;
        }
        input_ms = now;
        const auto position = start + (target - start) * (double(++steps) / pointer_steps);
        const auto temperature = editor.foundationWhiteBalanceTemperature();
        const auto tint = editor.foundationWhiteBalanceTint();
        const auto at_camera = editor.foundationWhiteBalanceAtCameraValue();
        pointer_event(*window, *mouse, QEvent::MouseMove, position, now);
        if (handle_press && handle_release_step < 0 && !handle_press->property("pressed").toBool()) {
            handle_release_step = steps;
        }
        if (first_authored_ms < 0 && (temperature != editor.foundationWhiteBalanceTemperature()
                                     || tint != editor.foundationWhiteBalanceTint()
                                     || at_camera != editor.foundationWhiteBalanceAtCameraValue())) {
            first_authored_ms = now - began_ms;
        }
        if (steps == pointer_steps) {
            released_ms = now;
            pointer_event(*window, *mouse, QEvent::MouseButtonRelease, position, now);
        }
    }
};

} // namespace

void installRawWhiteBalanceSmokeHarness(
    QQmlApplicationEngine& engine,
    PipelineRunController& pipeline,
    EditController& editor
) {
    struct State {
        int stage = 0;
        int temperature = 0;
        int tint = 0;
        QString initial_generation;
        // Keep injected grabs separate from Cocoa's physical pointer and hover events.
        QPointingDevice mouse{
            QStringLiteral("Shadow RAW white balance replay"), 0x53485742,
            QInputDevice::DeviceType::Mouse, QPointingDevice::PointerType::Generic,
            QInputDevice::Capability::Position, 1, 3
        };
        WhiteBalanceDrag drag;
        QElapsedTimer lifetime;
    };
    auto state = std::make_shared<State>();
    state->lifetime.start();
    auto* timer = new QTimer(&pipeline);
    timer->setInterval(8);
    timer->setTimerType(Qt::PreciseTimer);
    QObject::connect(timer, &QTimer::timeout, &pipeline, [&, state, timer] {
        const auto fail = [timer, state](const char* reason) {
            qCritical() << "RAW white balance acceptance failed" << state->stage << reason;
            timer->stop();
            QCoreApplication::exit(3);
        };
        const auto now = state->lifetime.elapsed();
        if (now > 240000) {
            fail("timeout");
            return;
        }
        if (pipeline.finished()) {
            if (state->stage != 4 || pipeline.completedCount() != pipeline.photoCount()
                || !pipeline.errorText().isEmpty()) {
                fail("editing session did not complete its export");
                return;
            }
            qInfo() << "RAW white balance acceptance passed: pointer drags, camera reset, "
                       "latest preview and export"
                    << state->temperature << state->tint;
            timer->stop();
            pipeline.cancel();
            return;
        }
        if (pipeline.busy() || !editor.active() || engine.rootObjects().isEmpty()) {
            return;
        }
        auto* root = engine.rootObjects().front();
        auto* workspace = root->findChild<QObject*>("pipelinePrecisionWorkspace");
        if (!workspace) {
            return;
        }
        if (state->stage == 1 || state->stage == 2) {
            if (!state->drag.window) {
                fail("inactive pointer window");
                return;
            }
            state->drag.observe(*workspace, editor, now);
            if (state->drag.released_ms < 0) {
                return;
            }
        }
        if (editor.stateBusy() || !settled_preview(*workspace, editor)) {
            return;
        }
        if (state->stage == 0) {
            if (!editor.foundationWhiteBalanceCameraValueAvailable()
                || !editor.foundationWhiteBalanceAtCameraValue()) {
                fail("camera calibration did not reach the RAW controls");
                return;
            }
            state->temperature = editor.foundationWhiteBalanceTemperature();
            state->tint = editor.foundationWhiteBalanceTint();
            state->initial_generation = ready_generation(*workspace);
            if (!state->drag.begin(*workspace, "foundationWhiteBalanceTemperatureSlider", now,
                                   state->mouse)) {
                fail("temperature pointer input is unavailable");
                return;
            }
            state->stage = 1;
            return;
        }
        if (ready_generation(*workspace) == state->initial_generation) {
            return;
        }
        if (state->stage == 1 || state->stage == 2) {
            const bool temperature = state->stage == 1;
            const int value = temperature ? editor.foundationWhiteBalanceTemperature()
                                          : editor.foundationWhiteBalanceTint();
            if (std::abs(value - state->drag.target_value) > state->drag.value_tolerance
                || editor.foundationWhiteBalanceAtCameraValue()
                || state->drag.visible_ms.isEmpty() || state->drag.first_authored_ms < 0) {
                qWarning() << "RAW WB drag sample" << "value" << value << "target"
                           << state->drag.target_value << "tolerance" << state->drag.value_tolerance
                           << "first_value_ms" << state->drag.first_authored_ms << "visible_frames"
                           << state->drag.visible_ms.size() << "handle_released_at_step"
                           << state->drag.handle_release_step << "slider_enabled"
                           << (state->drag.slider_input && state->drag.slider_input->isEnabled());
                fail("the RAW drag did not update the control and present a preview during input");
                return;
            }
            qInfo() << "RAW WB drag" << (temperature ? "temperature" : "tint") << "visible_ms"
                    << state->drag.visible_ms << "input_ms"
                    << state->drag.released_ms - state->drag.began_ms << "release_to_settled_ms"
                    << now - state->drag.released_ms;
            qInfo() << "RAW WB first frame" << (temperature ? "temperature" : "tint")
                    << "press_to_value_ms" << state->drag.first_authored_ms
                    << "value_to_visible_ms" << state->drag.visible_ms.front() - state->drag.first_authored_ms;
            state->initial_generation = ready_generation(*workspace);
        }
        if (state->stage == 1) {
            state->drag = {};
            if (!state->drag.begin(*workspace, "foundationWhiteBalanceTintSlider", now,
                                   state->mouse)) {
                fail("tint pointer input is unavailable");
                return;
            }
            state->stage = 2;
            return;
        }
        if (state->stage == 2) {
            auto* reset = workspace->findChild<QQuickItem*>("foundationWhiteBalanceResetButton");
            if (!reset || !reset->window() || !reset->isVisible() || !reset->isEnabled()) {
                fail("camera reset button is unavailable");
                return;
            }
            const auto center = reset->mapToScene(reset->boundingRect().center());
            pointer_event(*reset->window(), state->mouse, QEvent::MouseButtonPress, center, now);
            pointer_event(*reset->window(), state->mouse, QEvent::MouseButtonRelease, center, now);
            state->stage = 3;
            return;
        }
        if (state->stage == 3) {
            if (!editor.foundationWhiteBalanceAtCameraValue()
                || editor.foundationWhiteBalanceTemperature() != state->temperature
                || editor.foundationWhiteBalanceTint() != state->tint) {
                fail("camera reset changed the recorded white point");
                return;
            }
            qInfo() << "RAW camera white balance restored" << state->temperature << state->tint;
            state->stage = 4;
            pipeline.complete();
        }
    });
    timer->start();
}
