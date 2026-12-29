pragma ComponentBehavior: Bound

import QtQuick

Item {
    id: overlay
    required property var controller
    required property bool interactionEnabled
    visible: interactionEnabled

    readonly property bool guiding: visible && controller.promptMode > 0

    Image {
        objectName: "subjectEmphasisCandidateOverlay"
        anchors.fill: parent
        source: overlay.visible && overlay.controller.hasMask
            && (overlay.controller.showMask
                || (overlay.controller.previewEnabled && overlay.controller.hasAdjustment
                    && overlay.controller.strength > 0 && overlay.controller.previewSource.length === 0))
            ? overlay.controller.maskSource : ""
        fillMode: Image.Stretch
        cache: false
        asynchronous: true
    }

    readonly property rect shownBox: {
        if (!controller)
            return Qt.rect(0, 0, 0, 0)
        if (pointer.pressed && controller.promptMode === 1)
            return Qt.rect(Math.min(pointer.start.x, pointer.end.x),
                           Math.min(pointer.start.y, pointer.end.y),
                           Math.abs(pointer.start.x - pointer.end.x),
                           Math.abs(pointer.start.y - pointer.end.y))
        return controller.promptBox
    }
    Rectangle {
        visible: overlay.guiding && width > 0 && height > 0
        x: overlay.shownBox.x * overlay.width
        y: overlay.shownBox.y * overlay.height
        width: overlay.shownBox.width * overlay.width
        height: overlay.shownBox.height * overlay.height
        color: "transparent"
        border.color: "white"
        border.width: 1
    }
    Repeater {
        model: overlay.guiding ? overlay.controller.promptPoints : []
        Rectangle {
            required property var modelData
            x: modelData.x * overlay.width - width / 2
            y: modelData.y * overlay.height - height / 2
            id: marker
            width: 17
            height: 17
            radius: width / 2
            color: modelData.foreground ? Theme.labelGreen : Theme.labelRed
            border.color: "white"
            Text {
                anchors.centerIn: parent
                text: marker.modelData.foreground ? "+" : "−"
                color: "white"
                font.bold: true
                font.pixelSize: 12
            }
        }
    }
    MouseArea {
        id: pointer
        objectName: "subjectEmphasisPromptSurface"
        anchors.fill: parent
        enabled: overlay.guiding && !overlay.controller.selectionBusy
        preventStealing: true
        cursorShape: Qt.CrossCursor
        property point start
        property point end
        function normalized(px, py) {
            return Qt.point(Math.max(0, Math.min(1, px / Math.max(1, width))),
                            Math.max(0, Math.min(1, py / Math.max(1, height))))
        }
        onPressed: event => {
            start = normalized(event.x, event.y)
            end = start
        }
        onPositionChanged: event => {
            if (pressed && overlay.controller.promptMode === 1)
                end = normalized(event.x, event.y)
        }
        onReleased: event => {
            const point = normalized(event.x, event.y)
            if (overlay.controller.promptMode === 1)
                overlay.controller.setBox(start.x, start.y, point.x, point.y)
            else
                overlay.controller.addPoint(point.x, point.y)
        }
    }
}
