pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls

ShadowMenu {
    id: menu

    property var workspace: null
    property var photoSnapshot: null
    property string photoId: ""
    property string locationId: ""
    property string photoTitle: ""
    property string photoSourcePath: ""
    property bool photoSourceAvailable: true
    property bool photoLiked: false
    property string photoDecisionFlag: "unflagged"
    property bool photoIsRemote: false
    property var targets: []
    property bool selectionHasRemote: false

    readonly property var transfer: workspace ? workspace.adjustmentTransferController : null
    readonly property bool canFlag: workspace !== null && workspace.canMutateDecision
        && workspace.selectedPhotoId === photoId

    signal smartCategoryCorrectionRequested()

    width: 272
    parent: Overlay.overlay

    function openAt(item, localX, localY, workspaceValue, snapshotValue) {
        workspace = workspaceValue
        photoSnapshot = snapshotValue || null
        photoId = String(snapshotValue.photoId || "")
        locationId = String(snapshotValue.locationId || "")
        photoTitle = String(snapshotValue.title || "")
        photoSourcePath = String(snapshotValue.sourcePath || "")
        photoSourceAvailable = snapshotValue.sourceAvailable !== false
        photoLiked = Boolean(snapshotValue.liked)
        photoDecisionFlag = String(snapshotValue.decisionFlag || "unflagged")
        photoIsRemote = Boolean(snapshotValue.isRemote)
        selectionHasRemote = workspaceValue.selectionContainsRemote()
        // A menu may outlive the virtualized delegate that opened it.
        targets = workspaceValue.batchSelectionTargets().map(target => Object.assign({}, target))
        parent = Overlay.overlay
        const point = item.mapToItem(parent, localX, localY)
        x = Math.max(4, Math.min(point.x, parent.width - width - 4))
        y = Math.max(4, Math.min(point.y, parent.height - implicitHeight - 4))
        open()
    }

    function releaseOwner(ownerItem) {
        close()
        if (ownerItem)
            parent = ownerItem
        workspace = null
        photoSnapshot = null
        targets = []
    }

    ShadowMenuItem {
        objectName: "openClickedPhotoAction"
        text: qsTr("Open in Precision")
        enabled: menu.workspace !== null && menu.workspace.canOpenSelectedPhoto
        onTriggered: {
            if (menu.workspace.selectedPhotoId !== menu.photoId && menu.photoSnapshot)
                menu.workspace.updatePrimaryPhoto(menu.photoSnapshot)
            menu.workspace.openSelectedPhoto()
        }
    }

    MenuSeparator {}

    ShadowMenuItem {
        text: menu.photoDecisionFlag === "picked"
            ? qsTr("Clear pick flag (U)") : qsTr("Pick (P)")
        enabled: menu.canFlag
        onTriggered: menu.workspace.setSelectedFlag(
            menu.photoDecisionFlag === "picked" ? "unflagged" : "picked")
    }
    ShadowMenuItem {
        text: menu.photoDecisionFlag === "rejected"
            ? qsTr("Clear reject flag (U)") : qsTr("Reject (X)")
        enabled: menu.canFlag
        onTriggered: menu.workspace.setSelectedFlag(
            menu.photoDecisionFlag === "rejected" ? "unflagged" : "rejected")
    }
    ShadowMenu {
        id: ratings
        title: qsTr("Rating")
        enabled: menu.canFlag

        ShadowMenuItem {
            text: qsTr("Clear rating (0)")
            onTriggered: menu.workspace.setSelectedRating(0)
        }
        Instantiator {
            model: 5
            delegate: ShadowMenuItem {
                required property int index
                text: qsTr("%1 star").arg(index + 1)
                onTriggered: menu.workspace.setSelectedRating(index + 1)
            }
            onObjectAdded: (index, object) => ratings.insertItem(index + 1, object)
            onObjectRemoved: (index, object) => ratings.removeItem(object)
        }
    }
    ShadowMenuItem {
        text: qsTr("Compare selected photos (C)")
        enabled: menu.workspace !== null && menu.workspace.selectedPhotoCount === 2
            && !menu.workspace.culling.arenaActive
        onTriggered: menu.workspace.compareSelectedPhotos()
    }

    MenuSeparator {}

    ShadowMenuItem {
        objectName: "copyPhotoStyleAction"
        text: qsTr("Copy style or reference…")
        enabled: !!menu.transfer && menu.photoSourceAvailable && !menu.photoIsRemote
            && !menu.transfer.busy && menu.transfer.admissionEnabled
        onTriggered: menu.workspace.copyPhotoStyleRequested({
            "photoId": menu.photoId, "sourcePath": menu.photoSourcePath, "title": menu.photoTitle
        })
    }
    ShadowMenuItem {
        objectName: "pasteAdjustmentsToSelectionAction"
        text: menu.transfer && menu.transfer.matchesReference ? qsTr("Apply reference") : qsTr("Paste style")
        enabled: !!menu.transfer && menu.transfer.hasClipboard && !menu.transfer.busy
            && !menu.transfer.copying && !menu.selectionHasRemote
            && menu.targets.some(target => String(target.photoId || "").length > 0
                && String(target.photoId) !== menu.transfer.sourcePhotoId)
        onTriggered: menu.transfer.applyToPhotos(menu.targets)
    }
    ShadowMenuItem {
        text: qsTr("Export photo")
        enabled: menu.workspace !== null && menu.targets.length > 0
            && !menu.workspace.controller.remoteLibraryBusy
        onTriggered: menu.workspace.requestExport(menu.targets)
    }

    MenuSeparator {}

    ShadowMenuItem {
        visible: !menu.photoSourceAvailable && !menu.photoIsRemote
        height: visible ? implicitHeight : 0
        text: qsTr("Add or locate folder…")
        enabled: menu.workspace !== null && menu.photoId.length > 0
        onTriggered: menu.workspace.relinkUnavailablePhoto(
            menu.photoId, menu.locationId, menu.photoTitle, menu.photoSourcePath)
    }
    ShadowMenu {
        id: more
        title: qsTr("More photo actions")

        ShadowMenuItem {
            text: menu.photoLiked ? qsTr("Remove Like") : qsTr("Like")
            enabled: menu.canFlag && !menu.workspace.controller.scanning
                && !menu.workspace.controller.refreshing && !menu.workspace.controller.loadingMore
            onTriggered: menu.workspace.controller.setPhotoLiked(menu.photoId, !menu.photoLiked)
        }
        ShadowMenu {
            id: albums
            title: qsTr("Add to Album")
            enabled: menu.workspace !== null && !menu.selectionHasRemote
                && menu.workspace.manualLibraryAlbums.length > 0
                && !menu.workspace.controller.libraryAlbumsBusy
            Instantiator {
                model: menu.workspace ? menu.workspace.manualLibraryAlbums : []
                delegate: ShadowMenuItem {
                    required property var modelData
                    text: String(modelData.name)
                    onTriggered: menu.workspace.controller.addPhotosToManualLibraryAlbum(
                        String(modelData.id), menu.targets)
                }
                onObjectAdded: (index, object) => albums.insertItem(index, object)
                onObjectRemoved: (index, object) => albums.removeItem(object)
            }
        }
        ShadowMenuItem {
            text: qsTr("Set photo location…")
            enabled: menu.workspace !== null && menu.targets.length > 0
                && !menu.workspace.controller.libraryMetadataBusy
            onTriggered: menu.workspace.openLocationBatch()
        }
        ShadowMenuItem {
            text: qsTr("Apply Shared Node")
            enabled: menu.workspace !== null && menu.targets.length > 0 && !menu.selectionHasRemote
            onTriggered: menu.workspace.openSharedNodePicker(menu.x, menu.y)
        }
        ShadowMenuItem {
            text: menu.targets.length > 1
                ? qsTr("Refresh selected previews") : qsTr("Refresh preview")
            enabled: menu.workspace !== null && menu.targets.length > 0
                && menu.photoSourceAvailable && !menu.selectionHasRemote
                && !menu.workspace.controller.scanning && !menu.workspace.controller.busy
            onTriggered: menu.workspace.controller.refreshSelectedPreviews(menu.targets)
        }
        ShadowMenuItem {
            text: menu.workspace && menu.workspace.culling.containsCandidate(menu.photoSnapshot)
                ? qsTr("Remove from Candidates") : qsTr("Add to Candidates")
            enabled: menu.workspace !== null && menu.photoSnapshot !== null
                && String(menu.photoSnapshot.visualSource || "").length > 0
                && !menu.workspace.culling.arenaActive
            onTriggered: menu.workspace.culling.toggleCandidate(menu.photoSnapshot)
        }
        ShadowMenuItem {
            text: qsTr("Correct smart categories…")
            enabled: menu.workspace !== null && menu.workspace.smartCategoryController.hasPublishedResults
            onTriggered: menu.smartCategoryCorrectionRequested()
        }
        ShadowMenuItem {
            visible: !menu.photoSourceAvailable && !menu.photoIsRemote
            height: visible ? implicitHeight : 0
            text: qsTr("Remove from Library…")
            enabled: menu.workspace !== null && menu.photoId.length > 0
            onTriggered: menu.workspace.removeUnavailablePhoto(
                menu.photoId, menu.photoTitle, menu.photoSourcePath)
        }
    }
}
