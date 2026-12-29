pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// Owns the compact, time-aware ordinary-life collection entry. Travel keeps
// its destination hierarchy in its own component below.
ColumnLayout {
    id: daily
    objectName: "reviewDailyCollection"

    required property var workspace
    visible: workspace.personalProfile.hasLivingPlaces
    spacing: 3

    function activateDaily() {
        workspace.applyDailyCollection()
    }

    Label {
        Layout.fillWidth: true
        Layout.leftMargin: 10
        Layout.topMargin: 6
        Layout.bottomMargin: 3
        text: qsTr("DAILY")
        color: Theme.textMuted
        renderType: Theme.controlTextRenderType
        font.pixelSize: Theme.fontMeta
        font.weight: Font.DemiBold
    }

    Rectangle {
        id: dailyRow
        readonly property bool selected: daily.workspace.isDailyCollectionActive()
        Layout.fillWidth: true
        Layout.preferredHeight: Theme.compactControlHeight
        radius: Theme.compactControlRadius
        color: selected ? Theme.accentSelectionSurface
            : dailyMouse.containsMouse ? Theme.buttonGhostHover : Theme.transparent

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 9
            spacing: 7

            ShadowIcon {
                source: "qrc:/icons/location-pin.svg"
                size: 14
                color: dailyRow.selected ? Theme.accentSelectionText : Theme.textSecondary
            }
            Label {
                Layout.fillWidth: true
                text: qsTr("Daily")
                color: dailyRow.selected ? Theme.accentSelectionText : Theme.textSecondary
                renderType: Theme.controlTextRenderType
                font.pixelSize: Theme.fontBody
                font.weight: dailyRow.selected ? Font.DemiBold : Font.Medium
            }
            BusyIndicator {
                visible: daily.workspace.controller.travelCollectionsBusy
                running: visible
                Layout.preferredWidth: 14
                Layout.preferredHeight: 14
            }
            Label {
                visible: !daily.workspace.controller.travelCollectionsBusy
                text: qsTr("%L1").arg(daily.workspace.controller.dailyPhotoCount)
                color: Theme.textMuted
                renderType: Theme.controlTextRenderType
                font.pixelSize: Theme.fontMeta
            }
        }

        MouseArea {
            id: dailyMouse
            objectName: "dailyCollectionMouse"
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: daily.activateDaily()
        }
    }
}
