pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Window

Item {
    id: review
    objectName: "reviewWorkspace"

    property var peopleController: null
    property var adjustmentTransferController: null
    signal copyPhotoStyleRequested(var target)
    signal returnToPeopleRequested()
    required property var controller
    required property var justifiedReviewLayout
    required property var reviewGalleryGrouping
    required property var preferences
    required property var mapProviderPreferences
    required property var libraryWebMapController
    required property var amapPlaceSearchService
    required property var personalProfile
    required property var semanticSearchController
    required property var similarReviewController
    required property var reviewClusteringController
    required property var smartCategoryController
    required property var imageUnderstandingController
    property bool nativeWebMapAllowed: true
    property bool nativeLocationDialogWebMapAllowed: true

    ReviewSelectionState {
        id: selectionState
        controller: review.controller
        focusDetailEnabled: review.galleryPresentation
            === ReviewWorkspace.SinglePhotoFilmstrip
        onPrimaryContextInvalidated: review.precisionOpenStatus = ""
    }

    ReviewComparisonState {
        id: comparisonState
        controller: review.controller
        selection: selectionState
        navigationModel: review.justifiedReviewLayout
    }

    ReviewCullingState {
        id: cullingState
        selection: selectionState
        onResultSelected: comparisonState.exitComparison()
    }

    ReviewDecisionFlow {
        id: decisionFlow
        controller: review.controller
        selection: selectionState
        navigationModel: review.justifiedReviewLayout
        keyboardPreviewReady: review.visible && (review.galleryPresentation !== ReviewWorkspace.SinglePhotoFilmstrip
            || gallerySurface.filmstripPreviewReady)
        onAdvanceRequested: target => review.selectPhoto(target, Qt.NoModifier)
    }
    property alias autoAdvanceDecisions: decisionFlow.autoAdvance
    onVisibleChanged: {
        decisionFlow.cancel()
        if (!visible)
            decisionFlow.discardPreviewDecisions()
    }
    onGalleryPresentationChanged: decisionFlow.discardPreviewDecisions()

    readonly property bool textInputActive: {
        const item = review.Window.window ? review.Window.window.activeFocusItem : null
        return item !== null && typeof item.cursorPosition === "number"
    }
    readonly property bool canUndoDecision: controller.canUndoDecision
        && !locationCompletionActive && !comparison.compareMode && !culling.arenaActive
        && !controller.comparisonBusy && !controller.decisionBusy

    readonly property alias comparison: comparisonState
    property var similarReviewAnchor: null
    property string similarReviewStatus: ""
    readonly property bool canFindSimilarReview:
        selectedPhotoCount === 1 && selectedPhotoId.length > 0
        && selectedRepresentationId.length > 0
        && selectedVisualSource.length > 0
        && !similarReviewController.busy
        && !reviewClusteringController.busy
        && !controller.scanning && !controller.refreshing
        && !controller.busy && !controller.loadingMore
    readonly property bool similarReviewForSelection:
        similarReviewController.hasResults
        && selectedPhotoCount === 1
        && similarReviewController.anchorPhotoId === selectedPhotoId
        && similarReviewController.anchorRepresentationId
            === selectedRepresentationId
    readonly property alias culling: cullingState
    readonly property bool locationBatchDialogVisible:
        locationBatchDialog.visible
    readonly property alias selectedPhotoId: selectionState.selectedPhotoId
    readonly property alias selectedRepresentationId:
        selectionState.selectedRepresentationId
    readonly property alias selectedVisualHandle: selectionState.selectedVisualHandle
    readonly property alias selectedDecisionHeadSequence:
        selectionState.selectedDecisionHeadSequence
    readonly property alias selectedDecisionFlag: selectionState.selectedDecisionFlag
    readonly property alias selectedDecisionRating: selectionState.selectedDecisionRating
    readonly property alias selectedLiked: selectionState.selectedLiked
    readonly property alias selectedColorLabel: selectionState.selectedColorLabel
    readonly property alias selectedTitle: selectionState.selectedTitle
    readonly property alias selectedLocationId: selectionState.selectedLocationId
    readonly property alias selectedPath: selectionState.selectedPath
    readonly property alias selectedSourceAvailable:
        selectionState.selectedSourceAvailable
    readonly property alias selectedIsRemote: selectionState.selectedIsRemote
    readonly property alias selectedRemoteOriginalCached:
        selectionState.selectedRemoteOriginalCached
    readonly property alias selectedRemoteConnectionId:
        selectionState.selectedRemoteConnectionId
    readonly property alias selectedRemotePreviewUnavailableReason:
        selectionState.selectedRemotePreviewUnavailableReason
    readonly property alias selectedRole: selectionState.selectedRole
    readonly property alias selectedVisualSource: selectionState.selectedVisualSource
    readonly property alias selectedVisualAutoTransform:
        selectionState.selectedVisualAutoTransform
    readonly property alias selectedWidth: selectionState.selectedWidth
    readonly property alias selectedHeight: selectionState.selectedHeight

    function remoteLibraryConnectionStatus(connectionId) {
        const identity = String(connectionId || "")
        const connections = controller.remoteLibraries || []
        for (let index = 0; index < connections.length; ++index) {
            if (String(connections[index].id || "") === identity)
                return String(connections[index].statusCode || "")
        }
        return ""
    }

    function remoteLibraryConnectionOffline(connectionId) {
        const status = remoteLibraryConnectionStatus(connectionId)
        return status.length === 0 || status === "offline-ready"
            || status === "sync-failed"
    }
    readonly property alias selectedHasMetadata: selectionState.selectedHasMetadata
    readonly property alias selectedCameraMake: selectionState.selectedCameraMake
    readonly property alias selectedCameraModel: selectionState.selectedCameraModel
    readonly property alias selectedLensMake: selectionState.selectedLensMake
    readonly property alias selectedLensModel: selectionState.selectedLensModel
    readonly property alias selectedCapturedAtUnixSeconds:
        selectionState.selectedCapturedAtUnixSeconds
    readonly property alias selectedHasCoordinates:
        selectionState.selectedHasCoordinates
    readonly property alias selectedLatitude: selectionState.selectedLatitude
    readonly property alias selectedLongitude: selectionState.selectedLongitude
    readonly property alias selectedPlaceName: selectionState.selectedPlaceName
    readonly property alias selectedResolvedPlaceName:
        selectionState.selectedResolvedPlaceName
    readonly property alias selectedIsoSpeed: selectionState.selectedIsoSpeed
    readonly property alias selectedExposureTimeSeconds:
        selectionState.selectedExposureTimeSeconds
    readonly property alias selectedApertureFNumber:
        selectionState.selectedApertureFNumber
    readonly property alias selectedFocalLengthMm: selectionState.selectedFocalLengthMm
    readonly property alias selectedFocalLength35mm:
        selectionState.selectedFocalLength35mm
    readonly property alias selectedRawWidth: selectionState.selectedRawWidth
    readonly property alias selectedRawHeight: selectionState.selectedRawHeight
    readonly property alias selectedSensorBits: selectionState.selectedSensorBits
    readonly property alias selectedCfaPattern: selectionState.selectedCfaPattern
    readonly property alias selectedDngVersion: selectionState.selectedDngVersion
    readonly property alias selectedHasFocusObservation:
        selectionState.selectedHasFocusObservation
    readonly property alias selectedFocusObservationSchemaVersion:
        selectionState.selectedFocusObservationSchemaVersion
    readonly property alias selectedFocusObservationSource:
        selectionState.selectedFocusObservationSource
    readonly property alias selectedFocusObservationCenterX:
        selectionState.selectedFocusObservationCenterX
    readonly property alias selectedFocusObservationCenterY:
        selectionState.selectedFocusObservationCenterY
    readonly property alias selectedFocusObservationWidth:
        selectionState.selectedFocusObservationWidth
    readonly property alias selectedFocusObservationHeight:
        selectionState.selectedFocusObservationHeight
    readonly property alias selectedFocusObservationConfirmed:
        selectionState.selectedFocusObservationConfirmed
    readonly property alias selectedFocusObservationConfidence:
        selectionState.selectedFocusObservationConfidence
    readonly property alias selectedHasTechnicalObservation:
        selectionState.selectedHasTechnicalObservation
    readonly property alias selectedTechnicalInputWidth:
        selectionState.selectedTechnicalInputWidth
    readonly property alias selectedTechnicalInputHeight:
        selectionState.selectedTechnicalInputHeight
    readonly property alias selectedTechnicalPreprocessingVersion:
        selectionState.selectedTechnicalPreprocessingVersion
    readonly property alias selectedTechnicalImplementationVersion:
        selectionState.selectedTechnicalImplementationVersion
    readonly property alias selectedMeanLuma: selectionState.selectedMeanLuma
    readonly property alias selectedP01Luma: selectionState.selectedP01Luma
    readonly property alias selectedP50Luma: selectionState.selectedP50Luma
    readonly property alias selectedP99Luma: selectionState.selectedP99Luma
    readonly property alias selectedNearBlackFraction:
        selectionState.selectedNearBlackFraction
    readonly property alias selectedNearWhiteFraction:
        selectionState.selectedNearWhiteFraction
    readonly property alias selectedLaplacianVariance:
        selectionState.selectedLaplacianVariance
    readonly property alias selectedEdgeEnergy: selectionState.selectedEdgeEnergy
    readonly property alias selectedPhotoCount: selectionState.selectedPhotoCount
    // The grid stays the broad library browser. The single presentation is a
    // deliberately focused culling surface that still consumes the same
    // filtered catalogue model.
    enum GalleryPresentation {
        JustifiedGrid,
        SinglePhotoFilmstrip
    }
    property int galleryPresentation: ReviewWorkspace.JustifiedGrid
    property bool locationCompletionActive: false
    property string precisionOpenStatus: ""

    // The controller also notifies refreshing during streaming page work.
    // Reconcile on the settled transition and on actual projection changes.
    readonly property bool libraryProjectionRefreshing: controller.refreshing
    onLibraryProjectionRefreshingChanged: {
        if (!libraryProjectionRefreshing)
            Qt.callLater(selectionState.reconcileSelection)
    }

    readonly property bool selectedPhotoLoaded: selectedPhotoId.length > 0
        && controller.filteredItemCount > 0
        && controller.model.indexOfPhoto(selectedPhotoId, selectedRepresentationId) >= 0
    readonly property string selectionOutsideLoadedRangeMessage: selectedPhotoId.length > 0
        && !selectedPhotoLoaded && controller.hasMore && !controller.refreshing
        ? qsTr("Selection is outside the loaded photos.") : ""
    readonly property bool admitsDecision: selectedPhotoLoaded
        && selectedPhotoCount === 1
        && !locationCompletionActive
        && !comparison.compareMode
        && !culling.arenaActive
        && !controller.comparisonBusy
    readonly property bool canMutateDecision: admitsDecision && !controller.decisionBusy
    readonly property bool canQueueKeyboardDecision: admitsDecision
        && !textInputActive && decisionFlow.canQueueKeyboardDecision
    // Editing consumes the immutable source identity, not the Library query or
    // generated thumbnail. A row already published by an in-flight import is
    // therefore admissible; EditController owns any later open serialization.
    readonly property bool canOpenSelectedPhoto: selectedPhotoId.length > 0
        && selectedRepresentationId.length > 0
        && (selectedIsRemote || selectedPath.length > 0)
        && !locationCompletionActive
        && !comparison.compareMode && !culling.arenaActive
        && !controller.remoteLibraryMaterializing
    readonly property var currentLibraryAlbum: {
        const albums = controller.libraryAlbums
        const selectedId = String(controller.libraryAlbumId)
        for (let index = 0; index < albums.length; ++index) {
            if (String(albums[index].id) === selectedId)
                return albums[index]
        }
        return null
    }
    readonly property string currentLibraryAlbumName:
        currentLibraryAlbum === null ? "" : String(currentLibraryAlbum.name)
    readonly property bool currentLibraryAlbumIsManual:
        currentLibraryAlbum !== null
            && String(currentLibraryAlbum.kind) === "manual"
    readonly property bool hasLibraryFacetFilter:
        controller.filterCaptureMonth.length > 0
        || controller.filterChineseLunarMonth > 0
        || controller.filterChineseLunarDay > 0
        || controller.filterChineseLunarMonthType !== "all"
        || controller.filterCameraKey.length > 0
        || controller.filterLensKey.length > 0
        || controller.filterCountryKey.length > 0
        || controller.filterLocalityKey.length > 0
        || controller.travelFilterEnabled
        || controller.dailyFilterEnabled
    readonly property bool hasLibraryKeywordFilter:
        controller.filterKeywordIdsAll.length > 0
        || controller.filterExcludedKeywordIdsAny.length > 0
    readonly property bool hasActiveLibraryFilter:
        String(controller.personFilterId || "").length > 0 ||
        controller.filterRecentImports === true ||
        controller.filterHideOfflineUncached === true
        || controller.filterOnlyEditable === true
        || controller.filterFlag !== "all"
        || controller.filterMinimumRating > 0
        || controller.filterColorLabel !== "all"
        || controller.filterEditState !== "all"
        || controller.filterLiked !== "all"
        || controller.filterExcludedFlag !== "all"
        || controller.filterExcludedColorLabel !== "all"
        || hasLibraryFacetFilter
        || hasLibraryKeywordFilter
        || semanticSearchController.hasResults
        || smartCategoryController.selectedCategoryId.length > 0
    readonly property string currentLibraryScopeName: {
        if (String(controller.personFilterId || "").length > 0)
            return String(controller.personFilterName || "")
        if (currentLibraryAlbumName.length > 0)
            return currentLibraryAlbumName
        if (isDailyCollectionActive())
            return qsTr("Daily")
        if (controller.travelFilterEnabled) {
            const countryKey = String(controller.filterCountryKey)
            const localityKey = String(controller.filterLocalityKey)
            const groups = controller.travelGroups
            for (let groupIndex = 0; groupIndex < groups.length; ++groupIndex) {
                const group = groups[groupIndex]
                if (String(group.key) !== countryKey)
                    continue
                if (localityKey.length === 0)
                    return String(group.label)
                const destinations = group.destinations || []
                for (let destinationIndex = 0;
                     destinationIndex < destinations.length;
                     ++destinationIndex) {
                    const destination = destinations[destinationIndex]
                    if (String(destination.key) === localityKey)
                        return String(destination.label)
                }
            }
            return qsTr("Travel")
        }
        if (smartCategoryController.reviewingUncertain)
            return qsTr("Review uncertain")
        const selectedCategoryId = String(
            smartCategoryController.selectedCategoryId)
        if (selectedCategoryId.length > 0) {
            const categories = smartCategoryController.categories
            for (let index = 0; index < categories.length; ++index) {
                if (String(categories[index].id) === selectedCategoryId)
                    return String(categories[index].name)
            }
        }
        if (isSystemCollectionActive("liked"))
            return qsTr("Liked")
        if (isSystemCollectionActive("recent-imports"))
            return qsTr("Recent Imports")
        if (isSystemCollectionActive("five-star"))
            return qsTr("5 Stars")
        if (semanticSearchController.hasResults)
            return qsTr("Search Results")
        if (hasActiveLibraryFilter)
            return qsTr("Filtered Photos")
        return qsTr("All Photos")
    }
    readonly property var manualLibraryAlbums: {
        const albums = controller.libraryAlbums
        const manualAlbums = []
        for (let index = 0; index < albums.length; ++index) {
            if (String(albums[index].kind) === "manual")
                manualAlbums.push(albums[index])
        }
        return manualAlbums
    }
    signal openPrecisionRequested(string photoId, string representationId,
                                  string sourcePath, string photoTitle,
                                  string previewSource, var captureMetadata)
    signal choosePhotoFolderRequested()
    signal openLibraryManagementRequested()
    signal openMapProviderSettingsRequested()
    signal libraryScopeCommitted()
    signal exportRequested(var targets)
    signal compositionRequested(var targets, string mode)
    property string pendingCompositionMode: ""
    readonly property bool canChoosePhotoFolder: !controller.scanning
        && !controller.refreshing && !controller.busy && !controller.loadingMore
        && !controller.comparisonBusy && !controller.decisionBusy

    ReviewMetadataPresentation {
        id: metadataPresentation
        workspace: review
    }

    MetadataWindow {
        id: metadataWindow
        transientParent: review.Window.window
        preferences: review.preferences
        controller: review.controller
        photoTitle: review.selectedTitle
        photoId: review.selectedPhotoId
        selectionTargets: review.batchSelectionTargets()
        sourcePath: review.selectedPath
        hasMetadata: review.selectedHasMetadata
        metadataPending: review.controller.photoInspectionBusy
        metadataFailed: review.controller.photoInspectionFailed
        fieldPresentation: metadataPresentation
        onRetryRequested: review.controller.retryPhotoInspection()
    }

    LibraryLocationBatchDialog {
        id: locationBatchDialog
        transientParent: review.Window.window
        controller: review.controller
        mapController: review.libraryWebMapController
        placeSearchService: review.amapPlaceSearchService
        nativeWebMapAllowed: review.nativeLocationDialogWebMapAllowed
        onConfigureMapRequested: review.openMapProviderSettingsRequested()
    }

    LibraryAlbumDialogs {
        id: albumDialogs
        anchors.fill: parent
        controller: review.controller
        hasActiveLibraryFilter: review.hasActiveLibraryFilter
        manualAlbums: review.manualLibraryAlbums
    }

    LibraryKeywordPopup {
        id: keywordPopup
        workspace: review
    }

    ReviewSharedGradePicker {
        id: sharedGradePicker
        workspace: review
    }

    LibraryMissingPhotoDialogs {
        id: missingPhotoDialogs
        anchors.fill: parent
        controller: review.controller
    }

    readonly property color panel: Theme.panel
    readonly property color panelRaised: Theme.panelRaised
    readonly property color border: Theme.border
    readonly property color textPrimary: Theme.textPrimary
    readonly property color textSecondary: Theme.textSecondary
    readonly property color textMuted: Theme.textMuted
    readonly property color accent: Theme.accent

    Component.onCompleted: {
        justifiedReviewLayout.targetRowHeight = preferences.libraryThumbnailScale
    }

    function selectionKey(photoId, representationId) {
        return selectionState.selectionKey(photoId, representationId)
    }

    function isPhotoSelected(photoId, representationId) {
        return selectionState.isPhotoSelected(photoId, representationId)
    }

    function batchSelectionTargets() {
        return selectionState.batchSelectionTargets()
    }

    function snapshotForCard(card) {
        return selectionState.snapshotForCard(card)
    }

    function selectedVisualSnapshot() {
        return selectionState.selectedSnapshot()
    }

    function refreshSelectedVisualDuringImport() {
        if (!visible || !controller.scanning || selectedPhotoId.length === 0)
            return
        // Import can update a selected placeholder before the query is settled.
        selectionState.refreshPrimaryVisual(justifiedReviewLayout.navigationTarget(
            selectedPhotoId, selectedRepresentationId, 0, 0))
    }

    function compareSelectedPhotos() {
        if (selectedPhotoCount < 2 || comparison.compareMode
                || culling.arenaActive)
            return false
        return comparison.startGroupComparison(selectionState.selectedVisualSnapshots(true))
    }

    function findSimilarReview() {
        if (!canFindSimilarReview)
            return
        similarReviewStatus = ""
        reviewClusteringController.clear()
        similarReviewAnchor = comparison.normalizedSnapshot(
            selectionState.selectedSnapshot())
        similarReviewController.findSimilar(
            selectedPhotoId, selectedRepresentationId)
    }

    function openSimilarComparison() {
        if (!similarReviewController.hasResults)
            return false
        const matches = similarReviewController.matches
        const snapshots = []
        for (let index = 0; index < matches.length; ++index) {
            const match = matches[index]
            const photoId = String(match.photoId || "")
            const representationId = String(match.representationId || "")
            let snapshot = justifiedReviewLayout.navigationTarget(
                photoId, representationId, 0, 0)
            if (!snapshot || String(snapshot.photoId || "") !== photoId
                    || String(snapshot.representationId || "") !== representationId) {
                if (similarReviewAnchor !== null
                        && String(similarReviewAnchor.photoId) === photoId
                        && String(similarReviewAnchor.representationId)
                            === representationId)
                    snapshot = similarReviewAnchor
                else
                    continue
            }
            snapshots.push(snapshot)
        }
        const opened = comparison.startGroupComparison(snapshots)
        similarReviewStatus = opened ? ""
            : qsTr("Similar candidates are not loaded in this view. Adjust filters or load more photos.")
        return opened
    }

    function clearSimilarReview() {
        similarReviewController.clearSessionResults()
        similarReviewAnchor = null
        similarReviewStatus = ""
    }

    function startReviewClustering(scope) {
        if (similarReviewController.busy || reviewClusteringController.busy)
            return false
        clearSimilarReview()
        if (scope === "selection")
            return reviewClusteringController.startSelected(batchSelectionTargets())
        if (scope === "album" && currentLibraryAlbumIsManual)
            return reviewClusteringController.startAlbum(String(controller.libraryAlbumId))
        if (scope === "album")
            return false
        return reviewClusteringController.startView(controller.model)
    }

    function openReviewClusterComparison(sectionKey) {
        const index = Number(String(sectionKey).replace("similar-review-cluster-", ""))
        const groups = reviewClusteringController.groups
        if (!Number.isInteger(index) || index < 0 || index >= groups.length)
            return false
        const keys = groups[index].representationKeys
        const snapshots = []
        for (let keyIndex = 0; keyIndex < keys.length; ++keyIndex) {
            const parts = String(keys[keyIndex]).split("\u001f")
            if (parts.length !== 2)
                continue
            const snapshot = justifiedReviewLayout.navigationTarget(
                parts[0], parts[1], 0, 0)
            if (snapshot && String(snapshot.photoId) === parts[0]
                    && String(snapshot.representationId) === parts[1])
                snapshots.push(snapshot)
        }
        const opened = comparison.startGroupComparison(snapshots)
        similarReviewStatus = opened ? ""
            : qsTr("Load the rest of this album to compare its candidate group.")
        return opened
    }

    Connections {
        target: review.similarReviewController
        function onResultsChanged() {
            if (!review.similarReviewController.hasResults
                    && !review.similarReviewController.busy) {
                review.similarReviewAnchor = null
                review.similarReviewStatus = ""
                return
            }
            if (review.similarReviewController.hasResults
                    && review.similarReviewController.shownResultCount > 1)
                Qt.callLater(() => review.openSimilarComparison())
        }
    }

    function toggleSelectedCandidate() {
        return cullingState.toggleSelectedCandidate()
    }

    function selectionContainsRemote() {
        const targets = batchSelectionTargets()
        for (let index = 0; index < targets.length; ++index) {
            if (Boolean(targets[index].isRemote))
                return true
        }
        return false
    }

    function requestComposition(mode) {
        if (controller.remoteLibraryBusy || pendingCompositionMode.length > 0) return
        const targets = batchSelectionTargets()
        if (targets.length < 2 || targets.length > 12) return
        pendingCompositionMode = mode
        if (!requestExport(targets)) pendingCompositionMode = ""
    }
    function completePreparedTargets(targets) {
        const mode = pendingCompositionMode
        pendingCompositionMode = ""
        if (mode.length > 0) compositionRequested(targets, mode)
        else exportRequested(targets)
    }
    function requestExport(targets) {
        const requestedTargets = targets || batchSelectionTargets()
        let hasRemote = false
        let needsDownload = false
        for (let index = 0; index < requestedTargets.length; ++index) {
            if (Boolean(requestedTargets[index].isRemote)) {
                hasRemote = true
                if (!Boolean(requestedTargets[index].remoteOriginalCached))
                    needsDownload = true
            }
        }
        if (!hasRemote) {
            completePreparedTargets(requestedTargets)
            return true
        }
        precisionOpenStatus = needsDownload
            ? qsTr("Downloading the original from the remote Library…")
            : qsTr("Preparing the cached original…")
        if (controller.prepareRemoteExport(requestedTargets))
            return true
        const failure = remoteOpenFailureMessage(controller.remoteLibraryStatusCode)
        if (failure.length > 0)
            precisionOpenStatus = failure
        return false
    }

    // `revisionId` is UUIDv7-based, so descending lexical order gives a
    // stable "recently published or revised" quick list today. A later
    // catalog usage counter can refine this list by frequency without
    // changing the menu's top-ten + More contract.
    function sharedNodeQuickList() {
        const nodes = controller.sharedGradeNodes.slice()
        nodes.sort((left, right) => String(right.revisionId).localeCompare(
            String(left.revisionId)))
        return nodes.slice(0, 10)
    }

    function hasMoreSharedNodes() {
        return controller.sharedGradeNodes.length > 10
    }

    function openSharedNodePicker(x, y) {
        sharedGradePicker.presentAt(x, y)
    }

    function addTargetsToManualAlbum(targets) {
        albumDialogs.openMembership(targets)
    }

    function openKeywordPanel() {
        keywordPopup.present()
    }

    function openLocationBatch() {
        const targets = batchSelectionTargets()
        if (targets.length === 0 || controller.libraryMetadataBusy)
            return false
        return locationBatchDialog.present(
            targets,
            selectedHasCoordinates,
            selectedLatitude,
            selectedLongitude,
            selectedResolvedPlaceName.length > 0
                ? selectedResolvedPlaceName : selectedPlaceName)
    }

    function openLocationBatchForTargets(targets, hasCoordinate,
                                         latitude, longitude, placeName,
                                         sourceLabel) {
        if (!targets || targets.length === 0 || controller.libraryMetadataBusy)
            return false
        return locationBatchDialog.presentWithSource(
                    targets, hasCoordinate, latitude, longitude, placeName,
                    sourceLabel)
    }

    function openLocationCompletion() {
        if (comparison.compareMode || culling.arenaActive)
            return false
        galleryPresentation = ReviewWorkspace.JustifiedGrid
        locationCompletionActive = true
        return locationCompletionGallery.present()
    }

    function relinkUnavailablePhoto(photoId, locationId, title, sourcePath) {
        missingPhotoDialogs.relink(photoId, locationId, title, sourcePath)
    }

    function removeUnavailablePhoto(photoId, title, sourcePath) {
        missingPhotoDialogs.confirmRemoval(photoId, title, sourcePath)
    }

    function updatePrimaryPhoto(card) {
        selectionState.updatePrimaryPhoto(card)
    }

    function selectPhoto(card, modifiers) {
        selectionState.selectPhoto(card, modifiers)
    }

    function selectAdjacentPhoto(card) {
        selectionState.selectAdjacentPhoto(card)
    }

    function focusGallery() {
        gallerySurface.forceGalleryFocus()
    }

    function selectMapPhoto(cluster) {
        selectionState.selectPhoto({
            "photoId": String(cluster.photoId || ""),
            "representationId": String(cluster.representationId || ""),
            "locationId": String(cluster.locationId || ""),
            "sourcePath": String(cluster.sourcePath || ""),
            "sourceAvailable": true,
            "title": String(cluster.title || ""),
            "visualHandle": "",
            "decisionHeadSequence": 0,
            "decisionFlag": "unflagged",
            "decisionRating": 0,
            "liked": false,
            "colorLabel": "none",
            "visualRole": "",
            "visualSource": "",
            "visualWidth": 0,
            "visualHeight": 0
        }, 0)
    }

    function clearPrimaryPhoto() {
        selectionState.clearPrimaryPhoto()
    }

    function applySystemCollection(kind) {
        controller.clearFilters()
        if (kind === "recent-imports")
            controller.filterRecentImports = true
        else if (kind === "liked")
            controller.filterLiked = "liked"
        else if (kind === "five-star")
            controller.filterMinimumRating = 5
        commitLibraryScopeSelection()
    }

    function isSystemCollectionActive(kind) {
        if (controller.libraryAlbumId.length > 0)
            return false
        if (kind === "all")
            return !hasActiveLibraryFilter
        if (kind === "recent-imports")
            return controller.filterRecentImports
                && String(controller.personFilterId || "").length === 0
                && !controller.filterHideOfflineUncached
                && !controller.filterOnlyEditable
                && controller.filterLiked === "all"
                && controller.filterMinimumRating === 0
                && controller.filterFlag === "all"
                && controller.filterColorLabel === "all"
                && controller.filterEditState === "all"
                && controller.filterExcludedFlag === "all"
                && controller.filterExcludedColorLabel === "all"
                && !hasLibraryFacetFilter
                && !hasLibraryKeywordFilter
                && !semanticSearchController.hasResults
                && smartCategoryController.selectedCategoryId.length === 0
        if (controller.filterRecentImports)
            return false
        if (kind === "liked")
            return controller.filterLiked === "liked"
                && controller.filterMinimumRating === 0
                && controller.filterFlag === "all"
                && controller.filterColorLabel === "all"
                && controller.filterEditState === "all"
                && !hasLibraryFacetFilter
        if (kind === "five-star")
            return controller.filterMinimumRating === 5
                && controller.filterLiked === "all"
                && controller.filterFlag === "all"
                && controller.filterColorLabel === "all"
                && controller.filterEditState === "all"
                && !hasLibraryFacetFilter
        return false
    }

    function applyTravelCollection(countryKey, localityKey) {
        if (!personalProfile.hasLivingPlaces)
            return
        controller.clearFilters()
        controller.travelFilterEnabled = true
        if (String(countryKey).length > 0)
            controller.filterCountryKey = String(countryKey)
        if (String(localityKey).length > 0)
            controller.filterLocalityKey = String(localityKey)
    }

    function applyDailyCollection() {
        if (!personalProfile.hasLivingPlaces)
            return
        controller.clearFilters()
        controller.dailyFilterEnabled = true
        commitLibraryScopeSelection()
    }

    function commitLibraryScopeSelection() {
        libraryScopeCommitted()
    }

    function isTravelCollectionActive(countryKey, localityKey) {
        if (!personalProfile.hasLivingPlaces || controller.libraryAlbumId.length > 0)
            return false
        return controller.travelFilterEnabled
            && controller.filterCountryKey === String(countryKey)
            && controller.filterLocalityKey === String(localityKey)
            && controller.filterCaptureMonth.length === 0
            && controller.filterChineseLunarMonth === 0
            && controller.filterChineseLunarDay === 0
            && controller.filterChineseLunarMonthType === "all"
            && controller.filterCameraKey.length === 0
            && controller.filterLensKey.length === 0
            && controller.filterFlag === "all"
            && controller.filterMinimumRating === 0
            && controller.filterColorLabel === "all"
            && controller.filterEditState === "all"
            && controller.filterLiked === "all"
            && controller.filterExcludedFlag === "all"
            && controller.filterExcludedColorLabel === "all"
            && controller.filterKeywordIdsAll.length === 0
            && controller.filterExcludedKeywordIdsAny.length === 0
    }

    function isDailyCollectionActive() {
        if (!personalProfile.hasLivingPlaces || controller.libraryAlbumId.length > 0)
            return false
        return controller.dailyFilterEnabled
            && controller.filterCaptureMonth.length === 0
            && controller.filterChineseLunarMonth === 0
            && controller.filterChineseLunarDay === 0
            && controller.filterChineseLunarMonthType === "all"
            && controller.filterCameraKey.length === 0
            && controller.filterLensKey.length === 0
            && controller.filterCountryKey.length === 0
            && controller.filterLocalityKey.length === 0
            && controller.filterFlag === "all"
            && controller.filterMinimumRating === 0
            && controller.filterColorLabel === "all"
            && controller.filterEditState === "all"
            && controller.filterLiked === "all"
            && controller.filterExcludedFlag === "all"
            && controller.filterExcludedColorLabel === "all"
            && controller.filterKeywordIdsAll.length === 0
            && controller.filterExcludedKeywordIdsAny.length === 0
    }

    function clearSelection() {
        selectionState.clearSelection()
    }

    function openSelectedPhoto() {
        if (!canOpenSelectedPhoto)
            return
        if (selectedIsRemote) {
            precisionOpenStatus = selectedRemoteOriginalCached
                ? qsTr("Preparing the cached original…")
                : qsTr("Downloading the original from the remote Library…")
            controller.materializeRemotePhoto(selectedPhotoId)
            return
        }
        if (!controller.confirmLocalSourceAvailable(
                selectedPhotoId, selectedLocationId, selectedPath)) {
            precisionOpenStatus = qsTr("Original file not found. Relink its folder or remove it from the Library.")
            missingPhotoDialogs.presentMissing(
                selectedPhotoId, selectedLocationId, selectedTitle, selectedPath)
            return
        }
        openPrecisionRequested(selectedPhotoId, selectedRepresentationId,
                               selectedPath, selectedTitle, selectedVisualSource,
                               selectedCaptureMetadata())
    }

    function selectedCaptureMetadata() {
        return {
            "representationId": selectedRepresentationId,
            "pending": controller.scanning || controller.refreshing,
            "available": selectedHasMetadata,
            "cameraMake": selectedCameraMake,
            "cameraModel": selectedCameraModel,
            "lensMake": selectedLensMake,
            "lensModel": selectedLensModel,
            "isoSpeed": selectedIsoSpeed,
            "exposureTimeSeconds": selectedExposureTimeSeconds,
            "apertureFNumber": selectedApertureFNumber,
            "focalLengthMm": selectedFocalLengthMm,
            "hasFocusObservation": selectedHasFocusObservation,
            "focusObservationSchemaVersion": selectedFocusObservationSchemaVersion,
            "focusObservationSource": selectedFocusObservationSource,
            "focusObservationCenterX": selectedFocusObservationCenterX,
            "focusObservationCenterY": selectedFocusObservationCenterY,
            "focusObservationWidth": selectedFocusObservationWidth,
            "focusObservationHeight": selectedFocusObservationHeight,
            "focusObservationConfirmed": selectedFocusObservationConfirmed,
            "focusObservationConfidence": selectedFocusObservationConfidence
        }
    }

    function reportPrecisionOpenFailure(message) {
        precisionOpenStatus = String(message)
    }

    function remoteOpenFailureMessage(statusCode) {
        switch (String(statusCode)) {
        case "connection-required":
        case "token-required":
            return qsTr("Connect to the remote Library in Settings, then try again.")
        case "remote-original-unavailable":
            return qsTr("The remote server does not currently allow this RAW to be downloaded.")
        case "remote-server-offline":
            return qsTr("The remote server is offline and this original is not cached locally.")
        case "remote-photo-unavailable":
            return qsTr("This remote photo is no longer available in the local mirror.")
        case "materialize-failed":
            return qsTr("The remote RAW could not be downloaded. Check the server connection and try again.")
        default:
            return ""
        }
    }

    function setSelectedFlag(flag) {
        if (canMutateDecision)
            decisionFlow.setFlag(flag)
    }

    function setSelectedRating(rating) {
        if (canMutateDecision)
            decisionFlow.setRating(rating)
    }

    function undoDecision() {
        decisionFlow.cancel()
        if (canUndoDecision)
            controller.undoLastDecision()
    }

    Connections {
        target: review.justifiedReviewLayout
        enabled: review.visible && review.controller.scanning && review.selectedPhotoId.length > 0
        function onDataChanged() { Qt.callLater(review.refreshSelectedVisualDuringImport) }
        function onModelReset() { Qt.callLater(review.refreshSelectedVisualDuringImport) }
        function onRowsInserted() { Qt.callLater(review.refreshSelectedVisualDuringImport) }
    }

    Connections {
        target: review.controller
        function onFiltersChanged() {
            Qt.callLater(selectionState.reconcileSelection)
        }
        function onHasMoreChanged() {
            if (!review.controller.hasMore)
                Qt.callLater(selectionState.reconcileSelection)
        }
        function onItemCountChanged() {
            if (review.controller.itemCount === 0)
                review.clearSelection()
        }
        function onDecisionChanged(photoId, headSequence, flag, rating) {
            selectionState.applyDecisionChanged(photoId, headSequence, flag, rating)
            comparisonState.applyDecision(photoId, flag, rating)
        }
        function onColorLabelChanged(photoId, colorLabel) {
            selectionState.applyColorLabelChanged(photoId, colorLabel)
        }
        function onLikedChanged(photoId, liked) {
            selectionState.applyLikedChanged(photoId, liked)
        }
        function onSourceAvailabilityChanged(photoId, available) {
            selectionState.applySourceAvailabilityChanged(photoId, available)
        }
        function onRemotePhotoReady(photoId, representationId, sourcePath, title,
                                    captureMetadata) {
            review.precisionOpenStatus = ""
            review.openPrecisionRequested(
                photoId, representationId, sourcePath, title, "", captureMetadata)
        }
        function onRemoteInspectionChanged(photoId, inspection) {
            selectionState.applyRemoteInspectionChanged(photoId, inspection)
        }
        function onRemoteExportReady(targets) {
            review.precisionOpenStatus = ""
            review.completePreparedTargets(targets)
        }
        function onRemoteExportPreparationFailed(statusCode) {
            review.pendingCompositionMode = ""
            const failure = review.remoteOpenFailureMessage(statusCode)
            review.precisionOpenStatus = failure.length > 0 ? failure
                : review.controller.remoteLibraryDiagnosticText
        }
        function onRemoteLibraryChanged() {
            if (review.controller.remoteLibraryMaterializing)
                return
            const failure = review.remoteOpenFailureMessage(
                review.controller.remoteLibraryStatusCode)
            if (failure.length > 0)
                review.precisionOpenStatus = failure
        }
    }

    Shortcut {
        sequences: [StandardKey.Undo]
        enabled: review.visible && review.canUndoDecision && !review.textInputActive
        onActivated: review.undoDecision()
    }

    Shortcut {
        sequence: "Escape"
        enabled: review.visible && review.comparison.compareMode
            && !review.controller.comparisonBusy && !review.culling.arenaActive
        onActivated: review.comparison.exitComparison()
    }

    Shortcut {
        sequence: "C"
        enabled: review.visible && !review.textInputActive && review.selectedPhotoCount >= 2
            && !review.comparison.compareMode && !review.culling.arenaActive
        onActivated: review.compareSelectedPhotos()
    }

    Shortcut {
        sequence: "P"
        enabled: review.visible && review.canQueueKeyboardDecision
        onActivated: decisionFlow.submitKeyboardFlag("picked")
    }

    Shortcut {
        sequence: "U"
        enabled: review.visible && review.canQueueKeyboardDecision
        onActivated: decisionFlow.submitKeyboardFlag("unflagged")
    }

    Shortcut {
        sequence: "X"
        enabled: review.visible && review.canQueueKeyboardDecision
        onActivated: decisionFlow.submitKeyboardFlag("rejected")
    }

    Shortcut {
        sequence: "0"
        enabled: review.visible && review.canQueueKeyboardDecision
        onActivated: decisionFlow.submitKeyboardRating(0)
    }

    Shortcut {
        sequence: "1"
        enabled: review.visible && review.canQueueKeyboardDecision
        onActivated: decisionFlow.submitKeyboardRating(1)
    }

    Shortcut {
        sequence: "2"
        enabled: review.visible && review.canQueueKeyboardDecision
        onActivated: decisionFlow.submitKeyboardRating(2)
    }

    Shortcut {
        sequence: "3"
        enabled: review.visible && review.canQueueKeyboardDecision
        onActivated: decisionFlow.submitKeyboardRating(3)
    }

    Shortcut {
        sequence: "4"
        enabled: review.visible && review.canQueueKeyboardDecision
        onActivated: decisionFlow.submitKeyboardRating(4)
    }

    Shortcut {
        sequence: "5"
        enabled: review.visible && review.canQueueKeyboardDecision
        onActivated: decisionFlow.submitKeyboardRating(5)
    }

    ReviewPersonBar {
        id: personBar
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        visible: String(review.controller.personFilterId || "").length > 0
        height: visible ? implicitHeight : 0
        workspace: review
        onBackRequested: review.returnToPeopleRequested()
    }

    RowLayout {
        anchors.top: personBar.bottom
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        spacing: 0

        ReviewLibrarySidebar {
            id: librarySidebar
            objectName: "reviewLibrarySidebar"
            Layout.preferredWidth: 210
            workspace: review
            albumDialogs: albumDialogs
        }

        ReviewGallerySurface {
            id: gallerySurface
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: !review.locationCompletionActive
            workspace: review
            onOpenLibraryManagementRequested:
                review.openLibraryManagementRequested()
            onOpenMetadataRequested: metadataWindow.present()
            onSharedGradeRequested: anchorItem =>
                sharedGradePicker.presentFrom(anchorItem)
            onExportRequested: targets => review.requestExport(targets)
        }

        LibraryLocationCompletionGallery {
            id: locationCompletionGallery
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: review.locationCompletionActive
            workspace: review
            onCloseRequested: review.locationCompletionActive = false
        }

        ReviewPhotoInspector {
            visible: !review.locationCompletionActive
                && !review.comparison.compareMode
            Layout.preferredWidth: visible ? 278 : 0
            review: review
            metadataPresentation: metadataPresentation
            onOpenMetadataRequested: metadataWindow.present()
        }
    }
}
