pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Item {
    id: pane
    objectName: "settingsShortcutsPane"
    required property var preferences

    property string recordingAction: ""
    property string feedback: ""

    function cancelCapture() {
        recordingAction = ""
        feedback = ""
    }

    function startCapture(action) {
        recordingAction = action
        feedback = ""
        capture.forceActiveFocus(Qt.OtherFocusReason)
    }

    onVisibleChanged: if (!visible) cancelCapture()

    ColumnLayout {
        anchors.fill: parent
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            spacing: 12

            Label {
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                renderType: Theme.controlTextRenderType
                color: Theme.textSecondary
                text: pane.recordingAction.length > 0
                    ? qsTr("Press the new shortcut. Esc cancels.")
                    : qsTr("Select a shortcut to change it.")
            }

            ShadowButton {
                objectName: "restoreDefaultShortcuts"
                text: qsTr("Restore defaults")
                compact: true
                enabled: Boolean(pane.preferences) && pane.preferences.customized
                onClicked: {
                    pane.cancelCapture()
                    pane.feedback = pane.preferences.restoreDefaults()
                }
            }
        }

        Label {
            objectName: "settingsShortcutFeedback"
            Layout.fillWidth: true
            visible: pane.feedback.length > 0
            color: Theme.textPrimary
            renderType: Theme.controlTextRenderType
            wrapMode: Text.WordWrap
            text: pane.feedback
        }

        ListView {
            id: actionList
            objectName: "shortcutActionList"
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: pane.preferences ? pane.preferences.rows : []
            section.property: "section"
            ScrollBar.vertical: ScrollBar {}

            section.delegate: Item {
                id: heading
                required property string section
                width: ListView.view.width
                height: 30
                Label {
                    anchors.left: parent.left
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 5
                    text: heading.section
                    color: Theme.textMuted
                    renderType: Theme.controlTextRenderType
                    font.pixelSize: Theme.fontMeta
                    font.weight: Font.DemiBold
                }
            }

            delegate: RowLayout {
                id: row
                required property var modelData
                width: ListView.view.width - 12
                height: 37
                spacing: 12

                Label {
                    Layout.fillWidth: true
                    text: row.modelData.title
                    elide: Text.ElideRight
                    color: Theme.textPrimary
                    renderType: Theme.controlTextRenderType
                    font.pixelSize: Theme.fontBody
                }

                ShadowButton {
                    objectName: "shortcutBinding-" + row.modelData.id
                    Layout.minimumWidth: 106
                    text: pane.recordingAction === row.modelData.id
                        ? qsTr("Press keys…") : row.modelData.keys
                    compact: true
                    Accessible.name: qsTr("Change shortcut for %1").arg(row.modelData.title)
                    onClicked: pane.startCapture(row.modelData.id)
                }
            }

            footer: Label {
                width: ListView.view.width - 16
                topPadding: 12
                bottomPadding: 4
                color: Theme.textMuted
                renderType: Theme.controlTextRenderType
                font.pixelSize: Theme.fontMeta
                wrapMode: Text.WordWrap
                text: qsTr("Navigation keeps the arrow keys. In pairwise culling, ← and → choose a side and = ties. The brush uses [ and ] to change size.")
            }
        }
    }

    FocusScope {
        id: capture
        objectName: "shortcutKeyCapture"
        parent: pane
        visible: pane.recordingAction.length > 0
        Keys.onShortcutOverride: event => event.accepted = true
        Keys.onPressed: event => {
            event.accepted = true
            if (event.isAutoRepeat)
                return
            switch (event.key) {
            case Qt.Key_Escape:
                pane.cancelCapture()
                actionList.forceActiveFocus()
                return
            case Qt.Key_Shift:
            case Qt.Key_Control:
            case Qt.Key_Alt:
            case Qt.Key_AltGr:
            case Qt.Key_Meta:
                return
            }
            pane.feedback = pane.preferences.assign(pane.recordingAction, event.key, event.modifiers)
            if (pane.feedback.length === 0) {
                pane.recordingAction = ""
                actionList.forceActiveFocus()
            }
        }
    }
}
