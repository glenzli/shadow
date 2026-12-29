pragma ComponentBehavior: Bound
pragma Translator: "PhotoConversation"

import QtQuick
import QtQuick.Controls
import QtQuick.Dialogs
import QtQuick.Layouts

Item {
    id: setup
    required property var assistant
    required property var targets
    required property bool hasAlbum
    signal accessGranted()

    function choosePhotoSet() {
        sources.open()
    }

    function requestAccess() {
        permitOrganization.checked = true
        permitGrade.checked = true
        consent.open()
    }

    FolderDialog {
        id: folderPicker
        title: qsTr("Choose an imported photo folder")
        onAccepted: sources.folder = selectedFolder
    }

    ShadowDialog {
        id: sources
        objectName: "codexPhotoSetDialog"
        property url folder: ""
        anchors.centerIn: parent
        width: Math.min(486, parent.width - 40)
        title: qsTr("Choose a photo set")
        onOpened: {
            folder = ""
            sourceKind.currentIndex = setup.targets.length > 0 ? 0 : setup.hasAlbum ? 3 : 1
            setName.clear()
            if (setName.visible)
                setName.forceActiveFocus()
            else
                sourceKind.forceActiveFocus()
        }

        contentItem: ColumnLayout {
            spacing: 10

            ShadowComboBox {
                id: sourceKind
                objectName: "codexPhotoSetSource"
                Accessible.name: qsTr("Photo set source")
                Layout.fillWidth: true
                textRole: "label"
                valueRole: "value"
                model: {
                    const entries = [
                        { label: qsTr("Selected photos (%1)").arg(setup.targets.length), value: 0 },
                        { label: qsTr("Current filtered library"), value: 1 },
                        { label: qsTr("Imported folder"), value: 2 }
                    ]
                    if (setup.hasAlbum)
                        entries.push({ label: qsTr("Current album"), value: 3 })
                    return entries
                }
            }

            ShadowTextField {
                id: setName
                objectName: "codexPhotoSetName"
                visible: sourceKind.currentValue !== 3
                Layout.fillWidth: true
                Accessible.name: placeholderText
                placeholderText: qsTr("Photo set name")
                maximumLength: 256
                onAccepted: {
                    if (createSet.enabled)
                        sources.accept()
                }
            }

            ShadowIconButton {
                source: "qrc:/icons/folder-open.svg"
                toolTipText: text
                variant: ShadowIconButton.Secondary
                visible: sourceKind.currentValue === 2
                text: qsTr("Choose folder…")
                onClicked: folderPicker.open()
            }

            Label {
                visible: sourceKind.currentValue === 2 && sources.folder.toString().length > 0
                text: sources.folder.toString()
                textFormat: Text.PlainText
                color: Theme.textSecondary
                wrapMode: Text.WrapAnywhere
                Layout.fillWidth: true
            }

            Label {
                text: sourceKind.currentValue === 3
                    ? qsTr("Use a snapshot of this album’s current local photos.")
                    : qsTr("Save a Library album with the photos available locally. Your originals stay in their folders.")
                color: Theme.textMuted
                wrapMode: Text.WordWrap
                Layout.fillWidth: true
            }
        }

        footer: DialogButtonBox {
            alignment: Qt.AlignRight
            spacing: 8
            leftPadding: sources.leftPadding
            rightPadding: sources.rightPadding
            topPadding: 0
            bottomPadding: Theme.panelPadding
            background: Item {}

            ShadowButton {
                variant: ShadowButton.Ghost
                text: qsTr("Cancel")
                DialogButtonBox.buttonRole: DialogButtonBox.RejectRole
            }

            ShadowButton {
                id: createSet
                objectName: "codexConfirmPhotoSet"
                variant: ShadowButton.Primary
                text: sourceKind.currentValue === 3 ? qsTr("Use album") : qsTr("Create photo set")
                enabled: sourceKind.currentValue === 3 || (setName.text.trim().length > 0
                    && (sourceKind.currentValue !== 0 || setup.targets.length > 0)
                    && (sourceKind.currentValue !== 2 || sources.folder.toString().length > 0))
                DialogButtonBox.buttonRole: DialogButtonBox.AcceptRole
            }
        }
        onAccepted: setup.assistant.prepareWorkset(sourceKind.currentValue, setName.text, setup.targets, sources.folder)
    }

    ShadowDialog {
        id: consent
        objectName: "codexPhotoConsent"
        anchors.centerIn: parent
        width: Math.min(486, parent.width - 40)
        title: qsTr("Authorize photo previews")

        contentItem: ColumnLayout {
            spacing: 9

            Label {
                text: qsTr("OpenAI can receive small previews from “%1” (%2 in scope). Originals, file paths, and location metadata stay in Shadow.")
                    .arg(setup.assistant.worksetName).arg(setup.assistant.photoCount)
                textFormat: Text.PlainText
                color: Theme.textSecondary
                wrapMode: Text.WordWrap
                Layout.fillWidth: true
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(112, setup.assistant.photoCount * 25 + 12)
                color: Theme.panelInset
                radius: Theme.controlRadius
                border.color: Theme.border

                ListView {
                    objectName: "codexConsentMembers"
                    anchors.fill: parent
                    anchors.margins: 6
                    model: setup.assistant.photoCount
                    clip: true
                    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
                    delegate: Label {
                        required property int index
                        width: ListView.view.width - 14
                        height: 25
                        leftPadding: 5
                        verticalAlignment: Text.AlignVCenter
                        text: setup.assistant.worksetTitle(index)
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        color: Theme.textMuted
                    }
                }
            }

            ShadowCheckBox { id: permitOrganization; text: qsTr("Allow flag, star, and album drafts") }
            ShadowCheckBox { id: permitGrade; text: qsTr("Allow draft adjustments") }

            Label {
                text: qsTr("Review drafts before saving. Access expires after 15 minutes or when you close the conversation.")
                color: Theme.textMuted
                wrapMode: Text.WordWrap
                Layout.fillWidth: true
            }
        }

        footer: DialogButtonBox {
            alignment: Qt.AlignRight
            spacing: 8
            leftPadding: consent.leftPadding
            rightPadding: consent.rightPadding
            topPadding: 0
            bottomPadding: Theme.panelPadding
            background: Item {}

            ShadowButton {
                variant: ShadowButton.Ghost
                text: qsTr("Cancel")
                DialogButtonBox.buttonRole: DialogButtonBox.RejectRole
            }

            ShadowButton {
                objectName: "codexPhotoConfirmConsent"
                variant: ShadowButton.Primary
                text: qsTr("Allow sharing")
                enabled: permitOrganization.checked || permitGrade.checked
                DialogButtonBox.buttonRole: DialogButtonBox.AcceptRole
            }
        }
        onAccepted: {
            setup.assistant.authorize(permitOrganization.checked, permitGrade.checked)
            if (setup.assistant.authorized)
                setup.accessGranted()
        }
    }
}
