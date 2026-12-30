pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Dialogs
import QtQuick.Layouts

Popup {
    id: dialog
    objectName: "exportDialog"

    required property var exportController
    property var targets: []
    readonly property bool versionExport: targets.length === 1
        && targets[0].recipeCommitId !== undefined

    parent: Overlay.overlay
    x: Math.round((parent.width - width) / 2)
    y: Math.round((parent.height - height) / 2)
    width: Math.min(900, parent.width - 40)
    height: Math.min(760, parent.height - 40)
    padding: 0
    modal: true
    dim: true
    focus: true
    // Closing only hides this surface. The controller owns the durable job.
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside

    function present(exportTargets) {
        if (!exportController.busy) {
            targets = exportTargets || [];
            presetSidebar.resetSelection();
        }
        open();
    }

    function selectedOptions() {
        return presetSidebar.selectedOptions()
    }

    function startInFolder(folder) {
        if (exportStart.enabled)
            exportController.startExport(targets, folder, selectedOptions())
    }

    background: Rectangle {
        radius: Theme.controlRadius + 2
        color: Theme.panelRaised
        border.width: 1
        border.color: Theme.borderStrong
    }

    FolderDialog {
        id: destinationFolderDialog
        title: qsTr("Choose export folder")
        onAccepted: dialog.startInFolder(selectedFolder)
    }

    contentItem: ColumnLayout {
        spacing: 0

        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: 20
            Layout.rightMargin: 12
            Layout.topMargin: 15
            Layout.bottomMargin: 13
            spacing: 8

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                Label {
                    text: qsTr("EXPORT")
                    color: Theme.textPrimary
                    renderType: Theme.controlTextRenderType
                    font.pixelSize: Theme.fontTitle
                    font.weight: Font.DemiBold
                }
                Label {
                    objectName: "exportSelectionLabel"
                    Layout.fillWidth: true
                    text: dialog.versionExport
                        ? qsTr("Saved version · %1").arg(dialog.targets[0].versionName)
                        : qsTr("%L1 selected photos").arg(dialog.targets.length)
                    visible: dialog.targets.length > 0
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    color: Theme.textMuted
                    renderType: Theme.controlTextRenderType
                    font.pixelSize: Theme.fontSection
                }
                Label {
                    text: qsTr("Saved locally · unfinished exports resume automatically")
                    color: Theme.textMuted
                    renderType: Theme.controlTextRenderType
                    font.pixelSize: Theme.fontMeta
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
            }

            Label {
                objectName: "exportFileCount"
                visible: dialog.exportController.busy ? dialog.exportController.totalCount > 0
                    : presetSidebar.multiple
                text: dialog.exportController.busy
                    ? qsTr("%L1 files").arg(dialog.exportController.totalCount)
                    : qsTr("%L1 presets · %L2 files").arg(presetSidebar.outputCount)
                        .arg(dialog.targets.length * presetSidebar.outputCount)
                color: Theme.textSecondary
                font.pixelSize: Theme.fontSection
                font.weight: Font.Medium
            }

            ShadowIconButton {
                source: "qrc:/icons/close.svg"
                toolTipText: qsTr("Close")
                accessibleName: toolTipText
                onClicked: dialog.close()
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: Theme.border
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 0

            ExportPresetSidebar {
                id: presetSidebar
                objectName: "exportPresetSidebar"
                Layout.preferredWidth: 220
                Layout.fillHeight: true
                exportController: dialog.exportController
                rasterOnly: dialog.versionExport
                optionProvider: function() { return exportSettings.options() }
                onPresetActivated: preset => exportSettings.applyPreset(preset)
            }

            Rectangle {
                Layout.preferredWidth: 1
                Layout.fillHeight: true
                color: Theme.border
            }

            ExportSettingsPane {
                id: exportSettings
                objectName: "exportSettingsPane"
                Layout.fillWidth: true
                Layout.fillHeight: true
                exportController: dialog.exportController
                rasterOnly: dialog.versionExport
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.leftMargin: 20
            Layout.rightMargin: 20
            Layout.topMargin: 8
            Layout.bottomMargin: 8
            visible: dialog.exportController.retryableOutputs.length > 0
            spacing: 5

            RowLayout {
                Layout.fillWidth: true

                Label {
                    Layout.fillWidth: true
                    text: qsTr("Pending exports")
                    color: Theme.textPrimary
                    font.pixelSize: Theme.fontSection
                    font.weight: Font.DemiBold
                }

                ShadowIconButton {
                    source: "qrc:/icons/refresh.svg"
                    toolTipText: text
                    objectName: "retryFailedExportsButton"
                    text: qsTr("Retry failed outputs")
                    visible: dialog.exportController.retryableOutputs.some(
                        output => !output.destinationConflict)
                    enabled: !dialog.exportController.busy
                    onClicked: dialog.exportController.retryFailedOutputs()
                }
            }

            ListView {
                id: pendingOutputs
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(3, count) * 32
                model: dialog.exportController.retryableOutputs
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                ScrollBar.vertical: ScrollBar {}

                delegate: RowLayout {
                    id: pendingRow
                    required property var modelData
                    width: pendingOutputs.width - 12
                    height: 32
                    spacing: 10

                    Label {
                        Layout.fillWidth: true
                        text: pendingRow.modelData.path
                        textFormat: Text.PlainText
                        color: Theme.textSecondary
                        font.pixelSize: Theme.fontMeta
                        elide: Text.ElideLeft
                        HoverHandler { id: pathHover }
                        ToolTip.visible: pathHover.hovered && truncated
                        ToolTip.text: text
                    }

                    Label {
                        text: pendingRow.modelData.destinationConflict
                            ? qsTr("Name conflict") : qsTr("Export failed")
                        color: Theme.textSecondary
                        font.pixelSize: Theme.fontMeta
                    }

                    ShadowIconButton {
                        source: "qrc:/icons/refresh.svg"
                        toolTipText: text
                        objectName: "retryExportOutputButton"
                        text: qsTr("Retry")
                        enabled: !dialog.exportController.busy
                        onClicked: dialog.exportController.retryOutput(pendingRow.modelData.itemId)
                    }
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.leftMargin: 16
            Layout.rightMargin: 16
            Layout.topMargin: 10
            Layout.bottomMargin: 10
            Layout.preferredHeight: Math.min(
                                      132,
                                      80 + Math.max(0, dialog.exportController.errors.length - 1) * 26
                                  )
            visible: !dialog.exportController.busy
                     && dialog.exportController.errors.length > 0
            radius: Theme.compactControlRadius
            color: Theme.dangerSurface
            border.width: 1
            border.color: Theme.errorBorder

            ColumnLayout {
                id: errorDetails
                anchors.fill: parent
                anchors.margins: 10
                spacing: 6

                Label {
                    text: qsTr("FAILED ITEMS · %1").arg(dialog.exportController.errors.length)
                    color: Theme.dangerText
                    font.pixelSize: Theme.fontMeta
                    font.weight: Font.DemiBold
                    font.letterSpacing: 0.55
                }

                ListView {
                    id: errorList
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.minimumHeight: 42
                    clip: true
                    spacing: 4
                    model: dialog.exportController.errors
                    delegate: Label {
                        required property string modelData
                        width: errorList.width
                        text: modelData
                        color: Theme.textSecondary
                        font.pixelSize: Theme.fontMeta
                        wrapMode: Text.Wrap
                    }
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: Theme.border
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: 16
            Layout.rightMargin: 16
            Layout.topMargin: 12
            Layout.bottomMargin: 12
            spacing: 8

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 5

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Loader {
                        Layout.preferredWidth: 18
                        Layout.preferredHeight: 18
                        // Once the count is known the bar already explains progress.
                        active: dialog.opened && dialog.exportController.busy
                            && dialog.exportController.totalCount === 0
                        visible: active
                        sourceComponent: BusyIndicator {}
                    }

                    Label {
                        Layout.fillWidth: true
                        text: dialog.exportController.statusText
                        color: dialog.exportController.errors.length > 0
                               && !dialog.exportController.busy
                               ? Theme.errorText : Theme.textMuted
                        font.pixelSize: Theme.fontMeta
                        elide: Text.ElideRight
                    }
                }

                ProgressBar {
                    id: exportProgress
                    Layout.fillWidth: true
                    Layout.preferredHeight: 4
                    visible: dialog.exportController.busy && dialog.exportController.totalCount > 0
                    from: 0
                    to: Math.max(1, dialog.exportController.totalCount)
                    value: Math.min(
                               dialog.exportController.currentCount,
                               dialog.exportController.totalCount
                           )
                    background: Rectangle {
                        radius: height / 2
                        color: Theme.controlQuiet
                    }
                    contentItem: Item {
                        Rectangle {
                            width: parent.width * exportProgress.visualPosition
                            height: parent.height
                            radius: height / 2
                            color: dialog.exportController.cancellationRequested
                                   ? Theme.textMuted : Theme.accent
                        }
                    }
                }
            }

            ShadowButton {
                objectName: "exportBackgroundButton"
                visible: dialog.exportController.busy
                text: qsTr("CONTINUE EDITING")
                variant: ShadowButton.Ghost
                onClicked: dialog.close()
            }

            ShadowButton {
                objectName: "exportCancelButton"
                text: qsTr("CANCEL")
                variant: ShadowButton.Ghost
                enabled: !dialog.exportController.cancellationRequested
                onClicked: {
                    if (dialog.exportController.busy)
                        dialog.exportController.cancelExport();
                    else
                        dialog.close();
                }
            }

            ShadowButton {
                id: exportStart
                objectName: "exportStartButton"
                text: dialog.exportController.busy ? qsTr("EXPORTING…") : qsTr("EXPORT")
                variant: ShadowButton.Primary
                enabled: !dialog.exportController.busy && dialog.targets.length > 0
                    && presetSidebar.outputCount > 0
                    && (!dialog.versionExport || exportSettings.format !== "dng")
                onClicked: destinationFolderDialog.open()
            }
        }
    }

}
