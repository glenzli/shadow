pragma ComponentBehavior: Bound
pragma Translator: "ReviewWorkspace"

import QtQuick

QtObject {
    id: selection

    required property var controller
    property bool focusDetailEnabled: false

    property var selectedPhotoTargets: ({})
    // The anchor is an identity rather than a delegate index. Review delegates
    // are virtualized, while a Shift range can span photos that are off screen.
    property string selectionAnchorPhotoId: ""
    property string selectionAnchorRepresentationId: ""

    // The primary selection is a value snapshot. Never retain the virtualized
    // ReviewPhotoCard that supplied these values.
    property string selectedPhotoId: ""
    property string selectedRepresentationId: ""
    property string selectedVisualHandle: ""
    property var selectedDecisionHeadSequence: 0
    property string selectedDecisionFlag: "unflagged"
    property int selectedDecisionRating: 0
    property bool selectedLiked: false
    property string selectedColorLabel: "none"
    property string selectedTitle: ""
    property string selectedLocationId: ""
    property string selectedPath: ""
    property bool selectedSourceAvailable: true
    property bool selectedIsRemote: false
    property bool selectedRemoteOriginalCached: false
    property string selectedRemoteConnectionId: ""
    property string selectedRemotePreviewUnavailableReason: ""
    property var selectedRemoteInspection: ({})
    property string selectedRole: ""
    property string selectedVisualSource: ""
    property bool selectedVisualAutoTransform: false
    property int selectedWidth: 0
    property int selectedHeight: 0
    // Detailed inspection is selected by exact identity and survives delegate
    // recycling. A late response for another representation is invisible even
    // if a backend regression were to publish it.
    readonly property var selectedInspection: {
        if (selectedIsRemote)
            return selectedRemoteInspection
        const value = controller.photoInspection
        if (!value || !Boolean(value.available)
                || String(value.photoId || "") !== selectedPhotoId
                || String(value.representationId || "")
                    !== selectedRepresentationId)
            return ({})
        return value
    }
    readonly property bool selectedHasMetadata:
        Boolean(selectedInspection.hasMetadata)
    readonly property string selectedCameraMake:
        String(selectedInspection.cameraMake || "")
    readonly property string selectedCameraModel:
        String(selectedInspection.cameraModel || "")
    readonly property string selectedLensMake:
        String(selectedInspection.lensMake || "")
    readonly property string selectedLensModel:
        String(selectedInspection.lensModel || "")
    readonly property var selectedCapturedAtUnixSeconds:
        selectedInspection.capturedAtUnixSeconds || 0
    readonly property bool selectedHasCoordinates:
        Boolean(selectedInspection.hasCoordinates)
    readonly property real selectedLatitude:
        Number(selectedInspection.latitude || 0)
    readonly property real selectedLongitude:
        Number(selectedInspection.longitude || 0)
    readonly property string selectedPlaceName:
        String(selectedInspection.placeName || "")
    readonly property string selectedResolvedPlaceName:
        String(selectedInspection.resolvedPlaceName || "")
    readonly property real selectedIsoSpeed:
        Number(selectedInspection.isoSpeed || 0)
    readonly property real selectedExposureTimeSeconds:
        Number(selectedInspection.exposureTimeSeconds || 0)
    readonly property real selectedApertureFNumber:
        Number(selectedInspection.apertureFNumber || 0)
    readonly property real selectedFocalLengthMm:
        Number(selectedInspection.focalLengthMm || 0)
    readonly property real selectedFocalLength35mm:
        Number(selectedInspection.focalLength35mm || 0)
    readonly property int selectedRawWidth:
        Number(selectedInspection.rawWidth || 0)
    readonly property int selectedRawHeight:
        Number(selectedInspection.rawHeight || 0)
    readonly property int selectedSensorBits:
        Number(selectedInspection.sensorBits || 0)
    readonly property string selectedCfaPattern:
        String(selectedInspection.cfaPattern || "")
    readonly property string selectedDngVersion:
        String(selectedInspection.dngVersion || "")
    readonly property bool selectedHasFocusObservation:
        Boolean(selectedInspection.hasFocusObservation)
    readonly property int selectedFocusObservationSchemaVersion:
        Number(selectedInspection.focusObservationSchemaVersion || 0)
    readonly property string selectedFocusObservationSource:
        String(selectedInspection.focusObservationSource || "")
    readonly property real selectedFocusObservationCenterX:
        Number(selectedInspection.focusObservationCenterX || 0)
    readonly property real selectedFocusObservationCenterY:
        Number(selectedInspection.focusObservationCenterY || 0)
    readonly property real selectedFocusObservationWidth:
        Number(selectedInspection.focusObservationWidth || 0)
    readonly property real selectedFocusObservationHeight:
        Number(selectedInspection.focusObservationHeight || 0)
    readonly property bool selectedFocusObservationConfirmed:
        Boolean(selectedInspection.focusObservationConfirmed)
    readonly property real selectedFocusObservationConfidence:
        Number(selectedInspection.focusObservationConfidence || 0)
    readonly property bool selectedHasTechnicalObservation:
        Boolean(selectedInspection.hasTechnicalObservation)
    readonly property int selectedTechnicalInputWidth:
        Number(selectedInspection.technicalInputWidth || 0)
    readonly property int selectedTechnicalInputHeight:
        Number(selectedInspection.technicalInputHeight || 0)
    readonly property string selectedTechnicalPreprocessingVersion:
        String(selectedInspection.technicalPreprocessingVersion || "")
    readonly property string selectedTechnicalImplementationVersion:
        String(selectedInspection.technicalImplementationVersion || "")
    readonly property real selectedMeanLuma:
        Number(selectedInspection.meanLuma || 0)
    readonly property real selectedP01Luma:
        Number(selectedInspection.p01Luma || 0)
    readonly property real selectedP50Luma:
        Number(selectedInspection.p50Luma || 0)
    readonly property real selectedP99Luma:
        Number(selectedInspection.p99Luma || 0)
    readonly property real selectedNearBlackFraction:
        Number(selectedInspection.nearBlackFraction || 0)
    readonly property real selectedNearWhiteFraction:
        Number(selectedInspection.nearWhiteFraction || 0)
    readonly property real selectedLaplacianVariance:
        Number(selectedInspection.laplacianVariance || 0)
    readonly property real selectedEdgeEnergy:
        Number(selectedInspection.edgeEnergy || 0)

    onSelectedInspectionChanged: Qt.callLater(refreshFocusDetail)
    onFocusDetailEnabledChanged: Qt.callLater(refreshFocusDetail)

    property Timer navigationInspection: Timer {
        interval: 180
        onTriggered: selection.inspectPrimaryPhoto()
    }

    readonly property int selectedPhotoCount:
        Object.keys(selectedPhotoTargets).length

    // ReviewWorkspace owns the Precision-opening workflow status. Invalidate
    // that status whenever this owner changes or clears its primary identity.
    signal primaryContextInvalidated()

    function selectionKey(photoId, representationId) {
        return String(photoId) + "\u0000" + String(representationId)
    }

    function isPhotoSelected(photoId, representationId) {
        return selectedPhotoTargets[selectionKey(photoId, representationId)]
            !== undefined
    }

    function batchSelectionTargets() {
        const values = []
        const keys = Object.keys(selectedPhotoTargets)
        for (let index = 0; index < keys.length; ++index)
            values.push(selectedPhotoTargets[keys[index]])
        return values
    }

    // Comparison and culling sessions retain immutable value snapshots, never
    // virtualized delegates. Keep the shared projection with the selection
    // owner so both workflows consume the same identity and visual fields.
    function snapshotForCard(card) {
        if (!card)
            return null
        return {
            "photoId": String(card.photoId || ""),
            "representationId": String(card.representationId || ""),
            "locationId": String(card.locationId || ""),
            "visualHandle": String(card.visualHandle || ""),
            "decisionHeadSequence": card.decisionHeadSequence || 0,
            "decisionFlag": String(card.decisionFlag || "unflagged"),
            "decisionRating": Number(card.decisionRating || 0),
            "liked": Boolean(card.liked),
            "colorLabel": String(card.colorLabel || "none"),
            "title": String(card.title || ""),
            "sourcePath": String(card.sourcePath || ""),
            "sourceAvailable": card.sourceAvailable === undefined
                ? true : Boolean(card.sourceAvailable),
            "isRemote": Boolean(card.isRemote),
            "remoteOriginalCached": Boolean(card.remoteOriginalCached),
            "remoteConnectionId": String(card.remoteConnectionId || ""),
            "remotePreviewUnavailableReason":
                String(card.remotePreviewUnavailableReason || ""),
            "localBackingPhotoId": String(card.localBackingPhotoId || ""),
            "localBackingRepresentationId":
                String(card.localBackingRepresentationId || ""),
            "visualRole": String(card.visualRole || ""),
            "visualSource": String(card.visualSource || ""),
            "visualAutoTransform": Boolean(card.visualAutoTransform),
            "visualWidth": Number(card.visualWidth || 0),
            "visualHeight": Number(card.visualHeight || 0),
            "hasMetadata": Boolean(card.hasMetadata),
            "metadataSchemaVersion": Number(card.metadataSchemaVersion || 0),
            "cameraMake": String(card.cameraMake || ""),
            "cameraModel": String(card.cameraModel || ""),
            "lensMake": String(card.lensMake || ""),
            "lensModel": String(card.lensModel || ""),
            "capturedAtUnixSeconds": card.capturedAtUnixSeconds || 0,
            "isoSpeed": Number(card.isoSpeed || 0),
            "exposureTimeSeconds": Number(card.exposureTimeSeconds || 0),
            "apertureFNumber": Number(card.apertureFNumber || 0),
            "focalLengthMm": Number(card.focalLengthMm || 0),
            "focalLength35mm": Number(card.focalLength35mm || 0),
            "rawWidth": Number(card.rawWidth || 0),
            "rawHeight": Number(card.rawHeight || 0),
            "imageWidth": Number(card.imageWidth || 0),
            "imageHeight": Number(card.imageHeight || 0),
            "hasOrientation": Boolean(card.hasOrientation),
            "orientation": Number(card.orientation || 0),
            "hasCoordinates": Boolean(card.hasCoordinates),
            "latitude": Number(card.latitude || 0),
            "longitude": Number(card.longitude || 0),
            "hasAltitude": Boolean(card.hasAltitude),
            "altitudeMeters": Number(card.altitudeMeters || 0)
        }
    }

    function selectedSnapshot() {
        if (selectedPhotoId.length === 0)
            return null
        return snapshotForCard({
            "photoId": selectedPhotoId,
            "representationId": selectedRepresentationId,
            "locationId": selectedLocationId,
            "visualHandle": selectedVisualHandle,
            "decisionHeadSequence": selectedDecisionHeadSequence,
            "decisionFlag": selectedDecisionFlag,
            "decisionRating": selectedDecisionRating,
            "liked": selectedLiked,
            "colorLabel": selectedColorLabel,
            "title": selectedTitle,
            "sourcePath": selectedPath,
            "sourceAvailable": selectedSourceAvailable,
            "isRemote": selectedIsRemote,
            "remoteOriginalCached": selectedRemoteOriginalCached,
            "remoteConnectionId": selectedRemoteConnectionId,
            "remotePreviewUnavailableReason":
                selectedRemotePreviewUnavailableReason,
            "visualRole": selectedRole,
            "visualSource": selectedVisualSource,
            "visualAutoTransform": selectedVisualAutoTransform,
            "visualWidth": selectedWidth,
            "visualHeight": selectedHeight,
            "hasMetadata": selectedHasMetadata,
            "cameraMake": selectedCameraMake,
            "cameraModel": selectedCameraModel,
            "lensMake": selectedLensMake,
            "lensModel": selectedLensModel,
            "capturedAtUnixSeconds": selectedCapturedAtUnixSeconds,
            "hasCoordinates": selectedHasCoordinates,
            "latitude": selectedLatitude,
            "longitude": selectedLongitude,
            "isoSpeed": selectedIsoSpeed,
            "exposureTimeSeconds": selectedExposureTimeSeconds,
            "apertureFNumber": selectedApertureFNumber,
            "focalLengthMm": selectedFocalLengthMm,
            "focalLength35mm": selectedFocalLength35mm,
            "rawWidth": selectedRawWidth,
            "rawHeight": selectedRawHeight
        })
    }

    // A two-photo comparison needs both immutable visual projections. Store
    // those projections at selection time rather than trying to recover a
    // recycled grid delegate later.
    function selectedVisualSnapshots(includeWaiting = false) {
        const snapshots = []
        const keys = Object.keys(selectedPhotoTargets)
        for (let index = 0; index < keys.length; ++index) {
            const snapshot = snapshotForCard(selectedPhotoTargets[keys[index]])
            if (snapshot !== null
                    && String(snapshot.photoId || "").length > 0
                    && String(snapshot.representationId || "").length > 0
                    && (includeWaiting || String(snapshot.visualSource || "").length > 0))
                snapshots.push(snapshot)
        }
        return snapshots
    }

    function updatePrimaryPhoto(card) {
        updatePrimary(card, false)
    }

    function inspectPrimaryPhoto() {
        controller.clearFocusDetail()
        if (selectedPhotoId.length > 0 && selectedSourceAvailable && !selectedIsRemote)
            controller.requestPhotoInspection(selectedPhotoId, selectedRepresentationId)
        else
            controller.clearPhotoInspection()
    }

    function updatePrimary(card, deferInspection) {
        const identityChanged = selectedPhotoId !== card.photoId
            || selectedRepresentationId !== card.representationId
        const retainedRemoteInspection = !identityChanged && selectedIsRemote
            ? selectedRemoteInspection : null
        selectedPhotoId = card.photoId
        selectedRepresentationId = card.representationId
        selectedVisualHandle = card.visualHandle
        selectedDecisionHeadSequence = card.decisionHeadSequence
        selectedDecisionFlag = card.decisionFlag
        selectedDecisionRating = card.decisionRating
        selectedLiked = card.liked
        selectedColorLabel = card.colorLabel
        selectedTitle = card.title
        selectedLocationId = String(card.locationId || "")
        selectedPath = card.sourcePath
        selectedSourceAvailable = card.sourceAvailable === undefined
            ? true : Boolean(card.sourceAvailable)
        selectedIsRemote = Boolean(card.isRemote)
        selectedRemoteOriginalCached = Boolean(card.remoteOriginalCached)
        selectedRemoteConnectionId = String(card.remoteConnectionId || "")
        selectedRemotePreviewUnavailableReason =
            String(card.remotePreviewUnavailableReason || "")
        const remoteSnapshot = selectedIsRemote ? {
            "available": true,
            "photoId": card.photoId,
            "representationId": card.representationId,
            "hasMetadata": Boolean(card.hasMetadata),
            "cameraMake": String(card.cameraMake || ""),
            "cameraModel": String(card.cameraModel || ""),
            "lensMake": String(card.lensMake || ""),
            "lensModel": String(card.lensModel || ""),
            "capturedAtUnixSeconds": card.capturedAtUnixSeconds || 0,
            "hasCoordinates": Boolean(card.hasCoordinates),
            "latitude": Number(card.latitude || 0),
            "longitude": Number(card.longitude || 0),
            "hasAltitude": Boolean(card.hasAltitude),
            "altitudeMeters": Number(card.altitudeMeters || 0),
            "isoSpeed": Number(card.isoSpeed || 0),
            "exposureTimeSeconds": Number(card.exposureTimeSeconds || 0),
            "apertureFNumber": Number(card.apertureFNumber || 0),
            "focalLengthMm": Number(card.focalLengthMm || 0),
            "focalLength35mm": Number(card.focalLength35mm || 0),
            "rawWidth": Number(card.rawWidth || 0),
            "rawHeight": Number(card.rawHeight || 0),
            "imageWidth": Number(card.imageWidth || 0),
            "imageHeight": Number(card.imageHeight || 0),
            "hasOrientation": Boolean(card.hasOrientation),
            "orientation": Number(card.orientation || 0)
        } : ({})
        selectedRemoteInspection = retainedRemoteInspection
            ? Object.assign({}, remoteSnapshot, retainedRemoteInspection) : remoteSnapshot
        selectedRole = card.visualRole
        selectedVisualSource = card.visualSource
        selectedVisualAutoTransform = Boolean(card.visualAutoTransform)
        selectedWidth = card.visualWidth
        selectedHeight = card.visualHeight
        if (identityChanged) {
            primaryContextInvalidated()
            if (deferInspection) {
                navigationInspection.restart()
            } else {
                navigationInspection.stop()
                inspectPrimaryPhoto()
            }
        }
    }

    function selectPhoto(card, modifiers) {
        selectWithInspectionPolicy(card, modifiers, false)
    }

    function selectAdjacentPhoto(card) {
        selectWithInspectionPolicy(card, Qt.NoModifier, true)
    }

    function selectWithInspectionPolicy(card, modifiers, deferInspection) {
        const modifierMask = Number(modifiers || 0)
        const additive = (modifierMask & Qt.ControlModifier) !== 0
            || (modifierMask & Qt.MetaModifier) !== 0
        const rangeSelection = (modifierMask & Qt.ShiftModifier) !== 0
        const key = selectionKey(card.photoId, card.representationId)
        let updated = ({})
        if (rangeSelection && selectionAnchorPhotoId.length > 0
                && selectionAnchorRepresentationId.length > 0) {
            const range = controller.selectionRangeTargets(
                selectionAnchorPhotoId, selectionAnchorRepresentationId,
                card.photoId, card.representationId)
            if (range.length > 0) {
                if (additive) {
                    const previousKeys = Object.keys(selectedPhotoTargets)
                    for (let index = 0; index < previousKeys.length; ++index) {
                        const previousKey = previousKeys[index]
                        updated[previousKey] = selectedPhotoTargets[previousKey]
                    }
                }
                for (let index = 0; index < range.length; ++index) {
                    const target = range[index]
                    updated[selectionKey(target.photoId, target.representationId)] = target
                }
                selectedPhotoTargets = updated
                updatePrimaryPhoto(card)
                return
            }
        }
        if (additive) {
            const previousKeys = Object.keys(selectedPhotoTargets)
            for (let index = 0; index < previousKeys.length; ++index) {
                const previousKey = previousKeys[index]
                updated[previousKey] = selectedPhotoTargets[previousKey]
            }
            if (updated[key] !== undefined) {
                delete updated[key]
                selectedPhotoTargets = updated
                if (selectedPhotoId === card.photoId
                        && selectedRepresentationId === card.representationId)
                    selectRemainingPrimary()
                return
            }
        }
        updated[key] = snapshotForCard(card)
        selectedPhotoTargets = updated
        selectionAnchorPhotoId = card.photoId
        selectionAnchorRepresentationId = card.representationId
        updatePrimary(card, deferInspection)
    }

    function clearPrimaryPhoto() {
        navigationInspection.stop()
        selectedPhotoId = ""
        selectedRepresentationId = ""
        selectedVisualHandle = ""
        selectedDecisionHeadSequence = 0
        selectedDecisionFlag = "unflagged"
        selectedDecisionRating = 0
        selectedLiked = false
        selectedColorLabel = "none"
        selectedTitle = ""
        selectedLocationId = ""
        selectedPath = ""
        selectedSourceAvailable = true
        selectedIsRemote = false
        selectedRemoteOriginalCached = false
        selectedRemoteConnectionId = ""
        selectedRemotePreviewUnavailableReason = ""
        selectedRemoteInspection = ({})
        selectedRole = ""
        selectedVisualSource = ""
        selectedVisualAutoTransform = false
        selectedWidth = 0
        selectedHeight = 0
        controller.clearPhotoInspection()
        controller.clearFocusDetail()
        primaryContextInvalidated()
    }

    function applyRemoteInspectionChanged(photoId, inspection) {
        if (!selectedIsRemote || selectedPhotoId !== String(photoId || ""))
            return
        if (!inspection || String(inspection.photoId || "") !== selectedPhotoId
                || String(inspection.representationId || "")
                    !== selectedRepresentationId)
            return
        selectedRemoteInspection = inspection
    }

    function refreshFocusDetail() {
        if (navigationInspection.running)
            return
        if (!focusDetailEnabled || selectedPhotoId.length === 0
                || selectedPath.length === 0
                || selectedIsRemote || !selectedSourceAvailable
                || !selectedHasFocusObservation) {
            controller.clearFocusDetail()
            return
        }
        controller.requestFocusDetail(
            selectedPhotoId,
            selectedPath,
            selectedFocusObservationCenterX,
            selectedFocusObservationCenterY)
    }

    function clearSelection() {
        selectedPhotoTargets = ({})
        selectionAnchorPhotoId = ""
        selectionAnchorRepresentationId = ""
        clearPrimaryPhoto()
    }

    function selectRemainingPrimary() {
        const keys = Object.keys(selectedPhotoTargets)
        if (keys.length === 0) {
            clearPrimaryPhoto()
            return
        }
        updatePrimaryPhoto(selectedPhotoTargets[keys[keys.length - 1]])
    }

    function refreshPrimaryVisual(card) {
        if (!card || selectedPhotoId.length === 0 || card.photoId !== selectedPhotoId
                || card.representationId !== selectedRepresentationId || !card.visualSource)
            return

        const visual = {
            "visualHandle": String(card.visualHandle || ""),
            "visualRole": String(card.visualRole || ""),
            "visualSource": String(card.visualSource),
            "visualAutoTransform": Boolean(card.visualAutoTransform),
            "visualWidth": Number(card.visualWidth || 0),
            "visualHeight": Number(card.visualHeight || 0)
        }
        if (selectedVisualHandle === visual.visualHandle && selectedRole === visual.visualRole
                && selectedVisualSource === visual.visualSource
                && selectedVisualAutoTransform === visual.visualAutoTransform
                && selectedWidth === visual.visualWidth && selectedHeight === visual.visualHeight)
            return

        const key = selectionKey(selectedPhotoId, selectedRepresentationId)
        const target = selectedPhotoTargets[key]
        if (target !== undefined) {
            const targets = Object.assign({}, selectedPhotoTargets)
            targets[key] = Object.assign({}, target, visual)
            selectedPhotoTargets = targets
        }

        selectedVisualHandle = visual.visualHandle
        selectedRole = visual.visualRole
        selectedVisualAutoTransform = visual.visualAutoTransform
        selectedWidth = visual.visualWidth
        selectedHeight = visual.visualHeight
        selectedVisualSource = visual.visualSource
    }

    function reconcileSelection() {
        // A query can retain its old page while a replacement is pending.
        // A settled filter can constrain selection while import continues.
        if (controller.refreshing || selectedPhotoCount === 0)
            return
        const current = controller.currentSelectionTargets(batchSelectionTargets())
        const updated = ({})
        for (let index = 0; index < current.length; ++index) {
            const target = snapshotForCard(current[index])
            updated[selectionKey(target.photoId, target.representationId)] = target
        }
        selectedPhotoTargets = updated
        const primary = updated[selectionKey(selectedPhotoId, selectedRepresentationId)]
        if (primary !== undefined)
            updatePrimaryPhoto(primary)
        else
            selectRemainingPrimary()
        if (updated[selectionKey(selectionAnchorPhotoId,
                                 selectionAnchorRepresentationId)] === undefined) {
            selectionAnchorPhotoId = selectedPhotoId
            selectionAnchorRepresentationId = selectedRepresentationId
        }
    }

    function applyDecisionChanged(photoId, headSequence, flag, rating) {
        if (selectedPhotoId !== photoId)
            return
        selectedDecisionHeadSequence = headSequence
        selectedDecisionFlag = flag
        selectedDecisionRating = rating
    }

    function applyColorLabelChanged(photoId, colorLabel) {
        if (selectedPhotoId === photoId)
            selectedColorLabel = colorLabel
    }

    function applyLikedChanged(photoId, liked) {
        if (selectedPhotoId === photoId)
            selectedLiked = liked
    }

    function applySourceAvailabilityChanged(photoId, available) {
        if (selectedPhotoId !== photoId || selectedIsRemote)
            return
        const nextAvailable = Boolean(available)
        if (selectedSourceAvailable === nextAvailable)
            return
        selectedSourceAvailable = nextAvailable
        primaryContextInvalidated()
        if (nextAvailable) {
            controller.requestPhotoInspection(
                selectedPhotoId, selectedRepresentationId)
        } else {
            controller.clearPhotoInspection()
            controller.clearFocusDetail()
        }
    }
}
