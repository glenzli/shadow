pragma ComponentBehavior: Bound
pragma Translator: "ReviewWorkspace"

import QtQuick

// Comparison keeps presentation identities separate from the Gallery selection.
// A group's flag badges follow confirmed Library decision events.
QtObject {
    id: comparison

    required property var controller
    required property var selection
    required property var navigationModel

    property var leftComparisonSnapshot: null
    property var rightComparisonSnapshot: null
    property bool compareMode: false
    property var groupSnapshots: []
    readonly property bool groupMode: groupSnapshots.length > 1
    readonly property int groupCount: groupSnapshots.length
    property bool showingGroup: false
    property int pageStart: 0
    readonly property int pageSize: 6
    property int activeGroupIndex: 0
    property int activePane: 1
    property var groupDecisions: ({})
    readonly property var pickedTargets: {
        const seen = new Set()
        return groupSnapshots.filter(snapshot => {
            if (seen.has(snapshot.photoId) || decisionFor(snapshot).flag !== "picked")
                return false
            seen.add(snapshot.photoId)
            return true
        })
    }
    property string localComparisonStatusKey: ""
    property int localComparisonStatusSlot: -1

    readonly property bool comparisonReady:
        snapshotReady(leftComparisonSnapshot)
        && snapshotReady(rightComparisonSnapshot)
    readonly property string leftComparisonSource:
        leftComparisonSnapshot === null
            ? "" : String(leftComparisonSnapshot.visualSource || "")
    readonly property string rightComparisonSource:
        rightComparisonSnapshot === null
            ? "" : String(rightComparisonSnapshot.visualSource || "")
    readonly property string localComparisonStatus: {
        if (localComparisonStatusKey === "photo-in-both-slots")
            return qsTr("A photo cannot occupy both comparison panes.")
        if (localComparisonStatusKey === "no-adjacent-photo")
            return qsTr("No other photo is available in the current view.")
        return ""
    }

    function normalizedSnapshot(value) {
        if (!value)
            return null
        return {
            "photoId": String(value.photoId || ""),
            "representationId": String(value.representationId || ""),
            "visualHandle": String(value.visualHandle || ""),
            "title": String(value.title || ""),
            "sourcePath": String(value.sourcePath || ""),
            "sourceAvailable": value.sourceAvailable === undefined
                ? true : Boolean(value.sourceAvailable),
            "isRemote": Boolean(value.isRemote),
            "remoteOriginalCached": Boolean(value.remoteOriginalCached),
            "visualRole": String(value.visualRole || ""),
            "visualSource": String(value.visualSource || ""),
            "visualAutoTransform": Boolean(value.visualAutoTransform),
            "decisionFlag": String(value.decisionFlag || "unflagged"),
            "decisionRating": Number(value.decisionRating || 0),
            "visualWidth": Number(value.visualWidth || 0),
            "visualHeight": Number(value.visualHeight || 0)
        }
    }

    function selectedSnapshot() {
        if (typeof selection.selectedSnapshot === "function")
            return normalizedSnapshot(selection.selectedSnapshot())
        return normalizedSnapshot({
            "photoId": selection.selectedPhotoId,
            "representationId": selection.selectedRepresentationId,
            "visualHandle": selection.selectedVisualHandle,
            "title": selection.selectedTitle,
            "sourcePath": selection.selectedPath,
            "visualRole": selection.selectedRole,
            "visualSource": selection.selectedVisualSource,
            "visualWidth": selection.selectedWidth,
            "visualHeight": selection.selectedHeight
        })
    }

    function hasIdentity(snapshot) {
        return Boolean(snapshot)
            && String(snapshot.photoId || "").length > 0
            && String(snapshot.representationId || "").length > 0
    }

    function snapshotReady(snapshot) {
        return hasIdentity(snapshot) && String(snapshot.visualSource || "").length > 0
    }

    function frameKey(snapshot) {
        return hasIdentity(snapshot)
            ? snapshot.photoId + "/" + snapshot.representationId + "/" + snapshot.visualSource : ""
    }

    function decisionFor(snapshot) {
        return groupDecisions[snapshot.photoId]
            || {flag: snapshot.decisionFlag, rating: snapshot.decisionRating}
    }

    function applyDecision(photoId, flag, rating) {
        if (!compareMode)
            return
        const next = Object.assign({}, groupDecisions)
        next[photoId] = {flag: flag, rating: rating}
        groupDecisions = next
    }

    function selectGroupPhoto(index) {
        if (index < 0 || index >= groupCount)
            return
        activeGroupIndex = index
        pageStart = Math.floor(index / pageSize) * pageSize
    }

    function activeSnapshot() {
        if (showingGroup)
            return groupSnapshots[activeGroupIndex] || null
        return activePane === 0 ? leftComparisonSnapshot : rightComparisonSnapshot
    }

    function showGroupPair() {
        const target = groupSnapshots[activeGroupIndex]
        if (!target || groupCount < 2)
            return
        leftComparisonSnapshot = groupSnapshots[activeGroupIndex === 0 ? 1 : 0]
        rightComparisonSnapshot = target
        activePane = 1
        showingGroup = false
    }

    function showGroupOverview() {
        const current = activeSnapshot()
        const index = groupSnapshots.findIndex(value => sameIdentity(value, current))
        if (index >= 0)
            selectGroupPhoto(index)
        showingGroup = true
    }

    function refreshDisplayedGroupPreviews() {
        if (!compareMode || !groupMode)
            return
        const displayed = showingGroup ? groupSnapshots.slice(pageStart, pageStart + pageSize)
            : [leftComparisonSnapshot, rightComparisonSnapshot]
        let next = null
        for (const snapshot of displayed) {
            if (!hasIdentity(snapshot) || snapshotReady(snapshot))
                continue
            const updated = normalizedSnapshot(navigationModel.navigationTarget(
                snapshot.photoId, snapshot.representationId, 0, 0))
            if (!snapshotReady(updated) || !sameIdentity(snapshot, updated))
                continue
            if (next === null)
                next = groupSnapshots.slice()
            const index = next.findIndex(value => sameIdentity(value, updated))
            if (index >= 0)
                next[index] = updated
            if (sameIdentity(snapshot, leftComparisonSnapshot))
                leftComparisonSnapshot = updated
            if (sameIdentity(snapshot, rightComparisonSnapshot))
                rightComparisonSnapshot = updated
        }
        if (next !== null)
            groupSnapshots = next
    }

    function sameIdentity(left, right) {
        return Boolean(left) && Boolean(right)
            && String(left.photoId || "") === String(right.photoId || "")
            && String(left.representationId || "")
                === String(right.representationId || "")
    }

    function selectionCanFillPane() {
        return snapshotReady(selectedSnapshot())
    }

    function clearLocalComparisonStatus() {
        localComparisonStatusKey = ""
        localComparisonStatusSlot = -1
    }

    function setSelectedAsLeft() {
        const snapshot = selectedSnapshot()
        if (!snapshotReady(snapshot))
            return
        if (sameIdentity(snapshot, rightComparisonSnapshot)) {
            localComparisonStatusKey = "photo-in-both-slots"
            localComparisonStatusSlot = 0
            return
        }
        leftComparisonSnapshot = snapshot
        clearLocalComparisonStatus()
    }

    function setSelectedAsRight() {
        const snapshot = selectedSnapshot()
        if (!snapshotReady(snapshot))
            return
        if (sameIdentity(snapshot, leftComparisonSnapshot)) {
            localComparisonStatusKey = "photo-in-both-slots"
            localComparisonStatusSlot = 1
            return
        }
        rightComparisonSnapshot = snapshot
        clearLocalComparisonStatus()
    }

    function adjacentSnapshot(snapshot, direction) {
        if (!snapshotReady(snapshot))
            return null
        return normalizedSnapshot(navigationModel.navigationTarget(
            snapshot.photoId,
            snapshot.representationId,
            direction,
            0))
    }

    function groupAdjacentSnapshot(snapshot, direction, other) {
        const currentIndex = groupSnapshots.findIndex(value => sameIdentity(value, snapshot))
        if (currentIndex < 0)
            return null
        for (let step = 1; step < groupSnapshots.length; ++step) {
            const nextIndex = (currentIndex + direction * step
                + groupSnapshots.length * step) % groupSnapshots.length
            const target = groupSnapshots[nextIndex]
            if (!sameIdentity(target, other))
                return target
        }
        return null
    }

    function startGroupComparison(values) {
        const snapshots = []
        const seen = new Map()
        for (let index = 0; index < values.length; ++index) {
            const snapshot = normalizedSnapshot(values[index])
            if (!hasIdentity(snapshot))
                continue
            let representations = seen.get(snapshot.photoId)
            if (!representations) {
                representations = new Set()
                seen.set(snapshot.photoId, representations)
            }
            if (representations.has(snapshot.representationId))
                continue
            representations.add(snapshot.representationId)
            snapshots.push(snapshot)
        }
        if (snapshots.length < 2)
            return false
        groupDecisions = ({})
        groupSnapshots = snapshots
        selectGroupPhoto(0)
        leftComparisonSnapshot = snapshots[0]
        rightComparisonSnapshot = snapshots[1]
        showingGroup = snapshots.length > 2
        activePane = 0
        compareMode = true
        clearLocalComparisonStatus()
        return true
    }

    function startQuickComparison() {
        groupSnapshots = []
        groupDecisions = ({})
        showingGroup = false
        const selected = selectedSnapshot()
        if (!snapshotReady(selected))
            return
        let adjacent = adjacentSnapshot(selected, 1)
        if (!snapshotReady(adjacent))
            adjacent = adjacentSnapshot(selected, -1)
        if (!snapshotReady(adjacent)) {
            localComparisonStatusKey = "no-adjacent-photo"
            localComparisonStatusSlot = -1
            return
        }
        leftComparisonSnapshot = selected
        rightComparisonSnapshot = adjacent
        compareMode = true
        clearLocalComparisonStatus()
    }

    // This is intentionally separate from the adjacent-photo convenience
    // action. The caller supplies two immutable selection snapshots, so the
    // two panes begin exactly with the photos the user selected.
    function startSelectedComparison(leftValue, rightValue) {
        groupSnapshots = []
        groupDecisions = ({})
        showingGroup = false
        const left = normalizedSnapshot(leftValue)
        const right = normalizedSnapshot(rightValue)
        if (!snapshotReady(left) || !snapshotReady(right)
                || sameIdentity(left, right))
            return false
        leftComparisonSnapshot = left
        rightComparisonSnapshot = right
        compareMode = true
        clearLocalComparisonStatus()
        return true
    }

    function enterComparison() {
        if (comparisonReady) {
            compareMode = true
            clearLocalComparisonStatus()
        }
    }

    function navigatePane(slot, direction) {
        if (!compareMode)
            return
        const current = slot === 0
            ? leftComparisonSnapshot : rightComparisonSnapshot
        const other = slot === 0
            ? rightComparisonSnapshot : leftComparisonSnapshot
        const target = groupMode
            ? groupAdjacentSnapshot(current, direction, other)
            : adjacentSnapshot(current, direction)
        if (!(groupMode ? hasIdentity(target) : snapshotReady(target)) || sameIdentity(target, other)) {
            localComparisonStatusKey = "no-adjacent-photo"
            localComparisonStatusSlot = slot
            return
        }
        if (slot === 0)
            leftComparisonSnapshot = target
        else
            rightComparisonSnapshot = target
        clearLocalComparisonStatus()
    }

    function swapPanes() {
        if (!comparisonReady)
            return
        const previousLeft = leftComparisonSnapshot
        leftComparisonSnapshot = rightComparisonSnapshot
        rightComparisonSnapshot = previousLeft
        clearLocalComparisonStatus()
    }

    function clearComparisonSlots() {
        groupSnapshots = []
        showingGroup = false
        groupDecisions = ({})
        leftComparisonSnapshot = null
        rightComparisonSnapshot = null
        compareMode = false
        clearLocalComparisonStatus()
    }

    function exitComparison() {
        compareMode = false
        showingGroup = false
        groupSnapshots = []
        groupDecisions = ({})
        clearLocalComparisonStatus()
    }

    property Connections controllerConnections: Connections {
        target: comparison.controller

        function onItemCountChanged() {
            // Marking the last unflagged photo can empty the Library filter.
            // The explicit group is still the result set the user is reviewing.
            if (comparison.controller.itemCount === 0 && !comparison.groupMode)
                comparison.clearComparisonSlots()
        }
    }
}
