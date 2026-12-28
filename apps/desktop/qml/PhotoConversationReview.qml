pragma ComponentBehavior: Bound
pragma Translator: "PhotoConversation"

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ShadowDialog {
    id: review
    objectName: "codexOrganizationReview"
    required property var assistant
    property var rows: []
    property int currentFilter: 0
    readonly property var albumRows: rows.filter(row => row.albumMember)
    readonly property var otherRows: rows.filter(row => !row.albumMember)
    readonly property var visibleRows: currentFilter === 1 ? albumRows
        : currentFilter === 2 ? otherRows : rows

    anchors.centerIn: parent
    width: Math.min(656, parent.width - 40)
    title: qsTr("Review batch")

    function present() {
        rows = assistant.organizationRows()
        currentFilter = albumRows.length > 0 && otherRows.length > 0 ? 1 : 0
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
            visible: review.albumRows.length > 0 && review.otherRows.length > 0
            Layout.fillWidth: true
            spacing: 5

            ShadowButton {
                objectName: "photoReviewAll"
                variant: ShadowButton.Ghost
                compact: true
                text: qsTr("All (%1)").arg(review.rows.length)
                selected: review.currentFilter === 0
                Accessible.checkable: true
                Accessible.checked: selected
                onClicked: review.currentFilter = 0
            }
            ShadowButton {
                objectName: "photoReviewAlbum"
                variant: ShadowButton.Ghost
                compact: true
                text: qsTr("Result album (%1)").arg(review.albumRows.length)
                selected: review.currentFilter === 1
                Accessible.checkable: true
                Accessible.checked: selected
                onClicked: review.currentFilter = 1
            }
            ShadowButton {
                objectName: "photoReviewOtherMarks"
                variant: ShadowButton.Ghost
                compact: true
                text: qsTr("Other marks (%1)").arg(review.otherRows.length)
                selected: review.currentFilter === 2
                Accessible.checkable: true
                Accessible.checked: selected
                onClicked: review.currentFilter = 2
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
                        text: qsTr("%1, %2 stars → %3, %4 stars")
                            .arg(review.flagLabel(change.modelData.beforeFlag)).arg(change.modelData.beforeRating)
                            .arg(review.flagLabel(change.modelData.afterFlag)).arg(change.modelData.afterRating)
                        color: Theme.textMuted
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
                onClicked: review.accept()
            }
        }
    }
}
