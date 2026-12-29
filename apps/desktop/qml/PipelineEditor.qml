pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Dialogs
import QtQuick.Layouts

ApplicationWindow {
    id: window
    required property var preferences
    required property var editor
    required property var interchangeController
    required property var editPreviewPresentation
    required property var opticsProfileLibrary
    required property var lutLibrary
    required property var pipeline
    required property var documentHistory
    property bool closeAfterDocumentSave: false

    width: 1480
    height: 920
    minimumWidth: 1100
    minimumHeight: 680
    flags: Qt.Window | Qt.ExpandedClientAreaHint | Qt.NoTitleBarBackgroundHint
    visible: true
    color: Theme.window
    readonly property string descriptiveTitle: pipeline.externalEdit
        ? qsTr("Shadow · Material Editor") : qsTr("Shadow · Independent Editor")
    title: Qt.platform.os === "osx" ? "" : descriptiveTitle

    Binding { target: Theme; property: "effectiveDark"; value: window.preferences.dark }

    function requestClose() {
        if (pipeline.photoCount === 0 || !pipeline.documentDirty)
            pipeline.cancel()
        else
            closeDialog.open()
    }
    function exportPhotos() {
        if (!pipeline.interactive || pipeline.completedCount > 0)
            pipeline.complete()
        else
            exportDialog.open()
    }
    function saveDocument(saveAs) {
        if (!saveAs && pipeline.documentPath.length > 0)
            pipeline.saveCurrentDocument()
        else
            documentPicker.open()
    }
    Connections {
        target: pipeline
        function onDocumentSaved() {
            if (window.closeAfterDocumentSave) {
                window.closeAfterDocumentSave = false
                pipeline.cancel()
            }
        }
        function onChanged() {
            if (pipeline.errorText.length > 0)
                window.closeAfterDocumentSave = false
        }
    }
    Shortcut {
        sequences: [StandardKey.Save]
        enabled: pipeline.interactive && pipeline.photoCount > 0 && !pipeline.busy
        onActivated: window.saveDocument(false)
    }
    Shortcut {
        sequences: [StandardKey.SaveAs]
        enabled: pipeline.interactive && pipeline.photoCount > 0 && !pipeline.busy
        onActivated: window.saveDocument(true)
    }
    onClosing: function(close) {
        close.accepted = false
        requestClose()
    }

    Shortcut {
        sequences: [StandardKey.Open]
        enabled: pipeline.interactive && !pipeline.busy && !pipeline.finished
            && pipeline.completedCount === 0
        onActivated: photoPicker.open()
    }
    Shortcut {
        sequence: "Ctrl+Shift+E"
        enabled: pipeline.photoCount > 0 && !pipeline.busy && !pipeline.finished
        onActivated: window.exportPhotos()
    }
    DropArea {
        anchors.fill: parent
        enabled: pipeline.interactive && !pipeline.busy && !pipeline.finished
            && pipeline.completedCount === 0
        onDropped: drop => {
            if (drop.hasUrls) {
                pipeline.addFiles(drop.urls)
                drop.acceptProposedAction()
            }
        }
    }

    header: Column {
        ShadowTitleBar {
            width: parent.width
            hostWindow: window
            Accessible.name: window.descriptiveTitle
            RowLayout {
                anchors.fill: parent
                spacing: 12
                Label {
                    text: "SHADOW"
                    font.pixelSize: Theme.fontSubheading
                    font.weight: Font.DemiBold
                    font.letterSpacing: 2.5
                    color: Theme.textPrimary
                }
                Rectangle {
                    implicitWidth: 1
                    implicitHeight: 18
                    color: Theme.border
                }
                Label {
                    text: qsTr("Independent Editor")
                    font.pixelSize: Theme.fontSubheading
                    font.weight: Font.DemiBold
                    color: Theme.textPrimary
                    ToolTip.visible: sessionTitleHover.hovered
                    ToolTip.delay: 450
                    ToolTip.text: qsTr("This session is separate from your Library.")
                    HoverHandler { id: sessionTitleHover }
                }
                Item {
                    Layout.fillWidth: true
                }
                Row {
                    visible: pipeline.photoCount > 0 && !pipeline.finished
                    spacing: 8
                    ShadowIconButton {
                        objectName: "pipelineUndoButton"
                        source: "qrc:/icons/undo.svg"
                        toolTipText: qsTranslate("Main", "Undo")
                        enabled: pipeline.currentPhotoEditable && !pipeline.busy
                            && window.editor.active && window.editor.canUndo
                            && !window.editor.stateBusy
                        onClicked: window.editor.undo()
                    }
                    ShadowIconButton {
                        objectName: "pipelineRedoButton"
                        source: "qrc:/icons/redo.svg"
                        toolTipText: qsTranslate("Main", "Redo")
                        enabled: pipeline.currentPhotoEditable && !pipeline.busy
                            && window.editor.active && window.editor.canRedo
                            && !window.editor.stateBusy
                        onClicked: window.editor.redo()
                    }
                }
                ShadowIconButton {
                    objectName: "pipelineOpenPhotosButton"
                    source: "qrc:/icons/folder-open.svg"
                    toolTipText: qsTr("Open photos…")
                    visible: pipeline.interactive && !pipeline.finished
                    enabled: !pipeline.busy && pipeline.completedCount === 0
                    onClicked: photoPicker.open()
                }
                ShadowIconButton {
                    objectName: "pipelineSaveDocumentButton"
                    source: "qrc:/icons/save.svg"
                    text: qsTr("Save document…")
                    toolTipText: text
                    visible: pipeline.interactive
                    enabled: pipeline.photoCount > 0 && !pipeline.busy
                    onClicked: window.saveDocument(false)
                }
                ShadowIconButton {
                    objectName: "pipelineSaveDocumentAsButton"
                    source: "qrc:/icons/save-as.svg"
                    text: qsTr("Save as…")
                    toolTipText: text
                    visible: pipeline.interactive && pipeline.documentPath.length > 0
                    enabled: pipeline.photoCount > 0 && !pipeline.busy
                    onClicked: window.saveDocument(true)
                }
                ShadowIconButton {
                    objectName: "pipelineDocumentHistoryButton"
                    source: "qrc:/icons/history.svg"
                    text: qsTr("History")
                    toolTipText: text
                    visible: pipeline.interactive
                    enabled: editor.active && !pipeline.busy
                    onClicked: documentHistoryDialog.open()
                }
                ShadowIconButton {
                    objectName: "pipelineCloseSessionButton"
                    source: "qrc:/icons/close.svg"
                    toolTipText: pipeline.finished ? qsTr("Close") : qsTr("Cancel session")
                    onClicked: window.requestClose()
                }
                Rectangle {
                    implicitWidth: 1
                    implicitHeight: 18
                    visible: !pipeline.finished
                    color: Theme.border
                }
                ShadowButton {
                    objectName: "externalEditReturnButton"
                    text: pipeline.documentProtocol ? qsTr("Return editable document") : qsTr("Return edited image")
                    variant: ShadowButton.Primary
                    visible: (pipeline.externalEdit || pipeline.documentProtocol) && !pipeline.finished
                    enabled: pipeline.photoCount > 0 && !pipeline.busy
                    onClicked: window.exportPhotos()
                }
                ShadowIconButton {
                    objectName: "pipelineExportPhotosButton"
                    variant: ShadowIconButton.Tinted
                    source: pipeline.completedCount > 0 ? "qrc:/icons/refresh.svg" : "qrc:/icons/export.svg"
                    visible: !pipeline.finished && !pipeline.externalEdit && !pipeline.documentProtocol
                    toolTipText: pipeline.completedCount > 0
                        ? qsTr("Retry remaining") : qsTr("Export %1 photos…").arg(pipeline.photoCount)
                    enabled: pipeline.photoCount > 0 && !pipeline.busy
                    onClicked: window.exportPhotos()
                }
            }
        }
        ToolBar {
            width: parent.width
            implicitHeight: 44
            leftPadding: 16
            rightPadding: 16
            visible: pipeline.photoCount > 0 && !pipeline.exportPending && !pipeline.finished
            background: Rectangle { color: Theme.chrome }
            contentItem: RowLayout {
                spacing: 8
                ShadowIconButton {
                    source: "qrc:/icons/chevron-left.svg"
                    toolTipText: qsTr("Previous photo")
                    enabled: pipeline.currentIndex > 0 && pipeline.navigationEnabled
                    onClicked: pipeline.selectPhoto(pipeline.currentIndex - 1)
                }
                ShadowComboBox {
                    id: photoSelector
                    objectName: "pipelinePhotoSelector"
                    Layout.preferredWidth: 320
                    model: pipeline.photos
                    textRole: "name"
                    currentIndex: pipeline.currentIndex
                    enabled: pipeline.navigationEnabled
                    onActivated: index => pipeline.selectPhoto(index)
                }
                ShadowIconButton {
                    source: "qrc:/icons/chevron-right.svg"
                    toolTipText: qsTr("Next photo")
                    enabled: pipeline.currentIndex + 1 < pipeline.photoCount
                        && pipeline.navigationEnabled
                    onClicked: pipeline.selectPhoto(pipeline.currentIndex + 1)
                }
                Label {
                    text: pipeline.photoCount > 0
                        ? qsTr("%1 / %2").arg(pipeline.currentIndex + 1).arg(pipeline.photoCount) : ""
                    color: Theme.textMuted
                    font.pixelSize: Theme.fontMeta
                }
                Label {
                    Layout.fillWidth: true
                    elide: Text.ElideMiddle
                    text: pipeline.documentPath.length > 0 ? pipeline.documentPath : editor.title
                    textFormat: Text.PlainText
                    color: Theme.textMuted
                    font.pixelSize: Theme.fontMeta
                }
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: errorRow.implicitHeight + 20
            visible: pipeline.errorText.length > 0 || editor.autosaveFailed
            color: Theme.panelRaised
            RowLayout {
                id: errorRow
                anchors.fill: parent
                anchors.margins: 10
                Label {
                    Layout.fillWidth: true
                    text: pipeline.errorText.length > 0 ? pipeline.errorText : editor.autosaveErrorText
                    wrapMode: Text.Wrap
                    color: Theme.errorText
                    font.pixelSize: Theme.fontBody
                }
                ShadowButton {
                    text: qsTr("Retry saving")
                    visible: editor.autosaveFailed
                    enabled: !editor.stateBusy
                    onClicked: editor.retryAutosave()
                }
            }
        }
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            PrecisionWorkspace {
                id: workspace
                objectName: "pipelinePrecisionWorkspace"
                anchors.fill: parent
                visible: pipeline.photoCount > 0 && !pipeline.exportPending && !pipeline.finished
                enabled: pipeline.currentPhotoEditable
                editor: window.editor
                interchangeController: window.interchangeController
                editPreviewPresentation: window.editPreviewPresentation
                // The independent editor already owns its own photo navigation.
                // It has no Library-neighbor preheater to expose here.
                editNeighborPreheater: ({
                    previousTarget: { photoId: "" },
                    nextTarget: { photoId: "" },
                    preparing: false,
                    prepared: false
                })
                lutLibrary: window.lutLibrary
                captureMetadata: pipeline.captureMetadata
                onOpenLutLibraryRequested: lutManager.openManager()
                onOpenOpticsProfileLibraryRequested: opticsProfileManager.openManager()
                onReturnToReviewRequested: window.requestClose()
            }
            ColumnLayout {
                anchors.centerIn: parent
                width: Math.min(560, parent.width - 48)
                visible: pipeline.photoCount === 0 || pipeline.exportPending || pipeline.finished
                spacing: 16
                BusyIndicator {
                    Layout.alignment: Qt.AlignHCenter
                    running: pipeline.exportPending
                    visible: running
                }
                Label {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: pipeline.finished ? qsTr("Export complete")
                        : pipeline.exportPending ? pipeline.statusText
                        : qsTr("Open one photo or a set of photos")
                    wrapMode: Text.Wrap
                    font.pixelSize: Theme.fontHeading
                    color: Theme.textPrimary
                }
                Label {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    text: pipeline.finished || pipeline.exportPending ? pipeline.outputFolder
                        : qsTr("Drop photos or a Shadow document here. Save a document to keep the originals, edits and history together.")
                    font.pixelSize: Theme.fontBody
                    color: Theme.textSecondary
                }
                ShadowButton {
                    Layout.alignment: Qt.AlignHCenter
                    visible: !pipeline.finished && !pipeline.exportPending
                    text: qsTr("Open photos…")
                    enabled: pipeline.interactive && !pipeline.busy
                    onClicked: photoPicker.open()
                }
            }
        }
    }
    footer: ToolBar {
        implicitHeight: 40
        background: Rectangle { color: Theme.chrome }
        RowLayout {
            anchors.fill: parent
            anchors.margins: 6
            BusyIndicator { running: pipeline.busy; visible: running; implicitWidth: 28; implicitHeight: 28 }
            Label {
                objectName: "pipelineStatusLabel"
                Layout.fillWidth: true
                text: pipeline.statusText
                color: Theme.textSecondary
                font.pixelSize: Theme.fontMeta
                elide: Text.ElideRight
            }
            ShadowButton {
                text: qsTr("Stop export")
                visible: pipeline.exporting
                onClicked: pipeline.stopExport()
            }
        }
    }
    FileDialog {
        id: photoPicker
        title: qsTr("Open photos for independent editing")
        fileMode: FileDialog.OpenFiles
        nameFilters: [qsTr("Photos and Shadow documents (*.shdw *.nef *.nrw *.cr2 *.cr3 *.arw *.raf *.orf *.rw2 *.pef *.srw *.dng *.jpg *.jpeg *.png *.tif *.tiff *.heic *.heif)"), qsTr("All files (*)")]
        onAccepted: pipeline.addFiles(selectedFiles)
    }
    PipelineExportDialog {
        id: exportDialog
        pipeline: window.pipeline
    }
    FileDialog {
        id: documentPicker
        title: qsTr("Save editable Shadow document")
        fileMode: FileDialog.SaveFile
        defaultSuffix: "shdw"
        nameFilters: [qsTr("Shadow documents (*.shdw)")]
        onAccepted: pipeline.saveDocument(selectedFile)
        onRejected: window.closeAfterDocumentSave = false
    }
    DocumentHistoryDialog {
        id: documentHistoryDialog
        parent: Overlay.overlay
        anchors.centerIn: parent
        history: window.documentHistory
    }
    ShadowDialog {
        id: closeDialog
        parent: Overlay.overlay
        anchors.centerIn: parent
        objectName: "pipelineCloseSessionDialog"
        width: Math.min(450, parent ? parent.width - 40 : 450)
        height: Math.min(280, parent ? parent.height - 40 : 280)
        modal: true
        title: qsTr("Close this editing session?")
        contentItem: Label {
            text: qsTr("Save a Shadow document to keep the edits and history. Changes since the last document save will be discarded when closing.")
            wrapMode: Text.Wrap
            font.pixelSize: Theme.fontBody
            color: Theme.textPrimary
        }
        footer: DialogButtonBox {
            alignment: Qt.AlignRight
            spacing: 8
            leftPadding: 20; rightPadding: 20; topPadding: 0; bottomPadding: 20
            background: Item {}
            ShadowButton { text: qsTr("Keep editing"); onClicked: closeDialog.close() }
            ShadowButton {
                text: qsTr("Save and close")
                visible: pipeline.interactive
                enabled: !pipeline.busy
                onClicked: { closeDialog.close(); window.closeAfterDocumentSave = true; window.saveDocument(false) }
            }
            ShadowButton { variant: ShadowButton.Danger; text: qsTr("Close session"); onClicked: { closeDialog.close(); pipeline.cancel() } }
        }
    }
    LutManagerWindow { id: lutManager; lutLibrary: window.lutLibrary }
    OpticsProfileManagerWindow {
        id: opticsProfileManager
        editor: window.editor
        opticsProfileLibrary: window.opticsProfileLibrary
    }
}
