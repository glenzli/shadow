pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Dialogs
import QtQuick.Layouts

ShadowDialog {
    id: dialog
    objectName: "referenceLookDialog"
    required property var controller
    property bool saving: false
    property bool savingSelected: false
    property string removeId: ""
    title: qsTr("Reference look")
    width: Math.min(780, Math.max(0, parent.width - 40))
    height: Math.min(620, Math.max(0, parent.height - 40))
    x: Math.round((parent.width - width) / 2)
    y: Math.round((parent.height - height) / 2)
    bottomPadding: 20
    closePolicy: Popup.CloseOnEscape

    onOpened: {
        styles.currentIndex = -1
        saving = false
    }
    onClosed: {
        if (controller)
            controller.close()
    }

    Connections {
        target: dialog.controller
        function onChanged() {
            if (dialog.visible && !dialog.controller.active)
                dialog.close()
        }
    }

    FileDialog {
        id: referenceFile
        objectName: "referenceLookFileDialog"
        title: qsTr("Choose a reference photo")
        fileMode: FileDialog.OpenFile
        nameFilters: [
            qsTr("Reference photos (*.jpg *.jpeg *.png *.tif *.tiff *.webp)"),
            qsTr("All files (*)")
        ]
        onAccepted: dialog.controller.useReference(selectedFile)
    }

    ShadowDialog {
        id: removeStyle
        objectName: "removeReferenceStyleDialog"
        title: qsTr("Remove this saved style?")
        x: Math.round((parent.width - width) / 2)
        y: Math.round((parent.height - height) / 2)
        standardButtons: Dialog.Ok | Dialog.Cancel
        onAccepted: dialog.controller.removeStyle(dialog.removeId)
    }

    contentItem: ColumnLayout {
        spacing: 12

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            ShadowButton {
                objectName: "chooseReferenceLookPhoto"
                text: qsTr("Choose reference…")
                variant: ShadowButton.Secondary
                onClicked: referenceFile.open()
            }
            ShadowComboBox {
                id: styles
                objectName: "referenceLookStyles"
                Layout.fillWidth: true
                textRole: "name"
                valueRole: "id"
                currentIndex: -1
                model: dialog.controller ? dialog.controller.styles : []
                displayText: currentIndex < 0 ? qsTr("Choose a style") : currentText
                Accessible.name: qsTr("Style library")
                onActivated: dialog.controller.selectStyle(String(currentValue))
            }
            ShadowIconButton {
                objectName: "removeReferenceLookStyle"
                source: "qrc:/icons/trash.svg"
                text: qsTr("Remove saved style…")
                toolTipText: text
                enabled: styles.currentIndex >= 0 && !!styles.model[styles.currentIndex]?.custom
                onClicked: {
                    dialog.removeId = String(styles.currentValue)
                    removeStyle.open()
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumHeight: 90
            color: Theme.photoCanvas
            radius: Theme.controlRadius
            clip: true

            Image {
                id: preview
                objectName: "referenceLookPreview"
                anchors.fill: parent
                anchors.margins: 6
                asynchronous: true
                cache: false
                retainWhileLoading: true
                fillMode: Image.PreserveAspectFit
                source: !dialog.controller ? "" : compare.down
                    ? dialog.controller.originalSource
                    : (dialog.controller.previewSource || dialog.controller.originalSource)
            }
            Label {
                anchors.centerIn: parent
                visible: preview.source.toString().length === 0
                text: qsTr("Select a reference photo or a style to preview it here.")
                color: Theme.textSecondary
                wrapMode: Text.WordWrap
                width: Math.max(0, parent.width - 48)
                horizontalAlignment: Text.AlignHCenter
            }
            Rectangle {
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.margins: 10
                width: 110
                height: 86
                color: Theme.panelRaised
                radius: Theme.controlRadius
                visible: dialog.controller && dialog.controller.referenceSource.length > 0
                Image {
                    anchors.fill: parent
                    anchors.margins: 5
                    source: dialog.controller ? dialog.controller.referenceSource : ""
                    fillMode: Image.PreserveAspectFit
                    Accessible.name: qsTr("Reference photo")
                }
            }
            ShadowButton {
                id: compare
                objectName: "compareReferenceLook"
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                anchors.margins: 10
                compact: true
                text: qsTr("Hold to compare")
                visible: dialog.controller && dialog.controller.hasLook
                enabled: dialog.controller && dialog.controller.originalSource.length > 0
                    && dialog.controller.previewSource.length > 0
            }
            BusyIndicator {
                anchors.bottom: parent.bottom
                anchors.right: parent.right
                anchors.margins: 10
                width: 26
                height: 26
                running: dialog.controller && dialog.controller.busy
                visible: running
            }
        }

        ShadowSlider {
            objectName: "referenceLookStrength"
            Layout.fillWidth: true
            label: qsTr("Strength")
            from: 0
            to: 1
            neutralValue: 1
            stepSize: 0.01
            displayMultiplier: 100
            decimals: 0
            suffix: "%"
            value: dialog.controller ? dialog.controller.strength : 0
            enabled: dialog.controller && dialog.controller.hasLook
            onEdited: value => dialog.controller.strength = value
        }

        Label {
            Layout.fillWidth: true
            visible: text.length > 0
            text: dialog.controller ? dialog.controller.status || dialog.controller.libraryStatus : ""
            wrapMode: Text.WordWrap
            color: Theme.textSecondary
        }

        RowLayout {
            Layout.fillWidth: true
            visible: dialog.saving
            spacing: 8
            ShadowTextField {
                id: styleName
                objectName: "referenceLookStyleName"
                Layout.fillWidth: true
                placeholderText: qsTr("Style name")
                maximumLength: 80
                onAccepted: {
                    if (dialog.controller.saveStyle(text, dialog.savingSelected))
                        dialog.saving = false
                }
            }
            ShadowButton {
                objectName: "saveReferenceLookStyle"
                text: qsTr("Save style")
                variant: ShadowButton.Primary
                enabled: styleName.text.trim().length > 0
                onClicked: {
                    if (dialog.controller.saveStyle(styleName.text, dialog.savingSelected))
                        dialog.saving = false
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            ShadowButton {
                objectName: "nameReferenceLookStyle"
                text: qsTr("Save style…")
                variant: ShadowButton.Ghost
                visible: dialog.controller && dialog.controller.hasLook
                enabled: dialog.controller && dialog.controller.libraryAvailable
                    && dialog.controller.strength > 0
                onClicked: {
                    dialog.savingSelected = false
                    dialog.saving = true
                    styleName.text = ""
                    styleName.forceActiveFocus()
                }
            }
            ShadowButton {
                objectName: "saveSelectedGradeAsStyle"
                text: qsTr("Save selected color settings…")
                variant: ShadowButton.Ghost
                visible: dialog.controller && !dialog.controller.hasLook
                enabled: dialog.controller && dialog.controller.canSaveSelected
                    && dialog.controller.libraryAvailable
                onClicked: {
                    dialog.savingSelected = true
                    dialog.saving = true
                    styleName.text = ""
                    styleName.forceActiveFocus()
                }
            }
            Item { Layout.fillWidth: true }
            ShadowButton {
                objectName: "cancelReferenceLook"
                text: qsTr("Cancel")
                variant: ShadowButton.Secondary
                onClicked: dialog.close()
            }
            ShadowButton {
                objectName: "applyReferenceLook"
                text: qsTr("Apply as node")
                variant: ShadowButton.Primary
                enabled: dialog.controller && dialog.controller.canApply
                onClicked: dialog.controller.apply()
            }
        }
    }
}
