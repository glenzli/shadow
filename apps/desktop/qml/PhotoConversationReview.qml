pragma ComponentBehavior: Bound
pragma Translator: "PhotoConversation"

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ShadowDialog {
    id: review
    objectName: "codexOrganizationReview"
    required property var assistant
    enum BatchFilter { All, Album, OtherMarks, Outdated }
    property var rows: []
    property int currentFilter: PhotoConversationReview.All
    readonly property var albumRows: rows.filter(row => row.albumMember)
    readonly property var otherRows: rows.filter(row => !row.albumMember)
    readonly property var outdatedRows: rows.filter(row => row.outdatedMark)
    readonly property bool canFilterMembership: albumRows.length > 0 && otherRows.length > 0
    readonly property var visibleRows: {
        switch (currentFilter) {
        case PhotoConversationReview.Album: return albumRows
        case PhotoConversationReview.OtherMarks: return otherRows
        case PhotoConversationReview.Outdated: return outdatedRows
        default: return rows
        }
    }

    anchors.centerIn: parent
    width: Math.min(656, parent.width - 40)
    title: qsTr("Review batch")

    function present() {
        rows = assistant.organizationRows()
        currentFilter = outdatedRows.length > 0 ? PhotoConversationReview.Outdated
            : canFilterMembership ? PhotoConversationReview.Album : PhotoConversationReview.All
        open()
        photos.positionViewAtBeginning()
    }

    function flagLabel(flag) {
        if (flag === "picked")
            return qsTr("Picked")
        if (flag === "rejected")
            return qsTr("Rejected")
        return qsTr("Unflagged")
    }

    onClosed: rows = []
    onCurrentFilterChanged: {
        if (photos)
            photos.positionViewAtBeginning()
    }
    onAccepted: assistant.acceptOrganization()

    Connections {
        target: review.assistant
        function onOrganizationChanged() {
            if (review.visible)
                review.rows = review.assistant.organizationRows()
        }
    }

    contentItem: ColumnLayout {
        spacing: 9

        Label {
            visible: review.assistant.markCount > 0
            text: review.assistant.markCount === 1
                ? qsTr("Update the flag or stars on 1 photo.")
                : qsTr("Update flags or stars on %1 photos.").arg(review.assistant.markCount)
            color: Theme.textSecondary
            wrapMode: Text.WordWrap
            Layout.fillWidth: true
        }

        Label {
            visible: review.assistant.albumCount > 0
            text: review.assistant.albumCount === 1
                ? qsTr("Create “%1” with 1 photo.").arg(review.assistant.albumName)
                : qsTr("Create “%1” with %2 photos.").arg(review.assistant.albumName).arg(review.assistant.albumCount)
            textFormat: Text.PlainText
            color: Theme.textSecondary
            wrapMode: Text.WordWrap
            Layout.fillWidth: true
        }

        RowLayout {
            visible: review.outdatedRows.length > 0
            Layout.fillWidth: true
            spacing: 8

            Label {
                text: qsTr("Flags or stars changed after this draft. Remove the outdated marks to review the rest.")
                color: Theme.warningText
                wrapMode: Text.WordWrap
                Layout.fillWidth: true
            }

            ShadowButton {
                objectName: "codexRemoveOutdatedMarks"
                variant: ShadowButton.Tinted
                text: qsTr("Remove outdated marks")
                enabled: review.assistant.authorized && !review.assistant.busy && !review.assistant.applying
                onClicked: {
                    review.assistant.removeOutdatedMarks()
                    if (review.rows.length === 0)
                        review.reject()
                    else
                        review.currentFilter = PhotoConversationReview.All
                }
            }
        }

        RowLayout {
            visible: review.canFilterMembership || review.outdatedRows.length > 0
            Layout.fillWidth: true
            spacing: 5

            ShadowButton {
                objectName: "photoReviewAll"
                variant: ShadowButton.Ghost
                compact: true
                text: qsTr("All (%1)").arg(review.rows.length)
                selected: review.currentFilter === PhotoConversationReview.All
                Accessible.checkable: true
                Accessible.checked: selected
                onClicked: review.currentFilter = PhotoConversationReview.All
            }
            ShadowButton {
                objectName: "photoReviewAlbum"
                visible: review.canFilterMembership
                variant: ShadowButton.Ghost
                compact: true
                text: qsTr("Result album (%1)").arg(review.albumRows.length)
                selected: review.currentFilter === PhotoConversationReview.Album
                Accessible.checkable: true
                Accessible.checked: selected
                onClicked: review.currentFilter = PhotoConversationReview.Album
            }
            ShadowButton {
                objectName: "photoReviewOtherMarks"
                visible: review.canFilterMembership
                variant: ShadowButton.Ghost
                compact: true
                text: qsTr("Other marks (%1)").arg(review.otherRows.length)
                selected: review.currentFilter === PhotoConversationReview.OtherMarks
                Accessible.checkable: true
                Accessible.checked: selected
                onClicked: review.currentFilter = PhotoConversationReview.OtherMarks
            }
            ShadowButton {
                objectName: "photoReviewOutdatedMarks"
                visible: review.outdatedRows.length > 0
                variant: ShadowButton.Ghost
                compact: true
                text: qsTr("Outdated marks (%1)").arg(review.outdatedRows.length)
                selected: review.currentFilter === PhotoConversationReview.Outdated
                Accessible.checkable: true
                Accessible.checked: selected
                onClicked: review.currentFilter = PhotoConversationReview.Outdated
            }
        }

        ListView {
            id: photos
            objectName: "codexOrganizationRows"
            Accessible.name: qsTr("Proposed photo changes")
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(review.rows.length * 84, 360, review.parent ? review.parent.height * 0.47 : 360)
            model: review.visibleRows
            clip: true
            ScrollBar.vertical: ScrollBar {}

            delegate: RowLayout {
                id: change
                required property var modelData
                width: ListView.view.width - 14
                height: Math.max(84, implicitHeight)
                spacing: 12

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
                    spacing: 3

                    Label {
                        Layout.fillWidth: true
                        text: qsTr("%1 · %2").arg(change.modelData.key).arg(change.modelData.title)
                        textFormat: Text.PlainText
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                    }

                    Label {
                        Layout.fillWidth: true
                        visible: change.modelData.hasMark
                        text: (change.modelData.outdatedMark
                            ? qsTr("Current %1, %2 stars · Draft %3, %4 stars")
                            : qsTr("%1, %2 stars → %3, %4 stars"))
                            .arg(review.flagLabel(change.modelData.beforeFlag)).arg(change.modelData.beforeRating)
                            .arg(review.flagLabel(change.modelData.afterFlag)).arg(change.modelData.afterRating)
                        color: change.modelData.outdatedMark ? Theme.warningText : Theme.textMuted
                        wrapMode: Text.WordWrap
                    }

                    Label {
                        visible: change.modelData.albumMember
                        text: qsTr("In the result album")
                        color: Theme.accentTextMuted
                        font.pixelSize: Theme.fontMeta
                    }
                }
            }
        }
    }

    footer: Item {
        implicitHeight: actions.implicitHeight + Theme.panelPadding

        RowLayout {
            id: actions
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: review.leftPadding
            anchors.rightMargin: review.rightPadding
            spacing: 8

            ShadowButton {
                variant: ShadowButton.Danger
                text: qsTr("Discard batch")
                onClicked: {
                    review.assistant.clearOrganization()
                    review.reject()
                }
            }

            Item { Layout.fillWidth: true }

            ShadowButton {
                variant: ShadowButton.Ghost
                text: qsTr("Cancel")
                onClicked: review.reject()
            }

            ShadowButton {
                objectName: "codexConfirmBatch"
                variant: ShadowButton.Primary
                text: qsTr("Apply batch")
                enabled: review.assistant.authorized && !review.assistant.busy && !review.assistant.applying
                    && review.assistant.outdatedMarkCount === 0 && review.rows.length > 0
                onClicked: review.accept()
            }
        }
    }
}
