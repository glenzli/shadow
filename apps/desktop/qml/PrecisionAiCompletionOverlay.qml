pragma ComponentBehavior: Bound
pragma Translator: PrecisionWorkspace

import QtQuick

// Transient authoring only. The controller owns normalized brush points and
// candidate identity; accepted pixels enter the photo Recipe through the fixed
// AI Completion node.
Item {
    id: overlay

    required property var editor
    property bool interactionEnabled: false
    readonly property real coverageScale:
        Math.min(1, 1536 / Math.max(1, width, height))
    visible: editor.imageCompletionActive

    Image {
        anchors.fill: parent
        z: 1
        source: overlay.editor.imageCompletionCandidateSource
        visible: overlay.editor.imageCompletionHasCandidate
        fillMode: Image.Stretch
        asynchronous: false
        cache: false
        smooth: true
    }

    Canvas {
        id: selectionCanvas
        objectName: "imageCompletionSelectionCanvas"
        visible: overlay.visible && !overlay.editor.imageCompletionHasCandidate
        width: visible ? Math.max(1, Math.round(overlay.width * overlay.coverageScale)) : 1
        height: visible ? Math.max(1, Math.round(overlay.height * overlay.coverageScale)) : 1
        z: 2
        renderTarget: Canvas.Image
        opacity: 0.45
        antialiasing: true
        transform: Scale {
            xScale: overlay.width / selectionCanvas.width
            yScale: overlay.height / selectionCanvas.height
        }

        property bool replayNeeded: true
        property var pendingPoints: []
        property var lastPaintedPoint: null
        readonly property real shorterEdge: Math.min(width, height)

        function invalidateCoverage() {
            replayNeeded = true
            pendingPoints = []
            lastPaintedPoint = null
            if (visible && available)
                requestPaint()
        }

        function enqueuePoint(x, y, radius, erase, strokeId) {
            if (!visible || !available)
                return
            if (replayNeeded) {
                requestPaint()
                return
            }
            const previous = pendingPoints.length > 0
                ? pendingPoints[pendingPoints.length - 1] : lastPaintedPoint
            const start = previous !== null && previous.strokeId === strokeId
                ? previous : { x, y, radius }
            const padding = Math.max(start.radius, radius) * shorterEdge + 2
            const left = Math.min(start.x, x) * width - padding
            const top = Math.min(start.y, y) * height - padding
            const right = Math.max(start.x, x) * width + padding
            const bottom = Math.max(start.y, y) * height + padding
            pendingPoints.push({ x, y, radius, erase, strokeId })
            markDirty(Qt.rect(left, top, right - left, bottom - top))
        }

        function fillDisc(context, x, y, radius) {
            context.beginPath()
            context.arc(x, y, radius, 0, Math.PI * 2)
            context.fill()
        }

        function paintPoint(context, previous, point) {
            const x = point.x * width
            const y = point.y * height
            const radius = point.radius * shorterEdge
            context.globalCompositeOperation = point.erase ? "destination-out" : "source-over"
            if (previous === null || previous.strokeId !== point.strokeId) {
                fillDisc(context, x, y, radius)
                return
            }
            const startX = previous.x * width
            const startY = previous.y * height
            const startRadius = previous.radius * shorterEdge
            if (startRadius === radius && (startX !== x || startY !== y)) {
                context.lineWidth = radius * 2
                context.beginPath()
                context.moveTo(startX, startY)
                context.lineTo(x, y)
                context.stroke()
                return
            }
            const dx = x - startX
            const dy = y - startY
            const distance = Math.hypot(dx, dy)
            if (distance <= Math.abs(startRadius - radius)) {
                if (startRadius > radius)
                    fillDisc(context, startX, startY, startRadius)
                else
                    fillDisc(context, x, y, radius)
                return
            }
            // Connect the two endpoint discs along their outer tangents when
            // the radius changes within a stroke.
            const along = (startRadius - radius) / distance
            const across = Math.sqrt(1 - along * along)
            const nx = dx / distance * along
            const ny = dy / distance * along
            const tx = -dy / distance * across
            const ty = dx / distance * across
            context.beginPath()
            context.moveTo(startX + (nx + tx) * startRadius, startY + (ny + ty) * startRadius)
            context.lineTo(x + (nx + tx) * radius, y + (ny + ty) * radius)
            context.lineTo(x + (nx - tx) * radius, y + (ny - ty) * radius)
            context.lineTo(startX + (nx - tx) * startRadius, startY + (ny - ty) * startRadius)
            context.closePath()
            context.fill()
            fillDisc(context, startX, startY, startRadius)
            fillDisc(context, x, y, radius)
        }

        onAvailableChanged: invalidateCoverage()
        onWidthChanged: invalidateCoverage()
        onHeightChanged: invalidateCoverage()
        onVisibleChanged: invalidateCoverage()
        onPaint: {
            if (!visible || !available)
                return
            const context = getContext("2d")
            const points = replayNeeded ? overlay.editor.imageCompletionBrushPoints() : pendingPoints
            pendingPoints = []
            if (replayNeeded) {
                context.globalCompositeOperation = "source-over"
                context.clearRect(0, 0, width, height)
                replayNeeded = false
                lastPaintedPoint = null
            }
            // The bitmap represents coverage at full opacity. Apply the tint
            // once when compositing it over the source photo.
            context.fillStyle = "#eb4e71"
            context.strokeStyle = "#eb4e71"
            context.lineCap = "round"
            let previous = lastPaintedPoint
            for (let index = 0; index < points.length; ++index) {
                const point = points[index]
                paintPoint(context, previous, point)
                previous = point
            }
            lastPaintedPoint = previous
            context.globalCompositeOperation = "source-over"
        }
    }

    MouseArea {
        id: brushInput
        anchors.fill: parent
        z: 3
        enabled: overlay.interactionEnabled
            && overlay.editor.imageCompletionActive
            && !overlay.editor.imageCompletionBusy
        acceptedButtons: Qt.LeftButton
        hoverEnabled: true
        preventStealing: true
        cursorShape: Qt.CrossCursor
        property int strokeId: 0

        function append(mouse) {
            if (strokeId === 0 || width <= 0 || height <= 0)
                return
            overlay.editor.addImageCompletionBrushPoint(
                Math.max(0, Math.min(1, mouse.x / width)),
                Math.max(0, Math.min(1, mouse.y / height)),
                strokeId)
        }

        onPressed: mouse => {
            strokeId = overlay.editor.beginImageCompletionStroke()
            append(mouse)
        }
        onPositionChanged: mouse => {
            if (pressed)
                append(mouse)
        }
        onReleased: mouse => {
            append(mouse)
            strokeId = 0
        }
        onCanceled: strokeId = 0
    }

    Rectangle {
        readonly property real brushRadius: overlay.editor.imageCompletionEraseMode
            ? overlay.editor.imageCompletionBrushRadius
            : Math.min(0.25, overlay.editor.imageCompletionBrushRadius
                + overlay.editor.imageCompletionSelectionExpansion)
        width: Math.max(3, 2 * brushRadius * Math.min(overlay.width, overlay.height))
        height: width
        x: brushInput.mouseX - width / 2
        y: brushInput.mouseY - height / 2
        z: 4
        visible: brushInput.enabled && brushInput.containsMouse
            && !overlay.editor.imageCompletionHasCandidate
        radius: width / 2
        color: "transparent"
        border.color: "#a0000000"

        Rectangle {
            anchors.fill: parent
            anchors.margins: 1
            radius: width / 2
            color: "transparent"
            border.color: "#e0ffffff"
        }
    }

    Connections {
        target: overlay.editor
        function onImageCompletionBrushPointAdded(x, y, radius, erase, strokeId) {
            selectionCanvas.enqueuePoint(x, y, radius, erase, strokeId)
        }
        function onImageCompletionBrushReset() {
            selectionCanvas.invalidateCoverage()
        }
    }
}
