pragma ComponentBehavior: Bound
pragma Translator: "ReviewWorkspace"

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Rectangle {
    id: view
    objectName: "reviewGroupComparison"

    required property var review
    readonly property var comparison: review.comparison
    property bool linkedViews: true
    readonly property var activePhoto: comparison.activeSnapshot()
    readonly property int activeDisplayIndex: comparison.showingGroup
        ? comparison.activeGroupIndex - comparison.pageStart : comparison.activePane
    property Item activeItem: null
    readonly property bool activeImageReady: Boolean(activeItem)
        && activeItem.visible && activeItem.active && activeItem.frameReady
        && comparison.frameKey(activeItem.snapshot) === comparison.frameKey(activePhoto)
    readonly property bool canMark: activeImageReady && !review.controller.decisionBusy
        && !review.controller.comparisonBusy
    readonly property var choices: comparison.pickedTargets
    readonly property var duelTargets: choices.length >= 2 ? choices : comparison.groupSnapshots

    anchors.fill: parent
    anchors.margins: 12
    visible: comparison.compareMode
    enabled: visible && !review.culling.arenaActive
    focus: enabled
    z: 5
    radius: Theme.controlRadius
    color: Theme.window
    border.width: 1
    border.color: Theme.border

    onEnabledChanged: {
        if (enabled)
            forceActiveFocus()
    }
    onActiveDisplayIndexChanged: updateActiveItem()

    function updateActiveItem() {
        const displayed = comparison.showingGroup ? groupTiles : panes
        activeItem = displayed.itemAt(activeDisplayIndex)
    }

    function synchronizeView(paneIndex, transform) {
        if (!linkedViews)
            return
        const other = panes.itemAt(1 - paneIndex)
        if (other)
            other.viewport.applyView(transform)
    }

    function move(direction) {
        if (comparison.showingGroup)
            comparison.selectGroupPhoto(comparison.activeGroupIndex + direction)
        else
            comparison.navigatePane(comparison.activePane, direction)
    }

    function mark(flag) {
        if (canMark)
            review.controller.setPhotoFlag(activePhoto.photoId, flag)
    }

    Keys.onPressed: event => {
        if (view.review.reviewShortcutsAllowed === false || event.modifiers !== Qt.NoModifier)
            return
        switch (event.key) {
        case Qt.Key_Escape:
            comparison.exitComparison()
            break
        case Qt.Key_Left:
            move(-1)
            break
        case Qt.Key_Right:
            move(1)
            break
        case Qt.Key_Up:
            if (!comparison.showingGroup)
                return
            move(-contactSheet.columns)
            break
        case Qt.Key_Down:
            if (!comparison.showingGroup)
                return
            move(contactSheet.columns)
            break
        case Qt.Key_Return:
        case Qt.Key_Enter:
            if (!comparison.showingGroup)
                return
            comparison.showGroupPair()
            break
        default:
            return
        }
        event.accepted = true
    }

    ReviewDecisionShortcuts {
        preferences: view.review.shortcutPreferences
        markingAllowed: view.visible && view.enabled && view.canMark
            && view.review.reviewShortcutsAllowed
        likingAllowed: markingAllowed
        onFlagRequested: flag => view.mark(flag)
        onRatingRequested: rating => view.review.controller.setPhotoRating(view.activePhoto.photoId, rating)
        onLikeRequested: view.review.controller.togglePhotoLiked(view.activePhoto.photoId)
    }

    Connections {
        target: view.comparison.navigationModel
        function onDataChanged() { Qt.callLater(view.comparison.refreshDisplayedGroupPreviews) }
        function onModelReset() { Qt.callLater(view.comparison.refreshDisplayedGroupPreviews) }
        function onRowsInserted() { Qt.callLater(view.comparison.refreshDisplayedGroupPreviews) }
    }
    Shortcut {
        sequences: view.review.shortcutPreferences
            ? view.review.shortcutPreferences.bindings.reviewUndo : [StandardKey.Undo]
        enabled: view.visible && view.enabled && view.review.reviewShortcutsAllowed
            && view.review.controller.canUndoDecision && !view.review.controller.decisionBusy
        onActivated: view.review.controller.undoLastDecision()
    }
    Connections {
        target: view.comparison
        function onPageStartChanged() { Qt.callLater(view.comparison.refreshDisplayedGroupPreviews) }
        function onShowingGroupChanged() {
            Qt.callLater(view.updateActiveItem)
            Qt.callLater(view.comparison.refreshDisplayedGroupPreviews)
        }
        function onLeftComparisonSnapshotChanged() { Qt.callLater(view.comparison.refreshDisplayedGroupPreviews) }
        function onRightComparisonSnapshotChanged() { Qt.callLater(view.comparison.refreshDisplayedGroupPreviews) }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            ShadowIconButton {
                source: "qrc:/icons/clear.svg"
                toolTipText: qsTr("Exit comparison (Esc)")
                accessibleName: toolTipText
                onClicked: view.comparison.exitComparison()
            }
            Label {
                Layout.fillWidth: true
                text: view.comparison.groupMode
                    ? qsTr("%L1 photos in group").arg(view.comparison.groupCount)
                    : qsTr("Photo comparison")
                color: Theme.textPrimary
                font.pixelSize: Theme.fontSection
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }
            ShadowButton {
                objectName: "groupCullingToggleView"
                visible: view.comparison.groupCount > 2
                compact: true
                text: view.comparison.showingGroup ? qsTr("Compare two") : qsTr("Show group")
                onClicked: {
                    if (view.comparison.showingGroup)
                        view.comparison.showGroupPair()
                    else
                        view.comparison.showGroupOverview()
                    view.forceActiveFocus()
                }
            }
            ShadowCheckBox {
                objectName: "comparisonLinkViews"
                visible: !view.comparison.showingGroup
                text: qsTr("Link zoom and pan")
                checked: view.linkedViews
                onToggled: {
                    view.linkedViews = checked
                    const pane = panes.itemAt(view.comparison.activePane)
                    if (checked && pane)
                        view.synchronizeView(view.comparison.activePane, pane.viewport.currentView())
                    view.forceActiveFocus()
                }
            }
            ShadowIconButton {
                visible: !view.comparison.showingGroup
                source: "qrc:/icons/swap.svg"
                toolTipText: qsTr("Swap the left and right photos")
                accessibleName: toolTipText
                onClicked: {
                    view.comparison.swapPanes()
                    view.forceActiveFocus()
                }
            }
        }

        GridLayout {
            id: contactSheet
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: view.comparison.showingGroup
            columns: width >= 760 ? 3 : 2
            columnSpacing: 8
            rowSpacing: 8
            uniformCellWidths: true
            uniformCellHeights: true

            Repeater {
                id: groupTiles
                model: contactSheet.visible ? Math.min(view.comparison.pageSize,
                    view.comparison.groupCount - view.comparison.pageStart) : 0
                onItemAdded: Qt.callLater(view.updateActiveItem)
                onItemRemoved: Qt.callLater(view.updateActiveItem)
                delegate: Rectangle {
                    id: tile
                    required property int index
                    readonly property int groupIndex: view.comparison.pageStart + index
                    readonly property var snapshot: view.comparison.groupSnapshots[groupIndex]
                    readonly property bool active: groupIndex === view.comparison.activeGroupIndex
                    readonly property bool frameReady: snapshot !== undefined
                        && tileImage.status === Image.Ready
                        && String(tileImage.source) === snapshot.visualSource
                    readonly property var decision: snapshot ? view.comparison.decisionFor(snapshot) : ({})
                    objectName: "groupCullingTile" + index
                    Accessible.role: Accessible.Button
                    Accessible.name: snapshot ? snapshot.title : ""
                    Accessible.onPressAction: view.comparison.selectGroupPhoto(groupIndex)
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.minimumWidth: 0
                    Layout.minimumHeight: 120
                    color: active ? Theme.accentSurface : Theme.panelRaised
                    radius: Theme.controlRadius
                    border.width: active ? 2 : 1
                    border.color: active ? Theme.accentBorder : Theme.border

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 5
                        spacing: 4

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            color: Theme.comparisonCanvas
                            Image {
                                id: tileImage
                                anchors.fill: parent
                                source: tile.snapshot ? tile.snapshot.visualSource : ""
                                autoTransform: tile.snapshot ? tile.snapshot.visualAutoTransform : false
                                asynchronous: true
                                cache: true
                                fillMode: Image.PreserveAspectFit
                                sourceSize: Qt.size(Theme.reviewThumbnailEdge, Theme.reviewThumbnailEdge)
                            }
                            Label {
                                anchors.centerIn: parent
                                visible: !tile.frameReady
                                text: tileImage.status === Image.Error
                                    ? qsTr("IMAGE LOAD FAILED") : qsTr("LOADING PHOTO…")
                                color: "white"
                                font.pixelSize: Theme.fontMeta
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            Label {
                                Layout.fillWidth: true
                                text: tile.snapshot ? tile.snapshot.title : ""
                                color: Theme.textPrimary
                                elide: Text.ElideMiddle
                                font.pixelSize: Theme.fontMeta
                            }
                            ShadowIcon {
                                visible: tile.decision.flag === "picked" || tile.decision.flag === "rejected"
                                source: tile.decision.flag === "picked"
                                    ? "qrc:/icons/pick.svg" : "qrc:/icons/reject.svg"
                                color: tile.decision.flag === "picked" ? Theme.warningText : Theme.errorText
                                size: 14
                            }
                            Label {
                                visible: tile.decision.rating > 0
                                text: visible ? qsTr("%L1 ★").arg(tile.decision.rating) : ""
                                color: Theme.warningText
                                font.pixelSize: Theme.fontMeta
                            }
                        }
                    }
                    TapHandler {
                        onTapped: {
                            view.comparison.selectGroupPhoto(tile.groupIndex)
                            view.forceActiveFocus()
                        }
                        onDoubleTapped: {
                            view.comparison.selectGroupPhoto(tile.groupIndex)
                            view.comparison.showGroupPair()
                            view.forceActiveFocus()
                        }
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: !view.comparison.showingGroup
            spacing: 8

            Repeater {
                id: panes
                model: !view.comparison.showingGroup && view.visible ? [0, 1] : []
                onItemAdded: Qt.callLater(view.updateActiveItem)
                onItemRemoved: Qt.callLater(view.updateActiveItem)

                delegate: Rectangle {
                    id: pane

                    required property int modelData
                    readonly property int paneIndex: modelData
                    readonly property bool active: paneIndex === view.comparison.activePane
                    readonly property var snapshot: paneIndex === 0
                        ? view.comparison.leftComparisonSnapshot : view.comparison.rightComparisonSnapshot
                    readonly property bool frameReady: preview.imageReady
                    readonly property var decision: snapshot ? view.comparison.decisionFor(snapshot) : ({})
                    property alias viewport: preview
                    objectName: paneIndex === 0 ? "ordinaryComparisonLeftPane" : "ordinaryComparisonRightPane"
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredWidth: 1
                    Layout.minimumWidth: 0
                    radius: Theme.controlRadius
                    color: active ? Theme.accentSurface : Theme.panelRaised
                    border.width: active ? 2 : 1
                    border.color: active ? Theme.accentBorder : Theme.border

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 6
                        spacing: 4

                        RowLayout {
                            Layout.fillWidth: true
                            ShadowIconButton {
                                source: "qrc:/icons/chevron-left.svg"
                                toolTipText: qsTr("Previous photo in this pane")
                                accessibleName: toolTipText
                                onClicked: {
                                    view.comparison.activePane = pane.paneIndex
                                    view.comparison.navigatePane(pane.paneIndex, -1)
                                    view.forceActiveFocus()
                                }
                            }
                            Label {
                                Layout.fillWidth: true
                                text: pane.snapshot ? pane.snapshot.title : ""
                                color: Theme.textPrimary
                                horizontalAlignment: Text.AlignHCenter
                                elide: Text.ElideMiddle
                                font.pixelSize: Theme.fontMeta
                            }
                            ShadowIcon {
                                visible: pane.decision.flag === "picked" || pane.decision.flag === "rejected"
                                source: pane.decision.flag === "picked"
                                    ? "qrc:/icons/pick.svg" : "qrc:/icons/reject.svg"
                                color: pane.decision.flag === "picked" ? Theme.warningText : Theme.errorText
                                size: 14
                            }
                            Label {
                                visible: pane.decision.rating > 0
                                text: visible ? qsTr("%L1 ★").arg(pane.decision.rating) : ""
                                color: Theme.warningText
                                font.pixelSize: Theme.fontMeta
                            }
                            ShadowIconButton {
                                source: "qrc:/icons/chevron-right.svg"
                                toolTipText: qsTr("Next photo in this pane")
                                accessibleName: toolTipText
                                onClicked: {
                                    view.comparison.activePane = pane.paneIndex
                                    view.comparison.navigatePane(pane.paneIndex, 1)
                                    view.forceActiveFocus()
                                }
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            Layout.minimumHeight: 160
                            color: Theme.comparisonCanvas
                            clip: true

                            ReviewPreviewViewport {
                                id: preview
                                objectName: pane.paneIndex === 0
                                    ? "ordinaryComparisonLeftImage" : "ordinaryComparisonRightImage"
                                anchors.fill: parent
                                source: pane.snapshot ? pane.snapshot.visualSource : ""
                                autoTransform: pane.snapshot ? pane.snapshot.visualAutoTransform : false
                                progressiveLoading: view.comparison.groupMode
                                selectionKey: view.comparison.frameKey(pane.snapshot)
                                onViewChanged: transform => view.synchronizeView(pane.paneIndex, transform)

                                TapHandler {
                                    onPressedChanged: {
                                        if (pressed) {
                                            view.comparison.activePane = pane.paneIndex
                                            preview.forceActiveFocus()
                                        }
                                    }
                                }
                            }
                            Label {
                                anchors.centerIn: parent
                                visible: !pane.frameReady
                                text: preview.imageFailed ? qsTr("IMAGE LOAD FAILED") : qsTr("LOADING PHOTO…")
                                color: "white"
                                font.pixelSize: Theme.fontMeta
                            }
                        }
                    }
                }
            }
        }

        ListView {
            Layout.fillWidth: true
            Layout.preferredHeight: visible ? 62 : 0
            visible: view.comparison.groupCount > 2 && !view.comparison.showingGroup
            orientation: ListView.Horizontal
            spacing: 5
            clip: true
            model: visible ? view.comparison.groupSnapshots : []
            delegate: Rectangle {
                id: stripPhoto
                required property var modelData
                readonly property bool active: view.comparison.sameIdentity(modelData, view.activePhoto)
                width: 80
                height: 60
                radius: Theme.compactControlRadius
                color: active ? Theme.accentSurface : Theme.panelRaised
                border.color: active ? Theme.accentBorder : Theme.border
                border.width: active ? 2 : 1
                Accessible.role: Accessible.Button
                Accessible.name: modelData.title
                Accessible.onPressAction: activate()

                function activate() {
                    const state = view.comparison
                    if (state.sameIdentity(modelData, state.leftComparisonSnapshot))
                        state.activePane = 0
                    else {
                        state.rightComparisonSnapshot = modelData
                        state.activePane = 1
                    }
                    view.forceActiveFocus()
                }

                Image {
                    anchors.fill: parent
                    anchors.margins: 3
                    source: stripPhoto.modelData.visualSource
                    autoTransform: stripPhoto.modelData.visualAutoTransform
                    asynchronous: true
                    cache: true
                    fillMode: Image.PreserveAspectFit
                    sourceSize: Qt.size(Theme.reviewThumbnailEdge, Theme.reviewThumbnailEdge)
                }
                ShadowIcon {
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.margins: 4
                    visible: view.comparison.decisionFor(stripPhoto.modelData).flag === "picked"
                    source: "qrc:/icons/pick.svg"
                    color: Theme.warningText
                    size: 14
                }
                TapHandler { onTapped: stripPhoto.activate() }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            ShadowIconButton {
                visible: view.comparison.showingGroup && view.comparison.groupCount > view.comparison.pageSize
                source: "qrc:/icons/chevron-left.svg"
                toolTipText: qsTr("Previous page")
                accessibleName: toolTipText
                enabled: view.comparison.pageStart > 0
                onClicked: {
                    view.comparison.selectGroupPhoto(view.comparison.pageStart - view.comparison.pageSize)
                    view.forceActiveFocus()
                }
            }
            ShadowIconButton {
                visible: view.comparison.showingGroup && view.comparison.groupCount > view.comparison.pageSize
                source: "qrc:/icons/chevron-right.svg"
                toolTipText: qsTr("Next page")
                accessibleName: toolTipText
                enabled: view.comparison.pageStart + view.comparison.pageSize < view.comparison.groupCount
                onClicked: {
                    view.comparison.selectGroupPhoto(view.comparison.pageStart + view.comparison.pageSize)
                    view.forceActiveFocus()
                }
            }

            Label {
                Layout.fillWidth: true
                text: view.comparison.localComparisonStatus.length > 0
                    ? view.comparison.localComparisonStatus
                    : view.activePhoto ? view.activePhoto.title : ""
                color: Theme.textMuted
                font.pixelSize: Theme.fontMeta
                elide: Text.ElideMiddle
            }
            ShadowIconButton {
                source: "qrc:/icons/undo.svg"
                toolTipText: qsTr("Undo")
                accessibleName: toolTipText
                enabled: view.review.controller.canUndoDecision && !view.review.controller.decisionBusy
                onClicked: {
                    view.review.controller.undoLastDecision()
                    view.forceActiveFocus()
                }
            }
            ShadowButton {
                objectName: "groupCullingPickButton"
                compact: true
                text: qsTr("Pick (P)")
                enabled: view.canMark
                onClicked: {
                    view.mark("picked")
                    view.forceActiveFocus()
                }
            }
            ShadowButton {
                objectName: "groupCullingDuelButton"
                visible: view.comparison.groupMode
                    && view.duelTargets.length >= 2
                    && view.duelTargets.length <= view.comparison.pageSize
                compact: true
                text: view.review.culling.canResumeGroup(view.duelTargets)
                    ? qsTr("Resume candidate duel") : qsTr("Choose one…")
                enabled: visible
                    && view.duelTargets.every(photo => view.comparison.snapshotReady(photo))
                onClicked: view.review.culling.openGroupArena(view.duelTargets)
            }
            ShadowButton {
                objectName: "groupCullingAlbumButton"
                visible: view.comparison.groupMode
                compact: true
                variant: ShadowButton.Primary
                text: qsTr("Add picks to album (%L1)").arg(view.choices.length)
                enabled: view.choices.length > 0 && !view.choices.some(photo => photo.isRemote)
                    && !view.review.controller.libraryAlbumsBusy
                onClicked: view.review.addTargetsToManualAlbum(view.choices)
            }
        }
    }
}
