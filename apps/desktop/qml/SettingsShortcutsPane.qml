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
    property Item captureReturnTarget: null

    readonly property var displayRows: {
        const rows = []
        if (!visible || !preferences)
            return rows
        let section = ""
        let ratings = null
        for (const binding of preferences.rows) {
            if (binding.section !== section) {
                section = binding.section
                ratings = null
                rows.push({ kind: "heading", title: section })
            }
            if (binding.id.startsWith("rating")) {
                if (!ratings) {
                    ratings = []
                    rows.push({ kind: "ratings", bindings: ratings })
                }
                ratings.push(binding)
            } else {
                rows.push({ kind: "shortcut", binding: binding })
            }
        }
        return rows
    }

    function cancelCapture() {
        recordingAction = ""
        feedback = ""
        captureReturnTarget = null
    }

    function startCapture(action, keycap) {
        recordingAction = action
        feedback = ""
        captureReturnTarget = keycap
        capture.forceActiveFocus(Qt.OtherFocusReason)
    }

    function finishCapture() {
        const keycap = captureReturnTarget
        cancelCapture()
        if (keycap && keycap.visible)
            keycap.forceActiveFocus(Qt.TabFocusReason)
        else
            actionList.forceActiveFocus(Qt.TabFocusReason)
    }

    onVisibleChanged: if (!visible) cancelCapture()

    component Keycap: ShadowButton {
        id: keycap
        required property var binding
        required property bool recording
        required property bool invalid

        objectName: "shortcutBinding-" + binding.id
        text: binding.keys
        accessibleName: qsTr("Change shortcut for %1").arg(binding.title) + " · " + text
        compact: true
        implicitHeight: Theme.compactControlHeight - 4
        minimumButtonWidth: Theme.compactControlHeight
        leftPadding: 8
        rightPadding: 8
        surfaceColor: Theme.controlQuiet
        outlineColor: Theme.effectiveDark ? Theme.borderStrong : Theme.border
        hoverSurfaceColor: Theme.controlQuietPressed
        selected: recording
        selectedSurfaceColor: invalid ? Theme.dangerSurface : Theme.warningSurface
        selectedOutlineColor: invalid ? Theme.dangerBorder : Theme.warningBorder
        selectedForegroundColor: Theme.textPrimary
    }

    component CaptureHint: Label {
        objectName: "settingsShortcutFeedback"
        Layout.fillWidth: true
        Layout.leftMargin: 8
        Layout.rightMargin: 8
        required property string feedback
        text: feedback || qsTr("Press the new shortcut. Esc cancels.")
        color: feedback.length > 0 ? Theme.dangerText : Theme.textSecondary
        renderType: Theme.controlTextRenderType
        font.pixelSize: Theme.fontMeta
        wrapMode: Text.WordWrap
    }

    component SectionHeading: RowLayout {
        Layout.fillWidth: true
        spacing: 10

        property alias title: sectionTitle.text

        Label {
            id: sectionTitle
            Layout.leftMargin: 8
            color: Theme.textMuted
            renderType: Theme.controlTextRenderType
            font.pixelSize: Theme.fontSection
            font.weight: Font.DemiBold
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: Theme.border
        }
    }

    ColumnLayout {
        width: Math.min(pane.width, 620)
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        spacing: 12

        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: 8
            spacing: 16

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                Label {
                    Layout.fillWidth: true
                    text: qsTr("Keyboard shortcuts")
                    color: Theme.textPrimary
                    renderType: Theme.controlTextRenderType
                    font.pixelSize: Theme.fontTitle
                    font.weight: Font.DemiBold
                    wrapMode: Text.WordWrap
                }

                Label {
                    Layout.fillWidth: true
                    text: qsTr("Select a shortcut to change it.")
                    color: Theme.textMuted
                    renderType: Theme.controlTextRenderType
                    font.pixelSize: Theme.fontMeta
                    wrapMode: Text.WordWrap
                }
            }

            ShadowButton {
                objectName: "restoreDefaultShortcuts"
                text: qsTr("Restore defaults")
                compact: true
                variant: ShadowButton.Ghost
                enabled: Boolean(pane.preferences) && pane.preferences.customized
                onClicked: {
                    pane.cancelCapture()
                    pane.feedback = pane.preferences.restoreDefaults()
                }
            }
        }

        CaptureHint {
            visible: !pane.recordingAction && pane.feedback.length > 0
            feedback: pane.feedback
        }

        ScrollView {
            id: actionList
            objectName: "shortcutActionList"
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            contentWidth: availableWidth
            ScrollBar.horizontal.policy: ScrollBar.AlwaysOff

            ColumnLayout {
                width: actionList.availableWidth
                spacing: 2

                Repeater {
                    model: pane.displayRows

                    Loader {
                        id: entry
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.preferredHeight: item ? item.implicitHeight : 0
                        sourceComponent: {
                            switch (modelData.kind) {
                            case "heading": return heading
                            case "ratings": return ratings
                            default: return shortcut
                            }
                        }

                        Component {
                            id: heading

                            SectionHeading {
                                title: entry.modelData.title
                                implicitHeight: 20
                            }
                        }

                        Component {
                            id: shortcut

                            ColumnLayout {
                                id: action
                                readonly property var binding: entry.modelData.binding
                                spacing: 4

                                Rectangle {
                                    Layout.fillWidth: true
                                    implicitHeight: Math.max(30, actionContents.implicitHeight + 4)
                                    radius: Theme.compactControlRadius
                                    color: actionHover.hovered ? Theme.buttonGhostHover : Theme.transparent

                                    HoverHandler { id: actionHover }

                                    RowLayout {
                                        id: actionContents
                                        anchors.fill: parent
                                        anchors.leftMargin: 8
                                        anchors.rightMargin: 8
                                        spacing: 10

                                        Label {
                                            Layout.fillWidth: true
                                            text: action.binding.title
                                            color: Theme.textPrimary
                                            renderType: Theme.controlTextRenderType
                                            font.pixelSize: Theme.fontBody
                                            wrapMode: Text.WordWrap
                                        }

                                        Keycap {
                                            id: actionKeycap
                                            binding: action.binding
                                            recording: pane.recordingAction === binding.id
                                            invalid: pane.feedback.length > 0
                                            onClicked: pane.startCapture(binding.id, actionKeycap)
                                        }
                                    }
                                }

                                CaptureHint {
                                    visible: pane.recordingAction === action.binding.id
                                    feedback: pane.feedback
                                }
                            }
                        }

                        Component {
                            id: ratings

                            ColumnLayout {
                                objectName: "settingsRatingShortcuts"
                                spacing: 5

                                RowLayout {
                                    Layout.fillWidth: true
                                    Layout.leftMargin: 8
                                    Layout.rightMargin: 8
                                    Layout.topMargin: 4
                                    Layout.bottomMargin: 4
                                    spacing: 12

                                    Label {
                                        Layout.alignment: Qt.AlignTop
                                        Layout.topMargin: 5
                                        text: qsTr("Ratings")
                                        color: Theme.textPrimary
                                        renderType: Theme.controlTextRenderType
                                        font.pixelSize: Theme.fontBody
                                    }

                                    Flow {
                                        Layout.fillWidth: true
                                        spacing: 6

                                        Repeater {
                                            model: entry.modelData.bindings

                                            Column {
                                                id: rating
                                                required property int index
                                                required property var modelData
                                                spacing: 2

                                                Keycap {
                                                    id: ratingKeycap
                                                    anchors.horizontalCenter: parent.horizontalCenter
                                                    binding: rating.modelData
                                                    recording: pane.recordingAction === binding.id
                                                    invalid: pane.feedback.length > 0
                                                    onClicked: pane.startCapture(binding.id, ratingKeycap)
                                                }

                                                Label {
                                                    anchors.horizontalCenter: parent.horizontalCenter
                                                    text: rating.index === 0 ? qsTr("Clear") : rating.index + " ★"
                                                    color: Theme.textMuted
                                                    renderType: Theme.controlTextRenderType
                                                    font.pixelSize: Theme.fontMeta
                                                }
                                            }
                                        }
                                    }
                                }

                                CaptureHint {
                                    visible: pane.recordingAction.startsWith("rating")
                                    feedback: pane.feedback
                                }
                            }
                        }
                    }
                }

                SectionHeading {
                    Layout.topMargin: 8
                    title: qsTr("Fixed shortcuts")
                }

                Label {
                    Layout.fillWidth: true
                    Layout.leftMargin: 8
                    Layout.rightMargin: 8
                    Layout.bottomMargin: 5
                    color: Theme.textMuted
                    renderType: Theme.controlTextRenderType
                    font.pixelSize: Theme.fontMeta
                    wrapMode: Text.WordWrap
                    text: qsTr("Navigation keeps the arrow keys. In pairwise culling, ← and → choose a side and = ties. The brush uses [ and ] to change size.")
                }
            }
        }
    }

    FocusScope {
        id: capture
        objectName: "shortcutKeyCapture"
        parent: pane
        visible: pane.recordingAction.length > 0
        onActiveFocusChanged: if (!activeFocus && visible) pane.cancelCapture()
        Keys.onShortcutOverride: event => event.accepted = true
        Keys.onPressed: event => {
            event.accepted = true
            if (event.isAutoRepeat)
                return
            switch (event.key) {
            case Qt.Key_Escape:
                pane.finishCapture()
                return
            case Qt.Key_Shift:
            case Qt.Key_Control:
            case Qt.Key_Alt:
            case Qt.Key_AltGr:
            case Qt.Key_Meta:
                return
            }
            pane.feedback = pane.preferences.assign(pane.recordingAction, event.key, event.modifiers)
            if (pane.feedback.length === 0)
                pane.finishCapture()
        }
    }
}
