pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// Global entry and activity surface. The controller owns the clipboard and
// batch lifetime, so changing workspaces never cancels an admitted operation.
Rectangle {
    id: bar
    objectName: "adjustmentTransferBar"

    property var transferController: null
    property var editor: null
    property var targets: []
    property bool contextVisible: true
    property bool referenceLookAvailable: false
    signal referenceLookRequested()
    readonly property bool available: transferController !== null
    readonly property bool admissionEnabled: available
        && transferController.admissionEnabled !== false
    readonly property bool editorActive: editor !== null && editor.active
    readonly property bool busy: available
        && (transferController.busy || transferController.copying)
    readonly property bool hasClipboard: available && transferController.hasClipboard
    readonly property bool hasResults: available && transferController.results.length > 0
    readonly property int processed: available
        ? transferController.completed + transferController.failed : 0
    readonly property bool canCopy: admissionEnabled && editorActive
        && !editor.stateBusy && !busy
    readonly property var destinationTargets: {
        const values = []
        const seen = ({})
        const sourceId = hasClipboard ? String(transferController.sourcePhotoId) : ""
        const selection = targets || []
        for (let index = 0; index < selection.length; ++index) {
            const target = selection[index]
            const photoId = String(target.photoId || "")
            if (photoId.length === 0 || photoId === sourceId || seen[photoId])
                continue
            seen[photoId] = true
            values.push({
                "photoId": photoId,
                "sourcePath": String(target.sourcePath || ""),
                "title": String(target.title || "")
            })
        }
        return values
    }

    implicitHeight: content.implicitHeight + 16
    color: Theme.panel
    visible: available && (busy || (contextVisible
        && (editorActive || hasClipboard || hasResults)))

    function copyAdjustments() {
        openCopySettings()
    }

    function openCopySettings(target) {
        if (admissionEnabled && !busy)
            transferDialog.presentCopy(target || {})
    }

    function openResults() {
        transferDialog.presentResults()
    }

    Rectangle {
        width: parent.width
        height: 1
        color: Theme.border
    }

    ColumnLayout {
        id: content
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 8
        spacing: 6

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            ShadowIconButton {
                objectName: "referenceLookEntry"
                source: "qrc:/icons/color-mixer-colors.svg"
                variant: ShadowIconButton.Secondary
                text: qsTr("Reference look and style library")
                toolTipText: text
                accessibleName: text
                visible: bar.referenceLookAvailable && bar.editorActive
                enabled: bar.canCopy
                onClicked: bar.referenceLookRequested()
            }

            Item {
                id: copyAction
                visible: bar.contextVisible && bar.editorActive
                implicitWidth: copyAdjustmentsButton.implicitWidth
                implicitHeight: copyAdjustmentsButton.implicitHeight

                ShadowIconButton {
                    id: copyAdjustmentsButton
                    objectName: "copyAdjustmentsButton"
                    anchors.fill: parent
                    source: "qrc:/icons/duplicate.svg"
                    variant: ShadowIconButton.Secondary
                    text: qsTr("Copy style or reference…")
                    enabled: bar.canCopy
                    accessibleName: text
                    toolTipText: qsTr("Choose a style, a lighting reference, or both")
                    onClicked: bar.copyAdjustments()
                }

                HoverHandler { id: copyScopeHover }

                ToolTip {
                    objectName: "copyAdjustmentsUnavailableToolTip"
                    parent: copyAction
                    visible: copyScopeHover.hovered && !copyAdjustmentsButton.enabled
                        && !copyAdjustmentsButton.hovered
                        && copyAdjustmentsButton.toolTipText.length > 0
                    delay: 450
                    text: copyAdjustmentsButton.toolTipText
                }
            }

            ShadowIconButton {
                objectName: "pasteAdjustmentsButton"
                source: "qrc:/icons/grade-node-paste.svg"
                variant: ShadowIconButton.Secondary
                visible: bar.editorActive && bar.contextVisible
                text: bar.hasClipboard && bar.transferController.matchesReference
                    ? qsTr("Apply reference") : qsTr("Paste style")
                enabled: bar.admissionEnabled && bar.hasClipboard && !bar.busy
                    && bar.editorActive && !bar.editor.stateBusy
                    && String(bar.editor.photoId) !== String(bar.transferController.sourcePhotoId)
                accessibleName: text
                toolTipText: bar.hasClipboard && bar.transferController.matchesReference
                    ? qsTr("Match this photo to the copied reference")
                    : qsTr("Append copied adjustments and preserve this photo's existing edits")
                onClicked: bar.transferController.pasteToCurrentPhoto()
            }

            RowLayout {
                visible: bar.contextVisible && bar.hasClipboard
                    && bar.destinationTargets.length > 0
                spacing: 4

                ShadowIconButton {
                    objectName: "applyAdjustmentsToSelectionButton"
                    source: "qrc:/icons/check.svg"
                    variant: ShadowIconButton.Tinted
                    text: qsTr("Apply to %1 selected").arg(bar.destinationTargets.length)
                    enabled: bar.admissionEnabled && !bar.busy
                    accessibleName: text
                    toolTipText: text + "\n"
                        + qsTr("Apply to the selected photos other than the source")
                    onClicked: bar.transferController.applyToPhotos(bar.destinationTargets)
                }

                Label {
                    text: Number(bar.destinationTargets.length).toLocaleString(Qt.locale(), "f", 0)
                    color: Theme.textSecondary
                    font.pixelSize: Theme.fontMeta
                    Accessible.ignored: true
                }
            }

            Label {
                Layout.fillWidth: true
                Layout.minimumWidth: 60
                text: bar.available && bar.transferController.statusText.length > 0
                    ? bar.transferController.statusText : bar.hasClipboard
                        ? qsTr("%1 · %2 nodes").arg(bar.transferController.sourceName)
                            .arg(bar.transferController.nodeCount)
                        : qsTr("Copy adjustments from an open photo")
                color: Theme.textSecondary
                font.pixelSize: Theme.fontMeta
                elide: Text.ElideRight
                ToolTip.visible: sourceHover.hovered && text.length > 0
                ToolTip.text: bar.hasClipboard && !bar.transferController.matchesReference
                    ? qsTr("%1 · %2 nodes").arg(bar.transferController.sourceName)
                        .arg(bar.transferController.nodeCount) : text
                HoverHandler { id: sourceHover }
            }

            BusyIndicator {
                Layout.preferredWidth: 20
                Layout.preferredHeight: 20
                visible: bar.busy
                running: visible
            }

            ShadowButton {
                objectName: "cancelAdjustmentTransferButton"
                compact: true
                visible: bar.available && bar.transferController.busy
                    && !bar.transferController.preparingCopy
                text: qsTr("Cancel")
                onClicked: bar.transferController.cancel()
            }

            ShadowIconButton {
                objectName: "adjustmentTransferResultsButton"
                source: "qrc:/icons/clipboard-list.svg"
                visible: bar.hasResults
                text: bar.available && bar.transferController.failed > 0
                    ? qsTr("Results · %1 need attention").arg(bar.transferController.failed)
                    : qsTr("Results")
                toolTipText: text
                foregroundColor: bar.available && bar.transferController.failed > 0
                    ? Theme.warningText : Theme.transparent
                onClicked: bar.openResults()
            }
        }

        RowLayout {
            Layout.fillWidth: true
            visible: bar.available && bar.transferController.busy
                && !bar.transferController.copying && bar.transferController.total > 0
            spacing: 10

            ProgressBar {
                objectName: "adjustmentTransferProgress"
                Layout.preferredWidth: 160
                palette.highlight: Theme.accent
                from: 0
                to: bar.available ? Math.max(1, bar.transferController.total) : 1
                value: bar.processed
                Accessible.name: qsTr("Adjustment transfer progress")
            }

            Label {
                objectName: "adjustmentTransferProgressLabel"
                text: bar.available ? qsTr("%1 / %2")
                    .arg(bar.processed).arg(bar.transferController.total) : ""
                color: Theme.textSecondary
                font.pixelSize: Theme.fontMeta
            }

            Label {
                Layout.fillWidth: true
                text: bar.available ? bar.transferController.currentPhotoName : ""
                color: Theme.textMuted
                font.pixelSize: Theme.fontMeta
                elide: Text.ElideMiddle
            }
        }
    }

    AdjustmentTransferDialog {
        id: transferDialog
        transferController: bar.transferController
        editor: bar.editor
    }
}
