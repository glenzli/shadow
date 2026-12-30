pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Dialogs
import QtQuick.Layouts

ApplicationWindow {
    id: window

    required property var controller
    required property var justifiedReviewLayout
    required property var reviewGalleryGrouping
    required property var editor
    required property var editNeighborPreheater
    required property var editInterchangeController
    property var adjustmentTransferController: null
    property var referenceLookController: null
    property var codexPhotoAssistant: null
    property bool photoConversationOpen: false
    property var sharedGradeLinkController: null
    property var lutExportController: null
    required property var editPreviewPresentation
    required property var compositionController
    required property var exportController
    required property var cacheMaintenanceController
    required property var peopleAnalysisController
    required property var peopleScopeController
    required property var semanticSearchController
    required property var similarReviewController
    required property var reviewClusteringController
    required property var smartCategoryController
    required property var imageUnderstandingController
    required property var aiPreferences
    required property var cachePreferences
    required property var historyController
    required property var preferences
    required property var storageProfileController
    property bool profileRestartPending: false
    required property var personalProfile
    required property var personalLocationSearch
    required property var mapProviderPreferences
    required property var libraryWebMapController
    required property var amapPlaceSearchService
    required property var lutLibrary
    required property var opticsProfileLibrary
    required property string initialSettingsSection
    readonly property int reviewWorkspacePage: 0
    readonly property int precisionWorkspacePage: 1
    readonly property int libraryManagementPage: 2
    readonly property int peopleWorkspacePage: 3
    readonly property int mapWorkspacePage: 4
    property int workspaceIndex: reviewWorkspacePage
    readonly property bool photoConversationAvailable: codexPhotoAssistant !== null
        && (workspaceIndex === reviewWorkspacePage || workspaceIndex === precisionWorkspacePage)
    onWorkspaceIndexChanged: {
        editNeighborPreheater.enabled = workspaceIndex === precisionWorkspacePage
        if (workspaceIndex !== reviewWorkspacePage && workspaceIndex !== precisionWorkspacePage)
            closePhotoConversation()
    }

    function closePhotoConversation() {
        photoConversationOpen = false
        if (codexPhotoAssistant)
            codexPhotoAssistant.revoke()
    }

    function photoConversationTargets() {
        if (workspaceIndex === precisionWorkspacePage && editor.active) {
            return [{
                photoId: editor.photoId, representationId: editor.representationId,
                sourcePath: editor.sourcePath, title: editor.title, sourceAvailable: true
            }]
        }
        return reviewWorkspace.batchSelectionTargets()
    }
    // Precision keeps an edit-scoped snapshot. Review selection may move while
    // the editor remains open, especially after a remote photo is materialized
    // into a distinct local Catalog identity.
    property var precisionCaptureMetadata: ({})

    width: 1480
    height: 920
    minimumWidth: 1200
    minimumHeight: 680
    // Keep the native frame and traffic-light controls, but let the app chrome
    // paint through the title-bar area. The ToolBar below consumes SafeArea
    // margins and delegates drags on its empty surface to the window manager.
    flags: Qt.Window | Qt.ExpandedClientAreaHint | Qt.NoTitleBarBackgroundHint
    visible: !profileRestartPending
    color: Theme.chrome
    // Propagate the same design tokens into any remaining Qt Quick Control
    // that has not yet been promoted to a Shadow semantic component.
    palette.window: Theme.chrome
    palette.windowText: Theme.textPrimary
    palette.base: Theme.panelRaised
    palette.alternateBase: Theme.panel
    palette.text: Theme.textPrimary
    palette.button: Theme.buttonSurface
    palette.buttonText: Theme.textPrimary
    palette.mid: Theme.border
    palette.dark: Theme.borderStrong
    palette.light: Theme.panelRaised
    palette.highlight: Theme.accent
    palette.highlightedText: Theme.selectionForeground
    palette.placeholderText: Theme.textPlaceholder
    palette.disabled.text: Theme.textDisabled
    palette.disabled.buttonText: Theme.textDisabled
    palette.disabled.button: Theme.buttonDisabledSurface
    readonly property string storageProfileLabel: storageProfileController.currentName
    readonly property string workspaceTitle:
        workspaceIndex === reviewWorkspacePage
        ? qsTr("Shadow · Review")
        : workspaceIndex === precisionWorkspacePage
            ? qsTr("Shadow · Precision")
            : workspaceIndex === mapWorkspacePage
                ? qsTr("Shadow · Map")
                : workspaceIndex === peopleWorkspacePage
                    ? qsTr("Shadow · People")
                    : qsTr("Shadow · Library")
    readonly property string descriptiveTitle:
        qsTr("%1 · %2").arg(workspaceTitle).arg(storageProfileLabel)
    // macOS would otherwise draw a second native title beside our integrated
    // navigation. Mission Control and the Dock still receive the app identity.
    title: Qt.platform.os === "osx" ? "" : descriptiveTitle

    readonly property color panel: Theme.panel
    readonly property color panelRaised: Theme.panelRaised
    readonly property color border: Theme.border
    readonly property color textPrimary: Theme.textPrimary
    readonly property color textMuted: Theme.textMuted
    readonly property color accent: Theme.accent
    readonly property bool modalSurfaceClear:
        !applicationSettingsDialog.opened
        && !storageProfilesDialog.opened
        && !personalProfileDialog.opened
        && !exportDialog.opened
        && !compositionDialog.opened
        && !historyDrawer.opened
    readonly property bool photoShortcutsAllowed: {
        const item = window.activeFocusItem
        const editingText = item && (typeof item.cursorPosition === "number"
                                     || item.inputMethodComposing === true)
        return window.modalSurfaceClear && !applicationSettingsDialog.visible && !editingText
    }
    readonly property bool nativeWebMapForegroundAllowed:
        window.workspaceIndex === mapWorkspacePage
        && modalSurfaceClear
    readonly property bool nativeLocationDialogWebMapAllowed:
        window.workspaceIndex === reviewWorkspacePage
        && modalSurfaceClear
    readonly property bool mapNativeSurfaceBlocked:
        mapWorkspace.nativeSurfaceBlocked

    function synchronizeTheme() {
        const configuredMode = String(preferences.appearanceMode)
        if (configuredMode === "light")
            Theme.mode = Theme.Light
        else if (configuredMode === "dark")
            Theme.mode = Theme.Dark
        else
            Theme.mode = Theme.System

        const effectiveAppearance = String(preferences.effectiveAppearance)
        Theme.effectiveDark = effectiveAppearance === "dark"
            ? true
            : effectiveAppearance === "light" ? false : Boolean(preferences.dark)
    }

    Component.onCompleted: {
        editNeighborPreheater.enabled = workspaceIndex === precisionWorkspacePage
        synchronizeTheme()
        if (initialSettingsSection.length > 0) {
            Qt.callLater(function() {
                applicationSettingsDialog.present(initialSettingsSection)
            })
        }
    }

    Connections {
        target: window.preferences

        function onAppearanceModeChanged() {
            window.synchronizeTheme()
        }

        function onEffectiveAppearanceChanged() {
            window.synchronizeTheme()
        }
    }

    ApplicationSettingsDialog {
        id: applicationSettingsDialog
        preferences: window.preferences
        aiPreferences: window.aiPreferences
        peopleAnalysisController: window.peopleAnalysisController
        imageUnderstandingController: window.imageUnderstandingController
        cachePreferences: window.cachePreferences
        cacheMaintenanceController: window.cacheMaintenanceController
        mapProviderPreferences: window.mapProviderPreferences
        editor: window.editor
        hostWidth: window.width
        hostHeight: window.height
        onOpenLutLibraryRequested: {
            close()
            window.openLutManager()
        }
        onOpenOpticsProfileLibraryRequested: {
            close()
            window.openOpticsProfileManager()
        }
        onManageLibrariesRequested: {
            close()
            storageProfilesDialog.open()
        }
    }

    StorageProfilesDialog {
        id: storageProfilesDialog
        objectName: "storageProfilesDialog"
        profileManager: window.storageProfileController
        hostWidth: window.width
        hostHeight: window.height
    }

    Connections {
        target: window.storageProfileController
        function onChanged() {
            if (!window.storageProfileController.busy
                && window.storageProfileController.errorText.length > 0
                && !storageProfilesDialog.opened)
                Qt.callLater(storageProfilesDialog.open)
        }
    }

    PersonalProfileDialog {
        id: personalProfileDialog
        profile: window.personalProfile
        controller: window.controller
        locationSearch: window.personalLocationSearch
        hostWidth: window.width
        hostHeight: window.height
    }

    LutManagerWindow {
        id: lutManager
        lutLibrary: window.lutLibrary
    }

    OpticsProfileManagerWindow {
        id: opticsProfileManager
        editor: window.editor
        opticsProfileLibrary: window.opticsProfileLibrary
    }

    PhotoCompositionDialog {
        id: compositionDialog
        compositionController: window.compositionController
    }

    ExportDialog {
        id: exportDialog
        exportController: window.exportController
    }

    HistoryDrawer {
        id: historyDrawer
        historyController: window.historyController
        editor: window.editor
        hostWindow: window
        exportBusy: window.exportController.busy || window.storageProfileController.busy
        onExportVersionRequested: target => {
            historyDrawer.close()
            exportDialog.present([target])
        }
    }

    function openLutManager() {
        lutManager.openManager()
    }

    function openOpticsProfileManager() {
        opticsProfileManager.openManager()
    }

    FolderDialog {
        id: libraryFolderDialog
        title: qsTr("Choose a photo folder")
        onAccepted: window.controller.scanFolder(selectedFolder)
    }

    function leavePrecision(workspace) {
        // Precision owns an asynchronous edit session. Merely hiding its
        // StackLayout page left the old source active, so a subsequent grid
        // open could appear to reopen the previous photo. Close the session
        // first; its autosave path is non-blocking and safely chains a later
        // selection if the user immediately opens another item.
        if (workspaceIndex === precisionWorkspacePage)
            editor.closePhoto()
        workspaceIndex = workspace
    }

    Connections {
        target: window.peopleAnalysisController
        function onGroupOpened(groupId, name, photoIds) {
            if (peopleWorkspace.useCurrentScope || !window.peopleScopeController.active)
                window.controller.openPerson(groupId, name, photoIds)
            else
                window.controller.openPersonAllLibrary(groupId, name, photoIds)
            window.showReview()
        }
        function onResultsChanged() {
            const id = window.controller.personFilterId
            if (id.length > 0)
                window.controller.setPersonFilter(id, window.peopleAnalysisController.groupName(id),
                    window.peopleAnalysisController.groupPhotoIds(id))
        }
    }

    function showReview() {
        leavePrecision(reviewWorkspacePage)
    }

    function showPrecision() {
        if (workspaceIndex !== precisionWorkspacePage
                && reviewWorkspace.canOpenSelectedPhoto) {
            reviewWorkspace.openSelectedPhoto()
            return
        }
        if (editor.active || editor.busy)
            workspaceIndex = precisionWorkspacePage
    }

    function showLibrary() {
        leavePrecision(libraryManagementPage)
    }

    function showPeople() {
        leavePrecision(peopleWorkspacePage)
    }

    function showMap() {
        leavePrecision(mapWorkspacePage)
    }

    function chooseLibraryFolder() {
        libraryFolderDialog.open()
    }

    function openPrecision(photoId, representationId, sourcePath, photoTitle, previewSource,
                           captureMetadata) {
        if (editor.openPhoto(photoId, representationId, sourcePath, photoTitle,
                             previewSource || "")) {
            precisionCaptureMetadata = captureMetadata || ({})
            reviewWorkspace.precisionOpenStatus = ""
            workspaceIndex = precisionWorkspacePage
        } else {
            reviewWorkspace.reportPrecisionOpenFailure(editor.statusText)
        }
    }

    function openAdjacentEdit(direction) {
        const target = direction > 0
            ? editNeighborPreheater.nextTarget
            : editNeighborPreheater.previousTarget
        if (!target || String(target.photoId || "").length === 0)
            return
        reviewWorkspace.selectPhoto(target, Qt.NoModifier)
        reviewWorkspace.openSelectedPhoto()
    }

    function maybeLoadMoreForAdjacentEdit() {
        if (editNeighborPreheater.enabled && editNeighborPreheater.atLoadedEnd
                && controller.hasMore && !controller.loadingMore
                && !controller.refreshing && !controller.scanning
                && !controller.comparisonBusy && !controller.decisionBusy)
            controller.loadMore()
    }

    Connections {
        target: window.editNeighborPreheater
        function onTargetsChanged() {
            Qt.callLater(window.maybeLoadMoreForAdjacentEdit)
        }
    }

    Connections {
        target: window.controller
        function onScanningChanged() {
            Qt.callLater(window.maybeLoadMoreForAdjacentEdit)
        }
        function onRefreshingChanged() {
            Qt.callLater(window.maybeLoadMoreForAdjacentEdit)
        }
        function onComparisonStateChanged() {
            Qt.callLater(window.maybeLoadMoreForAdjacentEdit)
        }
        function onDecisionStateChanged() {
            Qt.callLater(window.maybeLoadMoreForAdjacentEdit)
        }
    }

    AutosaveFailureRecovery {
        parent: Overlay.overlay
        editor: window.editor
        hostWindow: window
        profileSwitchPending: window.storageProfileController.busy
    }

    Connections {
        target: window.editor

        function onActiveChanged() {
            if (!window.editor.active)
                window.controller.refreshVisibleLibrary()
        }
    }

    header: MainTitleBar {
        hostWindow: window
        editor: window.editor
        exportController: window.exportController
        settingsDialog: applicationSettingsDialog
        personalProfile: window.personalProfile
        personalProfileDialog: personalProfileDialog
        workspaceIndex: window.workspaceIndex
        reviewWorkspaceIndex: window.reviewWorkspacePage
        precisionWorkspaceIndex: window.precisionWorkspacePage
        mapWorkspaceIndex: window.mapWorkspacePage
        peopleWorkspaceIndex: window.peopleWorkspacePage
        descriptiveTitle: window.descriptiveTitle
        storageProfileLabel: window.storageProfileLabel
        onManageLibrariesRequested: storageProfilesDialog.open()
        canOpenSelectedPhoto: reviewWorkspace.canOpenSelectedPhoto
        historyOpen: historyDrawer.opened
        conversationAvailable: window.photoConversationAvailable
        conversationOpen: window.photoConversationOpen
        onConversationRequested: {
            if (window.photoConversationOpen)
                window.closePhotoConversation()
            else
                window.photoConversationOpen = true
        }
        onReviewRequested: window.showReview()
        onPrecisionRequested: window.showPrecision()
        onMapRequested: window.showMap()
        onPeopleRequested: window.showPeople()
        onExportActivityRequested: exportDialog.open()
        onHistoryRequested: {
            if (historyDrawer.opened) {
                historyDrawer.close()
                return
            }
            const photoId = window.editor.active
                ? window.editor.photoId : reviewWorkspace.selectedPhotoId
            const title = window.editor.active
                ? window.editor.title : reviewWorkspace.selectedTitle
            historyDrawer.present(photoId, title)
        }
    }

    StackLayout {
        anchors.fill: parent
        anchors.rightMargin: conversationDock.active ? conversationDock.width : 0
        currentIndex: window.workspaceIndex

        ReviewWorkspace {
            id: reviewWorkspace
            objectName: "reviewWorkspace"
            shortcutPreferences: window.preferences.shortcuts
            shortcutInputAllowed: window.photoShortcutsAllowed
            adjustmentTransferController: window.adjustmentTransferController
            onCopyPhotoStyleRequested: target => adjustmentTransferBar.openCopySettings(target)
            peopleController: window.peopleAnalysisController
            // Preserve the last person's view while browsing people. Opening
            // another person replaces it; All Photos explicitly leaves the scope.
            onReturnToPeopleRequested: window.showPeople()
            Layout.fillWidth: true
            Layout.fillHeight: true
            controller: window.controller
            justifiedReviewLayout: window.justifiedReviewLayout
            reviewGalleryGrouping: window.reviewGalleryGrouping
            preferences: window.preferences
            mapProviderPreferences: window.mapProviderPreferences
            libraryWebMapController: window.libraryWebMapController
            amapPlaceSearchService: window.amapPlaceSearchService
            personalProfile: window.personalProfile
            semanticSearchController: window.semanticSearchController
            similarReviewController: window.similarReviewController
            reviewClusteringController: window.reviewClusteringController
            smartCategoryController: window.smartCategoryController
            imageUnderstandingController: window.imageUnderstandingController
            // Qt WebView is a native child view on macOS rather than a scene-
            // graph item. It must not remain materialized beneath a QML modal,
            // because the native layer would cover the modal regardless of its
            // QML z-order.
            nativeWebMapAllowed: window.nativeWebMapForegroundAllowed
                && !window.mapNativeSurfaceBlocked
            nativeLocationDialogWebMapAllowed:
                window.nativeLocationDialogWebMapAllowed
            onCompositionRequested: (targets, mode) => compositionDialog.present(targets, mode)
            onExportRequested: targets => exportDialog.present(targets)
            onOpenPrecisionRequested: (photoId, representationId, sourcePath, photoTitle,
                                        previewSource, captureMetadata) => {
                window.openPrecision(photoId, representationId, sourcePath, photoTitle,
                                     previewSource, captureMetadata)
            }
            onChoosePhotoFolderRequested: window.chooseLibraryFolder()
            onOpenLibraryManagementRequested: window.showLibrary()
            onOpenMapProviderSettingsRequested:
                applicationSettingsDialog.present("maps")
        }

        PrecisionWorkspace {
            id: precisionWorkspace
            adjustmentTransferController: window.adjustmentTransferController
            sharedGradeLinkController: window.sharedGradeLinkController
            objectName: "precisionWorkspace"
            shortcutPreferences: window.preferences.shortcuts
            shortcutInputAllowed: window.photoShortcutsAllowed
            Layout.fillWidth: true
            Layout.fillHeight: true
            editor: window.editor
            editNeighborPreheater: window.editNeighborPreheater
            interchangeController: window.editInterchangeController
            lutExportController: window.lutExportController
            editPreviewPresentation: window.editPreviewPresentation
            lutLibrary: window.lutLibrary
            captureMetadata: window.precisionCaptureMetadata
            onOpenLutLibraryRequested: window.openLutManager()
            onOpenOpticsProfileLibraryRequested: window.openOpticsProfileManager()
            onReturnToReviewRequested: window.showReview()
            onAdjacentEditRequested: direction => window.openAdjacentEdit(direction)
        }

        LibraryWorkspace {
            Layout.fillWidth: true
            Layout.fillHeight: true
            controller: window.controller
            onChooseFolderRequested: window.chooseLibraryFolder()
        }

        PeopleWorkspace {
            id: peopleWorkspace
            Layout.fillWidth: true
            Layout.fillHeight: true
            controller: window.peopleAnalysisController
            scope: window.peopleScopeController
            aiPreferences: window.aiPreferences
        }

        LibraryMapWorkspace {
            id: mapWorkspace
            Layout.fillWidth: true
            Layout.fillHeight: true
            libraryContext: reviewWorkspace
            onOpenLibraryManagementRequested: window.showLibrary()
        }
    }

    Loader {
        id: conversationDock
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        width: Math.min(420, Math.round(parent.width * 0.29))
        active: window.photoConversationAvailable && window.photoConversationOpen
        visible: active
        sourceComponent: Component {
            PhotoConversation {
                assistant: window.codexPhotoAssistant
                targets: window.photoConversationTargets()
                hasAlbum: window.controller.libraryAlbumId.length > 0
                onCloseRequested: window.closePhotoConversation()
                onResultAlbumRequested: albumId => {
                    window.showReview()
                    reviewWorkspace.clearSelection()
                    window.controller.clearFilters()
                    window.controller.libraryAlbumId = albumId
                    reviewWorkspace.commitLibraryScopeSelection()
                }
            }
        }
    }

    ReferenceLookDialog {
        id: referenceLookDialog
        controller: window.referenceLookController
    }

    footer: Column {
        width: window.width
        AdjustmentTransferBar {
            id: adjustmentTransferBar
            width: parent.width
            transferController: window.adjustmentTransferController
            referenceLookAvailable: window.referenceLookController !== null
            onReferenceLookRequested: {
                if (window.referenceLookController.open())
                    referenceLookDialog.open()
            }
            editor: window.workspaceIndex === window.precisionWorkspacePage ? window.editor : null
            targets: reviewWorkspace.batchSelectionTargets()
            contextVisible: window.workspaceIndex === window.reviewWorkspacePage
                || window.workspaceIndex === window.precisionWorkspacePage
        }
        SharedGradeLinkPanel {
            width: parent.width
            linkController: window.sharedGradeLinkController
            editor: window.editor
            targets: reviewWorkspace.batchSelectionTargets()
        }
        MainStatusBar {
            width: parent.width
            workspaceIndex: window.workspaceIndex
            reviewWorkspaceIndex: window.reviewWorkspacePage
            precisionWorkspaceIndex: window.precisionWorkspacePage
            mapWorkspaceIndex: window.mapWorkspacePage
            peopleWorkspaceIndex: window.peopleWorkspacePage
            controller: window.controller
            editor: window.editor
            peopleAnalysisController: window.peopleAnalysisController
            semanticSearchController: window.semanticSearchController
            reviewWorkspace: reviewWorkspace
            precisionWorkspace: precisionWorkspace
        }
    }
}
