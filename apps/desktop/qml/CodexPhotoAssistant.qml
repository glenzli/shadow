pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Dialogs
import QtQuick.Layouts

Rectangle {
    id: panel
    objectName: "codexPhotoSidebar"
    required property var assistant
    required property var targets
    required property bool hasAlbum
    property string lastMessage: ""
    property var history: []
    signal closeRequested()
    color: Theme.panel
    border.color: Theme.border

    function send() {
        const text = composer.text.trim()
        if (!assistant.authorized || assistant.busy || assistant.applying
                || text.length === 0 || text.length > 8000)
            return
        if (lastMessage.length > 0)
            history = history.slice(-11).concat([{prompt: lastMessage, reply: assistant.reply}])
        lastMessage = text
        assistant.ask(text)
        composer.clear()
        Qt.callLater(scrollToEnd)
    }

    function scrollToEnd() {
        const view = scroll.contentItem
        view.contentY = Math.max(0, view.contentHeight - view.height)
    }

    function flagLabel(flag) {
        if (flag === "picked")
            return qsTr("Picked")
        if (flag === "rejected")
            return qsTr("Rejected")
        return qsTr("Unflagged")
    }

    Connections {
        target: panel.assistant
        function onChanged() {
            if (!panel.assistant.authorized && panel.lastMessage.length > 0) {
                panel.history = []
                panel.lastMessage = ""
                composer.clear()
                reviewBatch.close()
            }
        }
        function onReplyChanged() {
            const view = scroll.contentItem
            if (view.contentY + view.height + 96 > view.contentHeight)
                Qt.callLater(panel.scrollToEnd)
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 14
        spacing: 8

        RowLayout {
            Layout.fillWidth: true
            Label {
                text: qsTr("Codex")
                font.pixelSize: Theme.fontSubheading
                font.weight: Font.DemiBold
                color: Theme.textPrimary
                Layout.fillWidth: true
            }
            Button {
                text: qsTr("Close")
                onClicked: panel.closeRequested()
            }
        }

        Label {
            visible: panel.assistant.photoCount > 0
            objectName: "codexPhotoScope"
            text: panel.assistant.photoCount === 1
                ? qsTr("%1 · 1 photo").arg(panel.assistant.worksetName)
                : qsTr("%1 · %2 photos").arg(panel.assistant.worksetName).arg(panel.assistant.photoCount)
            textFormat: Text.PlainText
            font.weight: Font.DemiBold
            color: Theme.textPrimary
            wrapMode: Text.Wrap
            Layout.fillWidth: true
        }
        Label {
            visible: panel.assistant.unavailableCount > 0 && !panel.assistant.authorized
            text: qsTr("%1 photos without local originals were skipped.").arg(panel.assistant.unavailableCount)
            color: Theme.textMuted
            wrapMode: Text.Wrap
            Layout.fillWidth: true
        }
        RowLayout {
            Layout.fillWidth: true
            visible: !panel.assistant.authorized
            Button {
                objectName: "codexBuildPhotoSet"
                text: panel.assistant.photoCount > 0 ? qsTr("Change photo set…") : qsTr("Prepare photo set…")
                enabled: !panel.assistant.preparing && !panel.assistant.applying
                onClicked: sources.open()
            }
            Button {
                objectName: "codexAuthorizePhotos"
                visible: panel.assistant.photoCount > 0
                enabled: !panel.assistant.preparing && !panel.assistant.applying
                text: qsTr("Authorize…")
                onClicked: {
                    permitOrganization.checked = true
                    permitGrade.checked = true
                    consent.open()
                }
            }
        }
        RowLayout {
            Layout.fillWidth: true
            visible: panel.assistant.authorized
            Label {
                text: qsTr("Shared previews: %1 / %2").arg(panel.assistant.sharedPhotoCount)
                    .arg(panel.assistant.photoCount)
                color: Theme.textMuted
                wrapMode: Text.Wrap
                Layout.fillWidth: true
            }
            Button {
                objectName: "codexRevokePhotos"
                text: qsTr("Withdraw access")
                onClicked: panel.assistant.revoke()
            }
        }
        Label {
            visible: panel.assistant.modelName.length > 0
            text: panel.assistant.modelName
            textFormat: Text.PlainText
            color: Theme.textMuted
            Layout.fillWidth: true
        }
        Label {
            visible: panel.assistant.deniedRequests > 0
            objectName: "codexDeniedRequests"
            text: qsTr("Requests outside authorization denied: %1").arg(panel.assistant.deniedRequests)
            color: Theme.warningText
            wrapMode: Text.Wrap
            Layout.fillWidth: true
        }
        Label {
            objectName: "codexPhotoStatus"
            text: panel.assistant.status.length > 0 ? panel.assistant.status
                : qsTr("Start with a selection, a filter, or an imported folder.")
            textFormat: Text.PlainText
            color: Theme.textMuted
            wrapMode: Text.Wrap
            Layout.fillWidth: true
        }

        ScrollView {
            id: scroll
            Layout.fillHeight: true
            Layout.fillWidth: true
            contentWidth: availableWidth
            clip: true

            Column {
                width: scroll.availableWidth
                spacing: 10
                Repeater {
                    model: panel.history
                    delegate: Column {
                        id: turn
                        required property var modelData
                        width: parent.width
                        spacing: 8
                        Label {
                            width: parent.width
                            text: turn.modelData.prompt
                            textFormat: Text.PlainText
                            wrapMode: Text.Wrap
                            font.weight: Font.DemiBold
                            color: Theme.textPrimary
                        }
                        Label {
                            width: parent.width
                            text: turn.modelData.reply
                            textFormat: Text.PlainText
                            wrapMode: Text.Wrap
                            color: Theme.textPrimary
                        }
                    }
                }
                Label {
                    visible: text.length > 0
                    width: parent.width
                    text: panel.lastMessage
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    font.weight: Font.DemiBold
                    color: Theme.textPrimary
                }
                Label {
                    objectName: "codexPhotoReply"
                    visible: text.length > 0
                    width: parent.width
                    text: panel.assistant.reply
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    color: Theme.textPrimary
                }

                Repeater {
                    model: panel.assistant.grades
                    delegate: Frame {
                        id: draft
                        required property var modelData
                        width: parent.width
                        contentItem: ColumnLayout {
                            Label {
                                text: qsTr("%1 · %2").arg(draft.modelData.key).arg(draft.modelData.title)
                                textFormat: Text.PlainText
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                            RowLayout {
                                Layout.fillWidth: true
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    Label { text: qsTr("Current") }
                                    Image {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 100
                                        source: draft.modelData.before
                                        fillMode: Image.PreserveAspectFit
                                        cache: false
                                    }
                                }
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    Label { text: qsTr("Draft") }
                                    Image {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 100
                                        source: draft.modelData.after
                                        fillMode: Image.PreserveAspectFit
                                        cache: false
                                    }
                                }
                            }
                            Label {
                                visible: text.length > 0
                                text: draft.modelData.reason
                                textFormat: Text.PlainText
                                wrapMode: Text.Wrap
                                Layout.fillWidth: true
                            }
                            Button {
                                objectName: "codexApplyGrade"
                                enabled: panel.assistant.authorized && !panel.assistant.busy
                                    && !panel.assistant.applying
                                text: qsTr("Apply grade")
                                onClicked: panel.assistant.acceptGrade(draft.modelData.key)
                            }
                        }
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            visible: panel.assistant.markCount > 0 || panel.assistant.albumCount > 0
            Label {
                Layout.fillWidth: true
                text: qsTr("Marks: %1 · Album: %2").arg(panel.assistant.markCount).arg(panel.assistant.albumCount)
                wrapMode: Text.Wrap
            }
            Button {
                objectName: "codexReviewBatch"
                text: qsTr("Review batch…")
                enabled: !panel.assistant.busy && !panel.assistant.applying
                onClicked: {
                    reviewBatch.photos = panel.assistant.organizationRows()
                    reviewBatch.open()
                }
            }
        }

        ScrollView {
            Layout.fillWidth: true
            Layout.preferredHeight: 74
            visible: panel.assistant.authorized
            TextArea {
                id: composer
                objectName: "codexPhotoPrompt"
                placeholderText: qsTr("Ask Codex to sort, mark, or try a grade…")
                wrapMode: TextEdit.Wrap
                Keys.onReturnPressed: event => {
                    if (!(event.modifiers & Qt.ShiftModifier)) {
                        panel.send()
                        event.accepted = true
                    }
                }
            }
        }
        Button {
            objectName: "codexPhotoSend"
            Layout.alignment: Qt.AlignRight
            text: qsTr("Send to Codex")
            visible: panel.assistant.authorized
            enabled: !panel.assistant.busy && !panel.assistant.applying
                && composer.text.trim().length > 0 && composer.text.length <= 8000
            onClicked: panel.send()
        }
    }

    FolderDialog {
        id: folderPicker
        title: qsTr("Choose an imported photo folder")
        onAccepted: sources.folder = selectedFolder
    }

    Dialog {
        id: sources
        objectName: "codexPhotoSetDialog"
        property url folder: ""
        parent: Overlay.overlay
        anchors.centerIn: parent
        width: Math.min(480, parent.width - 40)
        modal: true
        title: qsTr("Prepare a virtual photo set")
        onOpened: {
            sourceKind.currentIndex = panel.targets.length > 0 ? 0 : 1
            setName.clear()
        }

        contentItem: ColumnLayout {
            ComboBox {
                id: sourceKind
                objectName: "codexPhotoSetSource"
                Layout.fillWidth: true
                textRole: "label"
                valueRole: "value"
                model: {
                    const entries = [
                        { label: qsTr("Selected photos (%1)").arg(panel.targets.length), value: 0 },
                        { label: qsTr("Current filtered library"), value: 1 },
                        { label: qsTr("Imported folder"), value: 2 }
                    ]
                    if (panel.hasAlbum)
                        entries.push({ label: qsTr("Current album"), value: 3 })
                    return entries
                }
            }
            TextField {
                id: setName
                objectName: "codexPhotoSetName"
                visible: sourceKind.currentValue !== 3
                Layout.fillWidth: true
                placeholderText: qsTr("Photo set name")
                maximumLength: 256
            }
            Button {
                visible: sourceKind.currentValue === 2
                text: qsTr("Choose folder…")
                onClicked: folderPicker.open()
            }
            Label {
                visible: sourceKind.currentValue === 2 && sources.folder.toString().length > 0
                text: sources.folder.toString()
                textFormat: Text.PlainText
                wrapMode: Text.WrapAnywhere
                Layout.fillWidth: true
            }
            Label {
                text: sourceKind.currentValue === 3
                    ? qsTr("Use a snapshot of this album’s current local photos.")
                    : qsTr("Save a Library album with the photos available locally. Your originals stay in their folders.")
                wrapMode: Text.Wrap
                Layout.fillWidth: true
            }
        }
        footer: DialogButtonBox {
            Button {
                text: qsTr("Cancel")
                DialogButtonBox.buttonRole: DialogButtonBox.RejectRole
            }
            Button {
                objectName: "codexConfirmPhotoSet"
                text: sourceKind.currentValue === 3 ? qsTr("Use album") : qsTr("Create photo set")
                enabled: sourceKind.currentValue === 3 || (setName.text.trim().length > 0
                    && (sourceKind.currentValue !== 0 || panel.targets.length > 0)
                    && (sourceKind.currentValue !== 2 || sources.folder.toString().length > 0))
                DialogButtonBox.buttonRole: DialogButtonBox.AcceptRole
            }
        }
        onAccepted: panel.assistant.prepareWorkset(sourceKind.currentValue, setName.text, panel.targets, sources.folder)
    }

    Dialog {
        id: consent
        objectName: "codexPhotoConsent"
        parent: Overlay.overlay
        anchors.centerIn: parent
        width: Math.min(480, parent.width - 40)
        modal: true
        title: qsTr("Allow Codex to see this photo set?")

        contentItem: ColumnLayout {
            Label {
                text: qsTr("OpenAI Codex can receive small previews from “%1” (%2 in scope). Originals, file paths, and location metadata stay in Shadow.")
                    .arg(panel.assistant.worksetName).arg(panel.assistant.photoCount)
                textFormat: Text.PlainText
                wrapMode: Text.Wrap
                Layout.fillWidth: true
            }
            ListView {
                objectName: "codexConsentMembers"
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(104, panel.assistant.photoCount * 24)
                model: panel.assistant.photoCount
                clip: true
                ScrollBar.vertical: ScrollBar {}
                delegate: Label {
                    required property int index
                    width: ListView.view.width - 14
                    height: 24
                    verticalAlignment: Text.AlignVCenter
                    text: panel.assistant.worksetTitle(index)
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    color: Theme.textMuted
                }
            }
            CheckBox { id: permitOrganization; text: qsTr("Allow flag, star, and album drafts") }
            CheckBox { id: permitGrade; text: qsTr("Allow draft adjustments") }
            Label {
                text: qsTr("Review drafts before saving. Access expires after 15 minutes or when you close the sidebar.")
                wrapMode: Text.Wrap
                Layout.fillWidth: true
            }
        }
        footer: DialogButtonBox {
            Button {
                text: qsTr("Cancel")
                DialogButtonBox.buttonRole: DialogButtonBox.RejectRole
            }
            Button {
                objectName: "codexPhotoConfirmConsent"
                text: qsTr("Authorize previews")
                enabled: permitOrganization.checked || permitGrade.checked
                DialogButtonBox.buttonRole: DialogButtonBox.AcceptRole
            }
        }
        onAccepted: {
            panel.assistant.authorize(permitOrganization.checked, permitGrade.checked)
            composer.forceActiveFocus()
        }
    }

    Dialog {
        id: reviewBatch
        objectName: "codexOrganizationReview"
        property var photos: []
        parent: Overlay.overlay
        anchors.centerIn: parent
        width: Math.min(560, parent.width - 40)
        modal: true
        title: qsTr("Review Codex’s batch")

        contentItem: ColumnLayout {
            Label {
                visible: panel.assistant.markCount > 0
                text: panel.assistant.markCount === 1
                    ? qsTr("Update the flag or stars on 1 photo.")
                    : qsTr("Update flags or stars on %1 photos.").arg(panel.assistant.markCount)
                wrapMode: Text.Wrap
                Layout.fillWidth: true
            }
            Label {
                visible: panel.assistant.albumCount > 0
                text: panel.assistant.albumCount === 1
                    ? qsTr("Create “%1” with 1 photo.").arg(panel.assistant.albumName)
                    : qsTr("Create “%1” with %2 photos.").arg(panel.assistant.albumName).arg(panel.assistant.albumCount)
                textFormat: Text.PlainText
                wrapMode: Text.Wrap
                Layout.fillWidth: true
            }
            ListView {
                objectName: "codexOrganizationRows"
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(reviewBatch.photos.length * 84, 336, panel.height * 0.45)
                model: reviewBatch.photos
                clip: true
                ScrollBar.vertical: ScrollBar {}
                delegate: RowLayout {
                    id: change
                    required property var modelData
                    width: ListView.view.width - 14
                    height: Math.max(84, implicitHeight)
                    spacing: 10
                    Image {
                        objectName: "codexBatchPreview"
                        Layout.preferredWidth: 104
                        Layout.preferredHeight: 74
                        source: change.modelData.thumbnail
                        sourceSize: Qt.size(160, 120)
                        fillMode: Image.PreserveAspectFit
                        asynchronous: true
                        autoTransform: true
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2
                        Label {
                            Layout.fillWidth: true
                            text: qsTr("%1 · %2").arg(change.modelData.key).arg(change.modelData.title)
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                        }
                        Label {
                            Layout.fillWidth: true
                            visible: change.modelData.hasMark
                            text: qsTr("%1, %2 stars → %3, %4 stars")
                                .arg(panel.flagLabel(change.modelData.beforeFlag)).arg(change.modelData.beforeRating)
                                .arg(panel.flagLabel(change.modelData.afterFlag)).arg(change.modelData.afterRating)
                            color: Theme.textMuted
                            wrapMode: Text.Wrap
                        }
                        Label {
                            visible: change.modelData.albumMember
                            text: qsTr("In the result album")
                            color: Theme.textMuted
                        }
                    }
                }
            }
        }
        footer: DialogButtonBox {
            Button {
                text: qsTr("Discard batch")
                onClicked: {
                    panel.assistant.clearOrganization()
                    reviewBatch.close()
                }
            }
            Button {
                text: qsTr("Cancel")
                DialogButtonBox.buttonRole: DialogButtonBox.RejectRole
            }
            Button {
                objectName: "codexConfirmBatch"
                text: qsTr("Apply batch")
                enabled: panel.assistant.authorized && !panel.assistant.busy && !panel.assistant.applying
                DialogButtonBox.buttonRole: DialogButtonBox.AcceptRole
            }
        }
        onAccepted: panel.assistant.acceptOrganization()
        onClosed: photos = []
    }
}
