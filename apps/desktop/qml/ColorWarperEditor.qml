pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Item {
    id: root

    required property var controller
    property bool expanded: false
    property real availableMeshHeight: 520
    readonly property bool hasSelectedPoint: selectedPoint >= 0 && selectedPoint < controlPoints.length

    readonly property int gridSide: 5
    readonly property real maximumOffset: 0.32
    readonly property var controlPoints: controller ? controller.colorWarperControlPoints : []
    readonly property bool hasCompleteMesh: controlPoints.length === gridSide * gridSide
    // A 5×5 field needs enough room for a deliberate drag, but it should not
    // dominate the inspector or reserve a mystery-sized blank canvas.
    readonly property int meshDisplaySize: hasCompleteMesh
        ? expanded ? Math.max(120, Math.min(600, width - 4, availableMeshHeight))
                   : Math.max(154, Math.min(196, width - 4)) : 0
    readonly property bool editable: Boolean(controller && controller.active
                                              && controller.gradeNodeEnabled)
    readonly property real strength: {
        const revision = controller ? controller.parameterRevision : -1
        return revision >= 0 ? controller.parameterValue("color_warper_strength") : 1
    }

    property int selectedPoint: -1
    property bool gestureActive: false
    property int gesturePoint: -1
    property real lastPointerX: 0
    property real lastPointerY: 0
    property bool keyboardGesture: false
    activeFocusOnTab: editable
    Accessible.role: Accessible.Graphic
    Accessible.name: qsTr("Color map control grid")

    implicitWidth: 320
    implicitHeight: hasCompleteMesh ? meshDisplaySize + (expanded ? 166 : 64) : 0

    function clamp(value, lower, upper) {
        return Math.max(lower, Math.min(upper, value))
    }

    function point(index) {
        return index >= 0 && index < controlPoints.length ? controlPoints[index] : null
    }

    function sourceX(column) {
        return warperFrame.leftInset + warperFrame.meshPadding + column / (gridSide - 1)
            * warperFrame.meshWidth
    }

    function sourceY(row) {
        return warperFrame.topInset + warperFrame.meshPadding + row / (gridSide - 1)
            * warperFrame.meshHeight
    }

    function pointX(index) {
        const value = point(index)
        if (!value)
            return 0
        return sourceX(Number(value.column))
            + Number(value.aOffset) / maximumOffset * warperFrame.meshPadding
    }

    function pointY(index) {
        const value = point(index)
        if (!value)
            return 0
        return sourceY(Number(value.row))
            - Number(value.bOffset) / maximumOffset * warperFrame.meshPadding
    }

    function nearestPoint(x, y) {
        let closest = -1
        let closestDistance = 20 * 20
        for (let index = 0; index < controlPoints.length; ++index) {
            const dx = x - pointX(index)
            const dy = y - pointY(index)
            const distance = dx * dx + dy * dy
            if (distance <= closestDistance) {
                closest = index
                closestDistance = distance
            }
        }
        return closest
    }

    function beginPointGesture(index, x, y) {
        if (!editable || index < 0)
            return
        if (gestureActive)
            finishPointGesture()
        selectedPoint = index
        gestureActive = true
        gesturePoint = index
        lastPointerX = Number.isFinite(x) ? x : pointX(index)
        lastPointerY = Number.isFinite(y) ? y : pointY(index)
        controller.beginParameterEdit("color_warper/point/" + index)
    }

    function movePointGesture(x, y, modifiers) {
        if (!gestureActive || gesturePoint < 0)
            return
        const value = point(gesturePoint)
        if (!value)
            return
        // Relative movement retains the press offset and lets Shift change
        // sensitivity mid-drag without snapping the point to a new position.
        const factor = (modifiers & Qt.ShiftModifier) ? 0.1 : 1
        const scale = maximumOffset / warperFrame.meshPadding * factor
        const a = clamp(Number(value.aOffset) + (x - lastPointerX) * scale,
                        -maximumOffset, maximumOffset)
        const b = clamp(Number(value.bOffset) - (y - lastPointerY) * scale,
                        -maximumOffset, maximumOffset)
        lastPointerX = x
        lastPointerY = y
        controller.setColorWarperControlPoint(gesturePoint, a, b)
    }

    function setSelectedAxis(horizontal, value) {
        const selected = point(selectedPoint)
        if (selected && editable)
            controller.setColorWarperControlPoint(selectedPoint,
                horizontal ? value : Number(selected.aOffset),
                horizontal ? Number(selected.bOffset) : value)
    }

    function resetSelectedPoint() {
        if (!hasSelectedPoint || !editable)
            return
        finishPointGesture()
        controller.beginParameterEdit("color_warper/point/" + selectedPoint)
        controller.setColorWarperControlPoint(selectedPoint, 0, 0)
        controller.endParameterEdit("color_warper/point/" + selectedPoint)
    }

    function finishEditing() {
        finishPointGesture()
        // A typed but uncommitted value must never follow a new photo/node.
        if (axisA) {
            if (axisA.valueEditing) axisA.cancelValueEdit()
            axisA.finishGesture()
        }
        if (axisB) {
            if (axisB.valueEditing) axisB.cancelValueEdit()
            axisB.finishGesture()
        }
    }

    Keys.onPressed: event => {
        if (!editable)
            return
        const dx = event.key === Qt.Key_Right ? 1 : event.key === Qt.Key_Left ? -1 : 0
        const dy = event.key === Qt.Key_Up ? 1 : event.key === Qt.Key_Down ? -1 : 0
        if (!dx && !dy)
            return
        if (!hasSelectedPoint)
            selectedPoint = 12
        if (!keyboardGesture) {
            beginPointGesture(selectedPoint)
            keyboardGesture = true
        }
        const value = point(selectedPoint)
        const step = (event.modifiers & Qt.ShiftModifier) ? 0.0002 : 0.002
        controller.setColorWarperControlPoint(selectedPoint,
            clamp(Number(value.aOffset) + dx * step, -maximumOffset, maximumOffset),
            clamp(Number(value.bOffset) + dy * step, -maximumOffset, maximumOffset))
        event.accepted = true
    }
    Keys.onReleased: event => {
        if (keyboardGesture && [Qt.Key_Left, Qt.Key_Right, Qt.Key_Up, Qt.Key_Down].indexOf(event.key) >= 0) {
            if (!event.isAutoRepeat)
                finishPointGesture()
            event.accepted = true
        }
    }
    onActiveFocusChanged: {
        if (!activeFocus && keyboardGesture)
            finishPointGesture()
    }
    onVisibleChanged: {
        if (!visible)
            finishEditing()
        else
            warperCanvas.requestPaint()
    }
    Component.onDestruction: finishEditing()

    function finishPointGesture() {
        if (!gestureActive)
            return
        const index = gesturePoint
        gestureActive = false
        gesturePoint = -1
        keyboardGesture = false
        controller.endParameterEdit("color_warper/point/" + index)
    }

    function resetMesh() {
        finishEditing()
        selectedPoint = -1
        controller.resetColorWarper()
    }

    onControlPointsChanged: { if (visible) warperCanvas.requestPaint() }
    onSelectedPointChanged: warperCanvas.requestPaint()
    onEditableChanged: {
        if (!editable)
            finishEditing()
    }

    Connections {
        target: root.controller

        function onSelectedGradeNodeChanged() {
            root.finishEditing()
            root.selectedPoint = -1
        }

        function onSourceIdentityChanged() {
            root.finishEditing()
            root.selectedPoint = -1
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 7

        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: root.meshDisplaySize
            Layout.minimumHeight: root.meshDisplaySize
            Layout.maximumHeight: root.meshDisplaySize
            visible: root.hasCompleteMesh

            Rectangle {
                id: warperFrame
                objectName: "colorWarperFrame"

                readonly property real leftInset: 20
                readonly property real rightInset: 20
                readonly property real topInset: 20
                readonly property real bottomInset: 20
                readonly property real contentWidth: Math.max(1, width - leftInset - rightInset)
                readonly property real contentHeight: Math.max(1, height - topInset - bottomInset)
                // Reserve displacement room around the authored 5×5 anchors
                // so an edge point remains visible and can always be dragged
                // back from either extreme.
                readonly property real meshPadding: Math.max(12,
                    Math.min(contentWidth, contentHeight) * 0.12)
                readonly property real meshWidth: Math.max(1, contentWidth - meshPadding * 2)
                readonly property real meshHeight: Math.max(1, contentHeight - meshPadding * 2)

                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(parent.width, parent.height)
                height: width
                radius: 5
                color: Theme.chrome
                border.color: root.activeFocus ? Theme.focusRing : Theme.borderStrong
                clip: true

                // Do not make the color field depend on Canvas repaint timing.
                // The Canvas adds the editable grid and points; these two layers
                // make the Oklab axes visible even during an asynchronous QML
                // layout or a delayed Canvas paint.
                Rectangle {
                    anchors.fill: parent
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0; color: "#58a976" }
                        GradientStop { position: 0.5; color: Theme.chrome }
                        GradientStop { position: 1; color: "#d96969" }
                    }
                }

                Rectangle {
                    anchors.fill: parent
                    opacity: 0.44
                    gradient: Gradient {
                        GradientStop { position: 0; color: "#e6c45c" }
                        GradientStop { position: 0.5; color: "transparent" }
                        GradientStop { position: 1; color: "#638bd4" }
                    }
                }

                Canvas {
                    id: warperCanvas

                    anchors.fill: parent

                    onPaint: {
                        const context = getContext("2d")
                        context.reset()
                        context.clearRect(0, 0, width, height)
                        if (!root.hasCompleteMesh)
                            return

                        const horizontalField = context.createLinearGradient(
                            warperFrame.leftInset, 0,
                            width - warperFrame.rightInset, 0)
                        horizontalField.addColorStop(0, "#58a976")
                        horizontalField.addColorStop(0.5, Theme.chrome)
                        horizontalField.addColorStop(1, "#d96969")
                        context.fillStyle = horizontalField
                        context.fillRect(0, 0, width, height)

                        context.globalAlpha = 0.44
                        const verticalField = context.createLinearGradient(
                            0, warperFrame.topInset, 0,
                            height - warperFrame.bottomInset)
                        verticalField.addColorStop(0, "#e6c45c")
                        verticalField.addColorStop(0.5, "transparent")
                        verticalField.addColorStop(1, "#638bd4")
                        context.fillStyle = verticalField
                        context.fillRect(0, 0, width, height)
                        context.globalAlpha = 1

                        context.lineWidth = 1
                        context.strokeStyle = Theme.curveGrid
                        for (let index = 0; index < root.gridSide; ++index) {
                            context.beginPath()
                            context.moveTo(root.sourceX(index), warperFrame.topInset)
                            context.lineTo(root.sourceX(index), height - warperFrame.bottomInset)
                            context.stroke()
                            context.beginPath()
                            context.moveTo(warperFrame.leftInset, root.sourceY(index))
                            context.lineTo(width - warperFrame.rightInset, root.sourceY(index))
                            context.stroke()
                        }

                        context.lineWidth = 1.5
                        context.lineJoin = "round"
                        context.strokeStyle = Theme.accent
                        for (let row = 0; row < root.gridSide; ++row) {
                            context.beginPath()
                            for (let column = 0; column < root.gridSide; ++column) {
                                const index = row * root.gridSide + column
                                if (column === 0)
                                    context.moveTo(root.pointX(index), root.pointY(index))
                                else
                                    context.lineTo(root.pointX(index), root.pointY(index))
                            }
                            context.stroke()
                        }
                        for (let column = 0; column < root.gridSide; ++column) {
                            context.beginPath()
                            for (let row = 0; row < root.gridSide; ++row) {
                                const index = row * root.gridSide + column
                                if (row === 0)
                                    context.moveTo(root.pointX(index), root.pointY(index))
                                else
                                    context.lineTo(root.pointX(index), root.pointY(index))
                            }
                            context.stroke()
                        }

                        for (let index = 0; index < root.controlPoints.length; ++index) {
                            const selected = index === root.selectedPoint
                            context.beginPath()
                            context.arc(root.pointX(index), root.pointY(index), selected ? 5.5 : 4,
                                        0, Math.PI * 2)
                            context.fillStyle = selected ? Theme.accent : Theme.panelRaised
                            context.fill()
                            context.lineWidth = selected ? 2 : 1
                            context.strokeStyle = Theme.accentHandleBorder
                            context.stroke()
                        }
                    }

                    Component.onCompleted: requestPaint()
                    onWidthChanged: requestPaint()
                    onHeightChanged: requestPaint()
                }

                Label {
                    anchors.left: parent.left
                    anchors.leftMargin: 5
                    anchors.verticalCenter: parent.verticalCenter
                    text: qsTr("Green")
                    color: Theme.textMuted
                    font.pixelSize: root.expanded ? Theme.fontMeta : Theme.fontMicro
                    rotation: -90
                    transformOrigin: Item.Center
                }

                Label {
                    anchors.right: parent.right
                    anchors.rightMargin: 5
                    anchors.verticalCenter: parent.verticalCenter
                    text: qsTr("Red")
                    color: Theme.textMuted
                    font.pixelSize: root.expanded ? Theme.fontMeta : Theme.fontMicro
                    rotation: 90
                    transformOrigin: Item.Center
                }

                Label {
                    anchors.top: parent.top
                    anchors.topMargin: 3
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: qsTr("Yellow")
                    color: Theme.textMuted
                    font.pixelSize: root.expanded ? Theme.fontMeta : Theme.fontMicro
                }

                Label {
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 3
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: qsTr("Blue")
                    color: Theme.textMuted
                    font.pixelSize: root.expanded ? Theme.fontMeta : Theme.fontMicro
                }

                MouseArea {
                    objectName: "colorWarperPointer"
                    anchors.fill: parent
                    enabled: root.editable
                    hoverEnabled: true
                    cursorShape: containsMouse ? Qt.CrossCursor : Qt.ArrowCursor
                    onPressed: mouse => {
                        const index = root.nearestPoint(mouse.x, mouse.y)
                        if (index < 0)
                            return
                        root.forceActiveFocus(Qt.MouseFocusReason)
                        root.beginPointGesture(index, mouse.x, mouse.y)
                    }
                    onPositionChanged: mouse => {
                        if (pressed)
                            root.movePointGesture(mouse.x, mouse.y, mouse.modifiers)
                    }
                    onReleased: root.finishPointGesture()
                    onCanceled: root.finishPointGesture()
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: 14
            Layout.rightMargin: 14
            Layout.preferredHeight: root.hasCompleteMesh ? implicitHeight : 0
            visible: root.hasCompleteMesh

            Label {
                Layout.fillWidth: true
                visible: root.expanded
                text: root.hasSelectedPoint ? qsTr("Control point %1").arg(root.selectedPoint + 1)
                                           : qsTr("Select a control point")
                font.pixelSize: Theme.fontMeta
                color: Theme.textSecondary
            }
            Item { Layout.fillWidth: true; visible: !root.expanded }
            ShadowIconButton {
                objectName: "colorWarperResetPoint"
                visible: root.expanded
                buttonSize: 26
                iconSize: 16
                source: "qrc:/icons/reset-all.svg"
                toolTipText: qsTr("Reset selected point")
                accessibleName: toolTipText
                enabled: root.editable && root.hasSelectedPoint
                onClicked: root.resetSelectedPoint()
            }

            ShadowIconButton {
                buttonSize: 26
                iconSize: 16
                source: "qrc:/icons/reset-all.svg"
                variant: ShadowIconButton.Ghost
                toolTipText: qsTr("Reset color map")
                accessibleName: toolTipText
                enabled: root.editable
                onClicked: root.resetMesh()
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.leftMargin: 14
            Layout.rightMargin: 14
            visible: root.expanded
            spacing: 6
            ShadowSlider {
                id: axisA
                objectName: "colorWarperAxisA"
                Layout.fillWidth: true
                label: qsTr("Green / Red")
                labelWidth: 84
                valueWidth: 64
                from: -root.maximumOffset
                to: root.maximumOffset
                neutralValue: 0
                stepSize: 0.0001
                decimals: 4
                value: root.hasSelectedPoint ? Number(root.point(root.selectedPoint).aOffset) : 0
                enabled: root.editable && root.hasSelectedPoint
                onGestureStarted: {
                    root.finishPointGesture()
                    root.controller.beginParameterEdit("color_warper/point/" + root.selectedPoint)
                }
                onEdited: value => root.setSelectedAxis(true, value)
                onGestureFinished: root.controller.endParameterEdit("color_warper/point/" + root.selectedPoint)
            }
            ShadowSlider {
                id: axisB
                objectName: "colorWarperAxisB"
                Layout.fillWidth: true
                label: qsTr("Blue / Yellow")
                labelWidth: 84
                valueWidth: 64
                from: -root.maximumOffset
                to: root.maximumOffset
                neutralValue: 0
                stepSize: 0.0001
                decimals: 4
                value: root.hasSelectedPoint ? Number(root.point(root.selectedPoint).bOffset) : 0
                enabled: root.editable && root.hasSelectedPoint
                onGestureStarted: {
                    root.finishPointGesture()
                    root.controller.beginParameterEdit("color_warper/point/" + root.selectedPoint)
                }
                onEdited: value => root.setSelectedAxis(false, value)
                onGestureFinished: root.controller.endParameterEdit("color_warper/point/" + root.selectedPoint)
            }
        }

        ShadowSlider {
            visible: root.hasCompleteMesh
            Layout.fillWidth: true
            Layout.leftMargin: 14
            Layout.rightMargin: 14
            Layout.preferredHeight: visible ? implicitHeight : 0
            label: qsTr("Strength")
            from: 0.0
            to: 1.0
            neutralValue: 1.0
            stepSize: 0.01
            decimals: 0
            displayMultiplier: 100
            suffix: "%"
            value: root.strength
            onGestureStarted: root.controller.beginParameterEdit("color_warper_strength")
            onEdited: value => root.controller.setParameterValue("color_warper_strength", value)
            onGestureFinished: root.controller.endParameterEdit("color_warper_strength")
        }
    }
}
