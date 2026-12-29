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
    bottomDividerVisible: false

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
                anchors.verticalCenter: parent.verticalCenter
                text: "Shadow"
                color: Theme.textPrimary
                renderType: Theme.controlTextRenderType
                font.pixelSize: Theme.fontTitle
                font.weight: Font.DemiBold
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
                    renderType: Theme.controlTextRenderType
                    font.pixelSize: Theme.fontSection
                    elide: Text.ElideRight
                    verticalAlignment: Text.AlignVCenter
                }
                toolTipText: qsTr("Manage Libraries")
                onClicked: titleBar.manageLibrariesRequested()
            }
        }

        Item {
            id: navigationArea
            anchors.left: branding.right
            anchors.right: windowActions.left
            anchors.leftMargin: 14
            anchors.rightMargin: 14
            height: parent.height

            Rectangle {
                id: workspaceSelector
                readonly property bool showLabels: navigationArea.width >= 370
                readonly property int tabMinimum: showLabels ? 72 : 40
                anchors.verticalCenter: parent.verticalCenter
                // Keep workspace targets in the same place when editor-only
                // status and undo actions appear on the right.
                x: Math.max(0, Math.min(parent.width - width,
                    (titleBar.width - width) / 2 - titleBar.leftPadding - navigationArea.x))
                width: workspaceTabs.implicitWidth + 6
                height: Theme.compactControlHeight + 6
                radius: Theme.controlRadius + 1
                color: Theme.tabTrack
                border.color: Theme.tabTrackBorder

                Row {
                    id: workspaceTabs
                    anchors.centerIn: parent
                    height: Theme.compactControlHeight
                    spacing: 2

                    ShadowTabButton {
                        objectName: "reviewWorkspaceTab"
                        height: parent.height
                        active: titleBar.workspaceIndex === titleBar.reviewWorkspaceIndex
                        filled: true
                        compact: true
                        iconSource: "qrc:/icons/review-grid.svg"
                        showLabelWithIcon: workspaceSelector.showLabels
                        minimumTabWidth: workspaceSelector.tabMinimum
                        text: qsTr("Review")
                        toolTipText: text
                        onClicked: titleBar.reviewRequested()
                    }

                    ShadowTabButton {
                        objectName: "precisionWorkspaceTab"
                        height: parent.height
                        active: titleBar.workspaceIndex === titleBar.precisionWorkspaceIndex
                        filled: true
                        compact: true
                        iconSource: "qrc:/icons/edit.svg"
                        showLabelWithIcon: workspaceSelector.showLabels
                        minimumTabWidth: workspaceSelector.tabMinimum
                        text: qsTr("Precision")
                        toolTipText: text
                        enabled: titleBar.editor.active || titleBar.editor.busy
                            || titleBar.canOpenSelectedPhoto
                        onClicked: titleBar.precisionRequested()
                    }

                    ShadowTabButton {
                        height: parent.height
                        active: titleBar.workspaceIndex === titleBar.mapWorkspaceIndex
                        filled: true
                        compact: true
                        iconSource: "qrc:/icons/map.svg"
                        showLabelWithIcon: workspaceSelector.showLabels
                        minimumTabWidth: workspaceSelector.tabMinimum
                        text: qsTr("Map")
                        toolTipText: text
                        onClicked: titleBar.mapRequested()
                    }

                    ShadowTabButton {
                        height: parent.height
                        active: titleBar.workspaceIndex === titleBar.peopleWorkspaceIndex
                        filled: true
                        compact: true
                        iconSource: "qrc:/icons/people.svg"
                        showLabelWithIcon: workspaceSelector.showLabels
                        minimumTabWidth: workspaceSelector.tabMinimum
                        text: qsTr("People")
                        toolTipText: text
                        onClicked: titleBar.peopleRequested()
                    }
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
                        font.pixelSize: Theme.fontMeta
                        font.weight: Font.DemiBold
                        renderType: Theme.controlTextRenderType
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
