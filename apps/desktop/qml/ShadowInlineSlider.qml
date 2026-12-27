pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls

Slider {
    id: control
    objectName: adjustmentFocusTarget ? "shadowAdjustmentSliderInput" : ""

    property real neutralValue: from
    property bool showNeutralMarker: neutralValue > from && neutralValue < to
    // Most adjustments visualize distance from their neutral value. A
    // non-negative amount whose default is its maximum is different: filling
    // from that maximum makes 0% look full and 100% look empty. Detect that
    // common amount contract by default while still allowing a caller to
    // override it explicitly.
    property bool fillFromMinimum: from >= 0
        && Math.abs(neutralValue - to)
            <= Math.max(0.0000001, Math.abs(to - from) * 0.0000001)
    property color accent: Theme.accent
    property bool semanticTrack: false
    property color trackStartColor: Theme.track
    property color trackMiddleColor: Theme.track
    property color trackEndColor: Theme.track
    property string toolTipText: ""
    // Only public adjustment rows opt into vertical focus traversal. Direct
    // inline sliders in toolbars and settings keep their existing key model.
    property bool adjustmentFocusTarget: false
    property bool handleDragActive: false
    property bool startDragOnHorizontalEdit: false

    readonly property real logicalNeutralPosition: to === from
        ? 0 : Math.max(0, Math.min(1, (neutralValue - from) / (to - from)))
    readonly property real neutralPosition: mirrored
        ? 1 - logicalNeutralPosition : logicalNeutralPosition
    readonly property real minimumVisualPosition: mirrored ? 1 : 0
    readonly property real fillStartPosition: fillFromMinimum
        ? Math.min(visualPosition, minimumVisualPosition)
        : Math.min(visualPosition, neutralPosition)
    readonly property real fillEndPosition: fillFromMinimum
        ? Math.max(visualPosition, minimumVisualPosition)
        : Math.max(visualPosition, neutralPosition)

    signal resetRequested(real value)
    signal focusTraversalStarted()
    signal handleDragStarted()
    signal handleDragFinished()

    implicitWidth: 112
    implicitHeight: 22
    hoverEnabled: true
    focusPolicy: Qt.StrongFocus
    activeFocusOnTab: adjustmentFocusTarget

    // Qt's value interface writes `value` without emitting Slider.moved().
    // Give assistive input its own bound value so model-driven changes remain
    // passive, while accessibility edits follow the same authoring route as
    // mouse and keyboard input.
    Accessible.ignored: true
    Item {
        id: accessibleInput
        objectName: "shadowSliderAccessibleInput"
        anchors.fill: parent
        property real value: control.value
        readonly property real minimumValue: Math.min(control.from, control.to)
        readonly property real maximumValue: Math.max(control.from, control.to)
        readonly property real stepSize: control.stepSize > 0 ? control.stepSize : 0.1
        property bool ready: false
        Component.onCompleted: ready = true
        Accessible.role: Accessible.Slider
        Accessible.name: control.Accessible.name
        Accessible.description: control.Accessible.description
        Accessible.focusable: true
        Accessible.focused: control.activeFocus
        Accessible.onIncreaseAction: applyValue(control.value + stepSize)
        Accessible.onDecreaseAction: applyValue(control.value - stepSize)
        onActiveFocusChanged: {
            if (activeFocus)
                control.forceActiveFocus(Qt.OtherFocusReason)
        }
        onValueChanged: {
            if (ready && value !== control.value)
                applyValue(value)
        }
        function applyValue(requested) {
            if (control.enabled && Number.isFinite(requested)) {
                let bounded = Math.max(minimumValue, Math.min(maximumValue, requested))
                if (control.stepSize > 0) {
                    bounded = control.from + Math.round(
                        (bounded - control.from) / control.stepSize) * control.stepSize
                    bounded = Math.max(minimumValue, Math.min(maximumValue, bounded))
                }
                if (Math.abs(bounded - control.value) > 0.0000001) {
                    control.editValue(bounded)
                }
            }
            value = Qt.binding(() => control.value)
        }
    }

    // Script assignment would permanently remove a caller's model binding.
    // Temporarily override it while delivering moved(), then restore that
    // binding so undo, variant switching, and later model updates stay live.
    Binding {
        id: editOverride
        target: control
        property: "value"
        value: 0
        when: false
        restoreMode: Binding.RestoreBinding
    }

    function editValue(nextValue) {
        editOverride.value = nextValue
        editOverride.when = true
        control.moved()
        editOverride.when = false
    }

    function requestNeutralReset() {
        const boundedNeutral = Math.max(from, Math.min(to, neutralValue))
        if (!enabled || Math.abs(value - boundedNeutral) < 0.0000001)
            return
        resetRequested(boundedNeutral)
    }

    function moveAdjustmentFocus(forward) {
        if (!adjustmentFocusTarget)
            return false

        let candidate = control.nextItemInFocusChain(forward)
        while (candidate && candidate !== control) {
            if (candidate.objectName === "shadowAdjustmentSliderInput"
                    && candidate.enabled && candidate.visible) {
                control.focusTraversalStarted()
                candidate.forceActiveFocus(Qt.TabFocusReason)
                return true
            }
            candidate = candidate.nextItemInFocusChain(forward)
        }
        // Adjustment rows reserve vertical arrows for traversal even at a
        // boundary; falling through would make Up/Down unexpectedly edit the
        // horizontal value.
        return true
    }

    Keys.onUpPressed: event => {
        event.accepted = control.moveAdjustmentFocus(false)
    }
    Keys.onDownPressed: event => {
        event.accepted = control.moveAdjustmentFocus(true)
    }

    background: Rectangle {
        x: control.leftPadding
        y: control.topPadding + control.availableHeight / 2 - height / 2
        width: control.availableWidth
        height: control.semanticTrack ? 5 : 3
        radius: height / 2
        color: control.enabled ? Theme.track : Theme.borderDisabled
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop {
                position: 0
                color: control.enabled && control.semanticTrack
                    ? control.trackStartColor : Theme.track
            }
            GradientStop {
                position: 0.5
                color: control.enabled && control.semanticTrack
                    ? control.trackMiddleColor : Theme.track
            }
            GradientStop {
                position: 1
                color: control.enabled && control.semanticTrack
                    ? control.trackEndColor : Theme.track
            }
        }

        Rectangle {
            visible: !control.semanticTrack
            x: control.fillStartPosition * parent.width
            width: (control.fillEndPosition - control.fillStartPosition)
                * parent.width
            height: parent.height
            radius: parent.radius
            color: control.enabled ? control.accent : Theme.textDisabled
        }

        Rectangle {
            visible: control.showNeutralMarker
            x: Math.round(control.neutralPosition * parent.width) - width / 2
            y: -2
            width: 1
            height: parent.height + 4
            color: control.enabled ? Theme.textMuted : Theme.textDisabled
        }
    }

    handle: Rectangle {
        id: handleItem
        objectName: "shadowInlineSliderHandle"
        x: control.leftPadding
            + control.visualPosition * (control.availableWidth - width)
        y: control.topPadding + control.availableHeight / 2 - height / 2
        implicitWidth: 12
        implicitHeight: 12
        radius: 6
        color: !control.enabled
            ? Theme.buttonDisabledSurface
            : (control.pressed || handleMouse.pressed)
                ? Theme.accentHover : Theme.panelRaised
        border.width: control.visualFocus ? 2 : 1
        border.color: !control.enabled
            ? Theme.borderDisabled
            : control.visualFocus ? Theme.focusRing : control.accent

        Behavior on color {
            ColorAnimation { duration: 80 }
        }

        // The thumb starts one gesture after meaningful movement and leaves
        // an ordinary click available to the double-click recognizer.
        MouseArea {
            id: handleMouse

            anchors.fill: parent
            anchors.margins: -5
            enabled: control.enabled
            acceptedButtons: Qt.LeftButton
            hoverEnabled: true
            cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor

            property real pressCenterOffset: 0
            property point pressPoint: Qt.point(0, 0)

            function pointInControl(mouse) {
                return mapToItem(control, mouse.x, mouse.y)
            }

            function finishDrag() {
                if (!control.handleDragActive)
                    return
                control.handleDragActive = false
                control.handleDragFinished()
            }

            onPressed: mouse => {
                const point = pointInControl(mouse)
                pressPoint = point
                pressCenterOffset = point.x
                    - (handleItem.x + handleItem.width / 2)
                control.forceActiveFocus(Qt.MouseFocusReason)
            }

            onPositionChanged: mouse => {
                if (!pressed)
                    return
                const point = pointInControl(mouse)
                const starting = !control.handleDragActive
                if (starting) {
                    const dx = point.x - pressPoint.x
                    const dy = point.y - pressPoint.y
                    const moved = control.startDragOnHorizontalEdit
                        ? Math.abs(dx) >= 1 : Math.sqrt(dx * dx + dy * dy) >= 4
                    if (!moved)
                        return
                }

                const travel = control.availableWidth - handleItem.width
                if (travel <= 0)
                    return
                const minimumCenter = control.leftPadding + handleItem.width / 2
                const maximumCenter = minimumCenter + travel
                const desiredCenter = Math.max(minimumCenter, Math.min(
                    maximumCenter, point.x - pressCenterOffset))
                const visual = (desiredCenter - minimumCenter) / travel
                const logical = control.mirrored ? 1 - visual : visual
                let nextValue = control.from
                    + logical * (control.to - control.from)
                if (control.stepSize > 0) {
                    nextValue = control.from + Math.round(
                        (nextValue - control.from) / control.stepSize)
                        * control.stepSize
                }
                nextValue = Math.max(control.from, Math.min(control.to, nextValue))
                if (starting) {
                    if (control.startDragOnHorizontalEdit
                            && Math.abs(nextValue - control.value) < 0.0000001)
                        return
                    control.handleDragActive = true
                    control.handleDragStarted()
                }
                control.editValue(nextValue)
            }

            onReleased: finishDrag()
            onCanceled: finishDrag()
            onDoubleClicked: mouse => {
                mouse.accepted = true
                control.requestNeutralReset()
            }
        }
    }

    ToolTip {
        id: toolTip

        parent: control
        visible: control.enabled && control.hovered
            && !control.pressed && control.toolTipText.length > 0
        delay: 450
        timeout: 4000
        text: control.toolTipText
        x: Math.round((control.width - width) / 2)
        y: control.height + 6

        contentItem: Label {
            text: toolTip.text
            color: Theme.textPrimary
            font.pixelSize: Theme.fontMeta
            font.weight: Font.Medium
        }

        background: Rectangle {
            radius: Theme.compactControlRadius
            color: Theme.panelRaised
            border.width: 1
            border.color: Theme.borderStrong
        }
    }
}
