pragma ComponentBehavior: Bound
pragma Translator: "Main"

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Window

ShadowTitleBar {
    id: titleBar

    required property var editor
    required property var exportController
    required property var settingsDialog
    required property var personalProfile
    required property var personalProfileDialog
    required property int workspaceIndex
    required property int reviewWorkspaceIndex
    required property int precisionWorkspaceIndex
    required property int mapWorkspaceIndex
    required property int peopleWorkspaceIndex
    required property string descriptiveTitle
    property string storageProfileLabel: ""
    required property bool canOpenSelectedPhoto
    required property bool historyOpen
    property bool conversationAvailable: false
    property bool conversationOpen: false

    signal reviewRequested()
    signal precisionRequested()
    signal mapRequested()
    signal peopleRequested()
    signal historyRequested()
    signal exportActivityRequested()
    signal manageLibrariesRequested()
    signal conversationRequested()

    Accessible.name: descriptiveTitle

    Item {
        anchors.fill: parent
        Row {
            id: branding
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            spacing: 10
            // Windows keeps the descriptive native caption for the taskbar,
            // accessibility, and system window UI. Drawing the decorative
            // brand in the same expanded title-bar area overlaps that caption.
            visible: Qt.platform.os !== "windows"

            Label {
                text: "SHADOW"
                color: Theme.textPrimary
                font.pixelSize: Theme.fontSubheading
                font.weight: Font.DemiBold
                font.letterSpacing: 2.5
            }

            ShadowButton {
                id: libraryButton
                objectName: "storageProfileLabel"
                anchors.verticalCenter: parent.verticalCenter
                variant: ShadowButton.Ghost
                compact: true
                minimumButtonWidth: 0
                leftPadding: 6
                rightPadding: 6
                text: titleBar.storageProfileLabel
                visible: text.length > 0
                width: Math.min(180, implicitWidth)
                contentItem: Label {
                    text: libraryButton.text
                    textFormat: Text.PlainText
                    color: libraryButton.hovered ? Theme.textPrimary : Theme.textMuted
                    font.pixelSize: Theme.fontCaption
                    elide: Text.ElideRight
                    verticalAlignment: Text.AlignVCenter
                }
                toolTipText: qsTr("Manage Libraries")
                onClicked: titleBar.manageLibrariesRequested()
            }

            Rectangle {
                width: 1
                height: 18
                anchors.verticalCenter: parent.verticalCenter
                color: Theme.border
            }
        }

        Item {
            id: navigationArea
            anchors.left: branding.right
            anchors.right: windowActions.left
            anchors.leftMargin: 14
            anchors.rightMargin: 14
            height: parent.height

            Row {
                anchors.verticalCenter: parent.verticalCenter
                // Keep workspace targets in the same place when editor-only
                // status and undo actions appear on the right.
                x: Math.max(0, Math.min(parent.width - width,
                    (titleBar.width - width) / 2 - titleBar.leftPadding - navigationArea.x))
                height: titleBar.availableHeight
                spacing: 12

                ShadowTabButton {
                    height: parent.height
                    active: titleBar.workspaceIndex
                        === titleBar.reviewWorkspaceIndex
                    iconSource: "qrc:/icons/review-grid.svg"
                    iconSize: 18
                    showLabelWithIcon: false
                    minimumTabWidth: 46
                    underlineInset: 22
                    underlineBottomMargin: -titleBar.bottomPadding
                    text: qsTr("REVIEW")
                    toolTipText: text
                    onClicked: titleBar.reviewRequested()
                }

                ShadowTabButton {
                    height: parent.height
                    active: titleBar.workspaceIndex
                        === titleBar.precisionWorkspaceIndex
                    iconSource: "qrc:/icons/edit.svg"
                    iconSize: 18
                    showLabelWithIcon: false
                    minimumTabWidth: 46
                    underlineInset: 22
                    underlineBottomMargin: -titleBar.bottomPadding
                    text: qsTr("PRECISION")
                    toolTipText: text
                    enabled: titleBar.editor.active || titleBar.editor.busy
                        || titleBar.canOpenSelectedPhoto
                    onClicked: titleBar.precisionRequested()
                }

                ShadowTabButton {
                    height: parent.height
                    active: titleBar.workspaceIndex
                        === titleBar.mapWorkspaceIndex
                    iconSource: "qrc:/icons/map.svg"
                    iconSize: 18
                    showLabelWithIcon: false
                    minimumTabWidth: 46
                    underlineInset: 22
                    underlineBottomMargin: -titleBar.bottomPadding
                    text: qsTr("MAP")
                    toolTipText: text
                    onClicked: titleBar.mapRequested()
                }

                ShadowTabButton {
                    height: parent.height
                    active: titleBar.workspaceIndex
                        === titleBar.peopleWorkspaceIndex
                    iconSource: "qrc:/icons/people.svg"
                    iconSize: 18
                    showLabelWithIcon: false
                    minimumTabWidth: 46
                    underlineInset: 22
                    underlineBottomMargin: -titleBar.bottomPadding
                    text: qsTr("PEOPLE")
                    toolTipText: text
                    onClicked: titleBar.peopleRequested()
                }
            }
        }

        Row {
            id: windowActions
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8

            Item {
                id: saveStatus
                visible: titleBar.workspaceIndex
                    === titleBar.precisionWorkspaceIndex
                    && titleBar.editor.active
                anchors.verticalCenter: parent.verticalCenter
                implicitWidth: saveStatusContent.implicitWidth + 12
                implicitHeight: 30
                readonly property string statusText: !titleBar.editor.dirty ? qsTr("SAVED")
                    : titleBar.editor.autosaveFailed ? qsTr("SAVE FAILED")
                    : titleBar.editor.autosavePending ? qsTr("SAVING") : qsTr("DRAFT")
                Accessible.name: statusText

                Row {
                    id: saveStatusContent
                    anchors.centerIn: parent
                    spacing: 6

                    Rectangle {
                        width: 7
                        height: 7
                        anchors.verticalCenter: parent.verticalCenter
                        radius: width / 2
                        color: !titleBar.editor.dirty ? Theme.savedText
                            : titleBar.editor.autosaveFailed
                                ? Theme.errorText : Theme.warningText
                    }

                    Label {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: titleBar.editor.dirty
                        text: saveStatus.statusText
                        color: !titleBar.editor.dirty ? Theme.savedText
                            : titleBar.editor.autosaveFailed
                                ? Theme.errorText : Theme.warningText
                        font.pixelSize: Theme.fontCaption
                        font.weight: Font.DemiBold
                        font.letterSpacing: 0.65
                    }
                }

                MouseArea {
                    id: saveStatusHover
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.NoButton
                }
                ToolTip.visible: saveStatusHover.containsMouse
                ToolTip.text: statusText
                ToolTip.delay: 450
            }

            Row {
                visible: titleBar.workspaceIndex
                    === titleBar.precisionWorkspaceIndex
                anchors.verticalCenter: parent.verticalCenter
                spacing: 8

                ShadowIconButton {
                    source: "qrc:/icons/undo.svg"
                    toolTipText: qsTr("Undo")
                    accessibleName: toolTipText
                    enabled: titleBar.editor.active && titleBar.editor.canUndo
                        && !titleBar.editor.stateBusy
                    onClicked: titleBar.editor.undo()
                }

                ShadowIconButton {
                    source: "qrc:/icons/redo.svg"
                    toolTipText: qsTr("Redo")
                    accessibleName: toolTipText
                    enabled: titleBar.editor.active && titleBar.editor.canRedo
                        && !titleBar.editor.stateBusy
                    onClicked: titleBar.editor.redo()
                }
            }

            ExportActivityButton {
                anchors.verticalCenter: parent.verticalCenter
                exportController: titleBar.exportController
                onClicked: titleBar.exportActivityRequested()
            }

            ShadowIconButton {
                objectName: "codexPhotoSidebarButton"
                anchors.verticalCenter: parent.verticalCenter
                source: "qrc:/icons/ai-conversation.svg"
                toolTipText: qsTr("AI conversation")
                visible: titleBar.conversationAvailable
                selected: titleBar.conversationOpen
                Accessible.checkable: true
                Accessible.checked: titleBar.conversationOpen
                onClicked: titleBar.conversationRequested()
            }

            ShadowIconButton {
                id: historyButton
                anchors.verticalCenter: parent.verticalCenter
                source: "qrc:/icons/history.svg"
                text: qsTr("History")
                toolTipText: text
                accessibleName: text
                selected: titleBar.historyOpen
                onClicked: titleBar.historyRequested()
            }

            ShadowIconButton {
                visible: titleBar.workspaceIndex
                    === titleBar.precisionWorkspaceIndex
                anchors.verticalCenter: parent.verticalCenter
                source: "qrc:/icons/back-to-library.svg"
                text: qsTr("Return to Review")
                toolTipText: text
                accessibleName: text
                onClicked: titleBar.reviewRequested()
            }

            ShadowIconButton {
                id: settingsButton
                objectName: "settingsButton"
                anchors.verticalCenter: parent.verticalCenter
                buttonSize: 28
                source: "qrc:/icons/settings.svg"
                text: qsTr("Settings")
                toolTipText: text
                accessibleName: text
                onClicked: titleBar.settingsDialog.present("general")
            }

            ShadowAvatarButton {
                objectName: "personalProfileButton"
                anchors.verticalCenter: parent.verticalCenter
                profile: titleBar.personalProfile
                onClicked: titleBar.personalProfileDialog.present()
            }
        }
    }
}
