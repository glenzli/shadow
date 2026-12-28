pragma ComponentBehavior: Bound

import QtQuick

// A forward decision freezes one adjacent target. Completion can move selection
// only while that exact origin is still selected in the same browsing context.
QtObject {
    id: flow
    required property var controller
    required property var selection
    required property var navigationModel
    property bool autoAdvance: false
    property bool keyboardPreviewReady: true
    property var pending: null
    property var keyboardDecisions: []
    property var waitingForPreview: []
    readonly property bool canQueueKeyboardDecision: keyboardDecisions.length + waitingForPreview.length < 64
    signal advanceRequested(var target)

    onAutoAdvanceChanged: cancel()
    onKeyboardPreviewReadyChanged: if (keyboardPreviewReady) Qt.callLater(releasePreviewDecisions)

    function cancel() { pending = null }

    function discardPreviewDecisions() { waitingForPreview = [] }

    function prepare() {
        cancel()
        if (!autoAdvance)
            return
        const next = navigationModel.navigationTarget(
            selection.selectedPhotoId, selection.selectedRepresentationId, 1, 0)
        if (next && String(next.photoId || "").length > 0)
            pending = { photoId: selection.selectedPhotoId,
                        representationId: selection.selectedRepresentationId,
                        target: next }
    }

    function setFlag(flag) {
        prepare()
        controller.setPhotoFlag(selection.selectedPhotoId, flag)
        Qt.callLater(clearIfIdle)
    }

    function submitKeyboardFlag(flag) {
        submitKeyboardDecision(flag, null)
    }

    function submitKeyboardRating(rating) {
        submitKeyboardDecision(null, rating)
    }

    function submitKeyboardDecision(flag, rating) {
        if (!canQueueKeyboardDecision || selection.selectedPhotoId.length === 0)
            return
        const intent = {
            photoId: selection.selectedPhotoId,
            representationId: selection.selectedRepresentationId,
            flag: flag,
            rating: rating
        }
        if (!keyboardPreviewReady || waitingForPreview.length > 0) {
            waitingForPreview = waitingForPreview.concat([intent])
            releasePreviewDecisions()
            return
        }
        keyboardDecisions = keyboardDecisions.concat([intent])
        drainKeyboardDecisions()
    }

    function releasePreviewDecisions() {
        if (!keyboardPreviewReady || waitingForPreview.length === 0)
            return
        keyboardDecisions = keyboardDecisions.concat(waitingForPreview)
        discardPreviewDecisions()
        drainKeyboardDecisions()
    }

    function drainKeyboardDecisions() {
        if (controller.decisionBusy || controller.comparisonBusy || keyboardDecisions.length === 0)
            return
        const intent = keyboardDecisions[0]
        keyboardDecisions = keyboardDecisions.slice(1)
        if (intent.photoId === selection.selectedPhotoId
                && intent.representationId === selection.selectedRepresentationId)
            prepare()
        else
            cancel()
        if (intent.flag !== null)
            controller.setPhotoFlag(intent.photoId, intent.flag)
        else
            controller.setPhotoRating(intent.photoId, intent.rating)
        Qt.callLater(clearIfIdle)
        if (!controller.decisionBusy)
            Qt.callLater(drainKeyboardDecisions)
    }

    function setRating(rating) {
        prepare()
        controller.setPhotoRating(selection.selectedPhotoId, rating)
        Qt.callLater(clearIfIdle)
    }

    function clearIfIdle() {
        if (!controller.decisionBusy)
            cancel()
    }

    function committed(photoId) {
        const next = pending
        cancel()
        if (!autoAdvance || !next || next.photoId !== photoId
                || selection.selectedPhotoId !== next.photoId
                || selection.selectedRepresentationId !== next.representationId)
            return
        advanceRequested(next.target)
    }

    property Connections completion: Connections {
        target: flow.controller
        ignoreUnknownSignals: true
        function onDecisionCommitted(photoId) { flow.committed(photoId) }
        function onDecisionStateChanged() {
            Qt.callLater(flow.clearIfIdle)
            Qt.callLater(flow.drainKeyboardDecisions)
        }
        function onComparisonStateChanged() { Qt.callLater(flow.drainKeyboardDecisions) }
        function onFiltersChanged() { flow.cancel(); flow.discardPreviewDecisions() }
        function onLibraryOrderChanged() { flow.cancel(); flow.discardPreviewDecisions() }
        function onLibraryAlbumChanged() { flow.cancel(); flow.discardPreviewDecisions() }
    }
    property Connections selectionChanges: Connections {
        target: flow.selection
        function onSelectedPhotoIdChanged() { flow.cancel(); flow.discardPreviewDecisions() }
        function onSelectedRepresentationIdChanged() { flow.cancel(); flow.discardPreviewDecisions() }
    }
}
