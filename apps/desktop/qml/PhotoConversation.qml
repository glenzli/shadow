pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Rectangle {
    id: panel
    objectName: "codexPhotoSidebar"
    required property var assistant
    required property var targets
    required property bool hasAlbum
    property string lastMessage: ""
    property var history: []
    property bool followTail: true
    readonly property bool idle: !assistant.busy && !assistant.preparing && !assistant.applying
    readonly property bool canSubmit: idle
        && composer.text.trim().length > 0 && composer.text.length <= 8000
    signal closeRequested()
    signal resultAlbumRequested(string albumId)

    Accessible.role: Accessible.Pane
    Accessible.name: qsTr("AI conversation")
    color: Theme.panel

    function submit() {
        if (!canSubmit)
            return
        if (!assistant.authorized) {
            if (assistant.photoCount > 0)
                setup.requestAccess()
            else
                setup.choosePhotoSet()
            return
        }
        if (lastMessage.length > 0)
            history = history.slice(-11).concat([{ prompt: lastMessage, reply: assistant.reply }])
        lastMessage = composer.text.trim()
        followTail = true
        assistant.ask(lastMessage)
        composer.clear()
        Qt.callLater(scrollToEnd)
    }

    function scrollToEnd() {
        if (followTail)
            transcript.contentY = Math.max(0, transcript.contentHeight - transcript.height)
    }

    function continueReview(retryUnavailable, title) {
        const previousReply = assistant.reply
        if (!assistant.continueReview(retryUnavailable))
            return
        history = history.slice(-11).concat([{ prompt: lastMessage, reply: previousReply }])
        lastMessage = title
        followTail = true
        Qt.callLater(scrollToEnd)
    }

    function trackScrollPosition() {
        followTail = transcript.contentY + transcript.height + 48 >= transcript.contentHeight
    }

    Connections {
        target: panel.assistant
        function onChanged() {
            if (panel.assistant.authorized)
                return
            undoDialog.close()
            if (panel.lastMessage.length === 0)
                return
            panel.history = []
            panel.lastMessage = ""
            panel.followTail = true
            composer.clear()
            review.close()
        }
    }

    PhotoConversationSetup {
        id: setup
        assistant: panel.assistant
        targets: panel.targets
        hasAlbum: panel.hasAlbum
        onAccessGranted: composer.forceActiveFocus()
    }

    PhotoConversationReview {
        id: review
        assistant: panel.assistant
    }

    ShadowDialog {
        id: undoDialog
        objectName: "codexUndoBatchDialog"
        property string batchId
        property string description
        anchors.centerIn: parent
        width: Math.min(460, parent.width - 40)
        title: qsTr("Undo this AI batch?")
        onOpened: cancelUndo.forceActiveFocus()
        onAccepted: panel.assistant.undoOrganization(batchId)

        contentItem: Label {
            text: undoDialog.description
            textFormat: Text.PlainText
            color: Theme.textSecondary
            wrapMode: Text.WordWrap
        }

        footer: DialogButtonBox {
            alignment: Qt.AlignRight
            spacing: 8
            leftPadding: undoDialog.leftPadding
            rightPadding: undoDialog.rightPadding
            bottomPadding: Theme.panelPadding
            background: Item {}

            ShadowButton {
                id: cancelUndo
                variant: ShadowButton.Ghost
                text: qsTr("Cancel")
                DialogButtonBox.buttonRole: DialogButtonBox.RejectRole
            }
            ShadowButton {
                objectName: "codexConfirmUndoBatch"
                text: qsTr("Undo batch")
                variant: ShadowButton.Primary
                enabled: panel.idle && undoDialog.batchId === panel.assistant.undoBatchId
                    && panel.assistant.authorized
                DialogButtonBox.buttonRole: DialogButtonBox.AcceptRole
            }
        }
    }

    Rectangle {
        anchors.left: parent.left
        height: parent.height
        width: 1
        color: Theme.border
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.leftMargin: Theme.panelPadding
        anchors.rightMargin: Theme.panelPadding
        anchors.topMargin: 8
        anchors.bottomMargin: 12
        spacing: 9

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            ShadowIcon {
                source: "qrc:/icons/ai-conversation.svg"
                color: Theme.textSecondary
            }
            Label {
                text: panel.Accessible.name
                renderType: Theme.controlTextRenderType
                font.pixelSize: Theme.fontTitle
                font.weight: Font.DemiBold
                color: Theme.textPrimary
                Layout.fillWidth: true
            }
            ShadowIconButton {
                objectName: "photoConversationClose"
                source: "qrc:/icons/close.svg"
                toolTipText: qsTr("Close conversation")
                onClicked: panel.closeRequested()
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: Theme.border
        }

        Flickable {
            id: transcript
            objectName: "photoConversationTranscript"
            Layout.fillHeight: true
            Layout.fillWidth: true
            contentWidth: width
            contentHeight: turns.implicitHeight
            boundsBehavior: Flickable.StopAtBounds
            flickableDirection: Flickable.VerticalFlick
            clip: true
            onMovementStarted: panel.followTail = false
            onMovementEnded: panel.trackScrollPosition()
            onContentHeightChanged: Qt.callLater(panel.scrollToEnd)
            ScrollBar.vertical: ScrollBar {
                policy: ScrollBar.AsNeeded
                onPressedChanged: {
                    if (pressed)
                        panel.followTail = false
                    else
                        panel.trackScrollPosition()
                }
            }

            Column {
                id: turns
                width: Math.max(0, transcript.width - 10)
                spacing: 16
                topPadding: 5
                bottomPadding: 8

                Column {
                    visible: panel.lastMessage.length === 0
                    width: parent.width
                    leftPadding: 3
                    topPadding: 13
                    spacing: 9

                    Rectangle {
                        width: 36
                        height: 36
                        radius: 10
                        color: Theme.accentSurface
                        ShadowIcon {
                            anchors.centerIn: parent
                            source: "qrc:/icons/ai-conversation.svg"
                            size: 19
                            color: Theme.accentSelectionText
                        }
                    }

                    Label {
                        width: parent.width - 6
                        text: qsTr("Pick, mark, or try a grade")
                        color: Theme.textPrimary
                        font.pixelSize: Theme.fontTitle
                        font.weight: Font.DemiBold
                        wrapMode: Text.WordWrap
                    }

                    Label {
                        width: parent.width - 6
                        text: qsTr("Ask for what you want to do. You choose which photos the AI can see and review the changes before saving.")
                        color: Theme.textMuted
                        wrapMode: Text.WordWrap
                    }
                }

                Repeater {
                    model: panel.history
                    delegate: Column {
                        id: turn
                        required property var modelData
                        width: parent.width
                        spacing: 12
                        PhotoConversationMessage {
                            width: parent.width
                            fromUser: true
                            body: turn.modelData.prompt
                        }
                        PhotoConversationMessage {
                            visible: body.length > 0
                            width: parent.width
                            body: turn.modelData.reply
                        }
                    }
                }

                PhotoConversationMessage {
                    objectName: "photoConversationLastPrompt"
                    visible: body.length > 0
                    width: parent.width
                    fromUser: true
                    body: panel.lastMessage
                }

                PhotoConversationMessage {
                    objectName: "codexPhotoReply"
                    visible: body.length > 0
                    width: parent.width
                    body: panel.assistant.reply
                }

                Repeater {
                    model: panel.assistant.grades
                    delegate: Frame {
                        id: grade
                        required property var modelData
                        width: parent.width
                        padding: 10
                        background: Rectangle {
                            color: Theme.panelRaised
                            border.color: Theme.border
                            radius: 10
                        }

                        contentItem: ColumnLayout {
                            spacing: 7

                            Label {
                                text: qsTr("%1 · %2").arg(grade.modelData.key).arg(grade.modelData.title)
                                textFormat: Text.PlainText
                                color: Theme.textPrimary
                                font.weight: Font.DemiBold
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }

                            RowLayout {
                                id: gradeComparison
                                readonly property var gradeViews: [
                                    { title: qsTr("Current"), source: grade.modelData.before },
                                    { title: qsTr("Draft"), source: grade.modelData.after }
                                ]
                                Layout.fillWidth: true
                                spacing: 8

                                Repeater {
                                    model: gradeComparison.gradeViews
                                    delegate: ColumnLayout {
                                        id: version
                                        required property var modelData
                                        Layout.fillWidth: true
                                        Layout.minimumWidth: 0
                                        Label {
                                            text: version.modelData.title
                                            color: Theme.textMuted
                                            font.pixelSize: Theme.fontMeta
                                        }
                                        Image {
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 105
                                            source: version.modelData.source
                                            fillMode: Image.PreserveAspectFit
                                            cache: false
                                        }
                                    }
                                }
                            }

                            Label {
                                visible: text.length > 0
                                text: grade.modelData.reason
                                textFormat: Text.PlainText
                                wrapMode: Text.WordWrap
                                color: Theme.textSecondary
                                Layout.fillWidth: true
                            }
                            ShadowButton {
                                objectName: "codexApplyGrade"
                                variant: ShadowButton.Tinted
                                compact: true
                                enabled: panel.assistant.authorized && !panel.assistant.busy
                                    && !panel.assistant.applying
                                text: qsTr("Apply grade")
                                onClicked: panel.assistant.acceptGrade(grade.modelData.key)
                            }
                        }
                    }
                }
            }
        }

        Label {
            visible: panel.assistant.deniedRequests > 0 && panel.assistant.authorized
            objectName: "codexDeniedRequests"
            text: qsTr("Requests outside authorization denied: %1").arg(panel.assistant.deniedRequests)
            color: Theme.warningText
            wrapMode: Text.WordWrap
            Layout.fillWidth: true
        }

        RowLayout {
            visible: activityText.text.length > 0 || !panel.idle
            Layout.fillWidth: true
            spacing: 5

            BusyIndicator {
                visible: panel.assistant.busy || panel.assistant.preparing || panel.assistant.applying
                running: visible
                Layout.preferredWidth: 17
                Layout.preferredHeight: 17
            }

            Label {
                id: activityText
                objectName: "codexPhotoStatus"
                text: panel.assistant.status
                textFormat: Text.PlainText
                color: Theme.textMuted
                font.pixelSize: Theme.fontMeta
                wrapMode: Text.WordWrap
                Layout.fillWidth: true
            }
        }

        RowLayout {
            visible: panel.assistant.resultAlbumId.length > 0 || panel.assistant.undoBatchId.length > 0
            Layout.fillWidth: true
            spacing: 6

            ShadowIconButton {
                source: "qrc:/icons/folder-open.svg"
                toolTipText: text
                objectName: "photoConversationOpenResultAlbum"
                visible: panel.assistant.resultAlbumId.length > 0
                enabled: !panel.assistant.applying
                variant: ShadowIconButton.Tinted
                text: qsTr("Open result album")
                onClicked: panel.resultAlbumRequested(panel.assistant.resultAlbumId)
            }
            ShadowIconButton {
                source: "qrc:/icons/undo.svg"
                toolTipText: text
                objectName: "codexUndoBatch"
                visible: panel.assistant.undoBatchId.length > 0
                enabled: panel.idle && panel.assistant.authorized
                variant: ShadowIconButton.Ghost
                text: qsTr("Undo last AI batch…")
                onClicked: {
                    undoDialog.batchId = panel.assistant.undoBatchId
                    undoDialog.description = panel.assistant.undoBatchDescription()
                    undoDialog.open()
                }
            }
            Item { Layout.fillWidth: true }
        }

        Frame {
            visible: panel.assistant.markCount > 0 || panel.assistant.albumCount > 0
            Layout.fillWidth: true
            padding: 7
            background: Rectangle {
                color: Theme.accentSurfaceQuiet
                border.color: Theme.border
                radius: 9
            }
            contentItem: RowLayout {
                Label {
                    Layout.fillWidth: true
                    text: qsTr("Marks: %1 · Album: %2").arg(panel.assistant.markCount).arg(panel.assistant.albumCount)
                    color: Theme.textSecondary
                    font.pixelSize: Theme.fontSection
                    wrapMode: Text.WordWrap
                }
                ShadowIconButton {
                    source: "qrc:/icons/clipboard-list.svg"
                    toolTipText: text
                    objectName: "codexReviewBatch"
                    text: qsTr("Review batch…")
                    variant: ShadowIconButton.Tinted
                    enabled: !panel.assistant.busy && !panel.assistant.applying
                    onClicked: review.present()
                }
            }
        }

        Frame {
            id: composerCard
            Layout.fillWidth: true
            padding: 8
            background: Rectangle {
                radius: Theme.controlRadius
                color: Theme.controlQuiet
                border.color: composer.activeFocus ? Theme.focusRing : Theme.borderStrong
            }

            contentItem: ColumnLayout {
                spacing: 5

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 4
                    ShadowIcon {
                        source: panel.assistant.authorized ? "qrc:/icons/lock.svg" : "qrc:/icons/album-add.svg"
                        color: panel.assistant.authorized ? Theme.accentSelectionText : Theme.textMuted
                        size: 15
                    }
                    ShadowButton {
                        id: sourceButton
                        objectName: "codexBuildPhotoSet"
                        visible: !panel.assistant.authorized
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        compact: true
                        leftPadding: 6
                        rightPadding: 6
                        variant: ShadowButton.Ghost
                        text: panel.assistant.photoCount > 0 ? scopeTitle.text : qsTr("Choose photos…")
                        accessibleName: panel.assistant.photoCount > 0
                            ? scopeTitle.text + " · " + toolTipText : toolTipText
                        toolTipText: panel.assistant.photoCount > 0 ? qsTr("Change photo set…") : text
                        enabled: !panel.assistant.preparing && !panel.assistant.applying
                        contentItem: Label {
                            text: sourceButton.text
                            textFormat: Text.PlainText
                            font.pixelSize: Theme.fontSection
                            font.weight: Font.Medium
                            color: sourceButton.resolvedForegroundColor
                            verticalAlignment: Text.AlignVCenter
                            elide: Text.ElideRight
                        }
                        onClicked: setup.choosePhotoSet()
                    }
                    Label {
                        id: scopeTitle
                        objectName: "codexPhotoScope"
                        visible: panel.assistant.authorized
                        text: panel.assistant.photoCount === 1
                            ? qsTr("%1 · 1 photo").arg(panel.assistant.worksetName)
                            : qsTr("%1 · %2 photos").arg(panel.assistant.worksetName).arg(panel.assistant.photoCount)
                        textFormat: Text.PlainText
                        color: Theme.textSecondary
                        font.pixelSize: Theme.fontSection
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                        Layout.leftMargin: 3
                    }
                    ShadowButton {
                        objectName: "codexAuthorizePhotos"
                        visible: !panel.assistant.authorized && panel.assistant.photoCount > 0
                        variant: ShadowButton.Tinted
                        compact: true
                        text: qsTr("Authorize…")
                        enabled: !panel.assistant.preparing && !panel.assistant.applying
                        onClicked: setup.requestAccess()
                    }
                    ShadowIconButton {
                        objectName: "codexRevokePhotos"
                        visible: panel.assistant.authorized
                        source: "qrc:/icons/lock-open.svg"
                        toolTipText: qsTr("Withdraw access")
                        onClicked: panel.assistant.revoke()
                    }
                }

                Label {
                    visible: panel.assistant.unavailableCount > 0 && !panel.assistant.authorized
                    text: qsTr("%1 photos without local originals were skipped.").arg(panel.assistant.unavailableCount)
                    color: Theme.textMuted
                    wrapMode: Text.WordWrap
                    font.pixelSize: Theme.fontMeta
                    Layout.fillWidth: true
                }

                RowLayout {
                    visible: panel.assistant.authorized && panel.assistant.unviewedPhotoCount > 0
                    Layout.fillWidth: true
                    Label {
                        text: qsTr("Photos not yet viewed: %L1").arg(panel.assistant.unviewedPhotoCount)
                        color: Theme.textMuted
                        wrapMode: Text.WordWrap
                        font.pixelSize: Theme.fontMeta
                        Layout.fillWidth: true
                    }
                    ShadowButton {
                        objectName: "photoConversationReviewRemaining"
                        visible: panel.lastMessage.length > 0
                        enabled: panel.idle
                        compact: true
                        variant: ShadowButton.Ghost
                        text: qsTr("Review remaining")
                        onClicked: panel.continueReview(false, text)
                    }
                }

                RowLayout {
                    visible: panel.assistant.authorized && panel.assistant.unavailablePreviewCount > 0
                    Layout.fillWidth: true
                    Label {
                        text: qsTr("Photos with unavailable previews: %L1").arg(panel.assistant.unavailablePreviewCount)
                        color: Theme.warningText
                        wrapMode: Text.WordWrap
                        font.pixelSize: Theme.fontMeta
                        Layout.fillWidth: true
                    }
                    ShadowIconButton {
                        source: "qrc:/icons/refresh.svg"
                        toolTipText: text
                        objectName: "photoConversationRetryPreviews"
                        visible: panel.lastMessage.length > 0
                        enabled: panel.idle
                        variant: ShadowIconButton.Ghost
                        text: qsTr("Retry previews")
                        onClicked: panel.continueReview(true, text)
                    }
                }

                ScrollView {
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.max(48, Math.min(108, composer.contentHeight + 12))
                    contentWidth: availableWidth
                    ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
                    clip: true
                    TextArea {
                        id: composer
                        objectName: "codexPhotoPrompt"
                        Accessible.name: qsTr("Message to AI")
                        placeholderText: qsTr("Ask about these photos…")
                        textFormat: TextEdit.PlainText
                        wrapMode: TextEdit.Wrap
                        color: Theme.textPrimary
                        placeholderTextColor: Theme.textMuted
                        selectionColor: Theme.accent
                        selectedTextColor: Theme.selectionForeground
                        renderType: Theme.controlTextRenderType
                        font.pixelSize: Theme.fontBody
                        padding: 6
                        background: Item {}
                        Keys.onPressed: event => {
                            if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                                    && !(event.modifiers & Qt.ShiftModifier) && !composer.inputMethodComposing) {
                                event.accepted = true
                                panel.submit()
                            }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    Label {
                        Layout.fillWidth: true
                        visible: panel.assistant.authorized || composer.text.length > 8000
                        text: composer.text.length > 8000
                            ? qsTr("%1 / %2 characters").arg(composer.text.length).arg(8000)
                            : qsTr("Shared previews: %1 / %2").arg(panel.assistant.sharedPhotoCount)
                                .arg(panel.assistant.photoCount)
                        font.pixelSize: Theme.fontMeta
                        color: composer.text.length > 8000 ? Theme.warningText : Theme.textMuted
                        elide: Text.ElideRight
                    }
                    Item { Layout.fillWidth: true; visible: !panel.assistant.authorized && composer.text.length <= 8000 }
                    ShadowIconButton {
                        objectName: "codexPhotoSend"
                        Layout.alignment: Qt.AlignRight
                        variant: ShadowIconButton.Primary
                        source: "qrc:/icons/send-up.svg"
                        buttonSize: Theme.controlHeight
                        cornerRadius: Theme.controlRadius
                        toolTipText: qsTr("Send")
                        enabled: panel.canSubmit
                        onClicked: panel.submit()
                    }
                }
            }
        }
    }
}
