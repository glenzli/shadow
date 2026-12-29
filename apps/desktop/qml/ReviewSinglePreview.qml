pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls

// One-photo review with a horizontal filmstrip. It consumes the same filtered
// model as the grid, so filtering and curation state stay identical across
// both browsing presentations.
FocusScope {
    id: root
    objectName: "reviewSinglePreview"
    focus: visible

    required property var review
    required property var model

    property bool selectingFromFilmstrip: false
    property int lastPageRequestCount: -1
    property string pendingForwardPhotoId: ""
    property string pendingForwardRepresentationId: ""
    property int pendingForwardSteps: 0
    property bool measureNavigation: false
    property var navigationTiming: null
    property int deferredMovesCompleted: 0
    property int opposingMovePairs: 0
    readonly property bool selectionPreviewReady: heroImage.imageReady
    signal browsingAnchorChanged()

    function browsingEntries() {
        return visible ? review.justifiedReviewLayout.browsingNeighbors(
            review.selectedPhotoId, review.selectedRepresentationId) : []
    }

    function clearPendingForward() {
        pendingForwardSteps = 0
        pendingForwardPhotoId = ""
        pendingForwardRepresentationId = ""
    }

    function maybeLoadMore(force) {
        const controller = review.controller
        if (!visible || !controller.hasMore
                || controller.refreshing || controller.busy
                || controller.loadingMore || controller.comparisonBusy
                || controller.decisionBusy)
            return
        // Keep one screen in reserve when the user is culling near the loaded boundary.
        if (!force && filmstrip.contentX - filmstrip.originX + 2 * filmstrip.width
                < filmstrip.contentWidth)
            return
        // One automatic request per loaded count bounds retries when a page
        // fails or contains no photos admitted by the client-side filter.
        if (!force && lastPageRequestCount === filmstrip.count)
            return
        lastPageRequestCount = filmstrip.count
        controller.loadMore()
    }

    function resumePendingForward() {
        if (pendingForwardSteps === 0)
            return
        if (!visible || review.selectedPhotoId !== pendingForwardPhotoId
                || review.selectedRepresentationId !== pendingForwardRepresentationId) {
            clearPendingForward()
            return
        }
        // A proxy may briefly have no stable row while it inserts the page.
        // Wait for its next signal instead of dropping the keyboard intent.
        if (model.indexOfPhoto(pendingForwardPhotoId,
                pendingForwardRepresentationId) < 0)
            return
        const controller = review.controller
        const layout = review.justifiedReviewLayout
        // Catalog admission can settle before the layout's queued projection sees the page.
        const atEnd = !controller.hasMore && !controller.loadingMore
            && !controller.scanning && !controller.refreshing
            && !layout.navigationProjectionPending()
        const lastTarget = layout.forwardNavigationTarget(
            pendingForwardPhotoId, pendingForwardRepresentationId, pendingForwardSteps)
        if (lastTarget && lastTarget.photoId) {
            const steps = pendingForwardSteps - lastTarget.stepsReached
            if (measureNavigation)
                deferredMovesCompleted += lastTarget.stepsReached
            if (steps === 0 || atEnd) {
                clearPendingForward()
            } else {
                pendingForwardSteps = steps
                pendingForwardPhotoId = String(lastTarget.photoId)
                pendingForwardRepresentationId = String(lastTarget.representationId)
            }
            review.selectAdjacentPhoto(lastTarget)
        } else if (atEnd) {
            clearPendingForward()
        }
        if (pendingForwardSteps > 0 && filmstrip.count !== lastPageRequestCount)
            maybeLoadMore(true)
    }

    function restoreSelection() {
        if (!visible)
            return
        selectInitialPhoto()
        filmstrip.syncCurrentSelection()
    }

    onVisibleChanged: {
        if (visible)
            lastPageRequestCount = -1
        else
            clearPendingForward()
        Qt.callLater(restoreSelection)
        Qt.callLater(maybeLoadMore)
        browsingAnchorChanged()
    }
    onModelChanged: {
        lastPageRequestCount = -1
        clearPendingForward()
        Qt.callLater(restoreSelection)
    }

    // Unhandled arrows bubble here from the filmstrip, preview and zoom/HUD
    // controls, so inspecting a photo never disables continued culling.
    Keys.onPressed: event => {
        if (event.key === Qt.Key_Left || event.key === Qt.Key_Up)
            root.navigate(-1)
        else if (event.key === Qt.Key_Right || event.key === Qt.Key_Down)
            root.navigate(1)
        else
            return
        event.accepted = true
    }

    function selectFilmstripPhoto(photo, modifiers) {
        // Keep the pointer target stationary through successive clicks and the
        // second click of a double-click, including partially visible cards.
        selectingFromFilmstrip = true
        try {
            review.selectPhoto(photo, modifiers)
            filmstrip.currentIndex = model.indexOfPhoto(
                review.selectedPhotoId, review.selectedRepresentationId)
        } finally {
            selectingFromFilmstrip = false
        }
        forceGalleryFocus()
    }

    function forceGalleryFocus() {
        filmstrip.forceActiveFocus()
    }

    function navigate(direction) {
        const controller = review.controller
        if (pendingForwardSteps > 0) {
            if (controller.hasMore || controller.loadingMore || controller.scanning) {
                if (direction < 0) {
                    if (measureNavigation)
                        ++opposingMovePairs
                    if (--pendingForwardSteps === 0)
                        clearPendingForward()
                } else {
                    ++pendingForwardSteps
                    resumePendingForward()
                    if (pendingForwardSteps > 0)
                        maybeLoadMore(true)
                }
                return
            }
            resumePendingForward()
            clearPendingForward()
        }
        const started = measureNavigation ? Date.now() : 0
        const target = review.justifiedReviewLayout.navigationTarget(
            review.selectedPhotoId,
            review.selectedRepresentationId,
            direction,
            0)
        if (!target || String(target.photoId || "").length === 0) {
            if (direction > 0 && review.selectedPhotoId.length > 0
                    && model.indexOfPhoto(review.selectedPhotoId,
                        review.selectedRepresentationId) >= 0
                    && (controller.hasMore || controller.loadingMore || controller.scanning)) {
                pendingForwardPhotoId = review.selectedPhotoId
                pendingForwardRepresentationId = review.selectedRepresentationId
                pendingForwardSteps = 1
                maybeLoadMore(true)
            }
            return
        }
        const projected = measureNavigation ? Date.now() : 0
        clearPendingForward()
        review.selectAdjacentPhoto(target)
        if (measureNavigation)
            navigationTiming = { "projection": projected - started, "selection": Date.now() - projected }
    }

    function selectInitialPhoto() {
        if (review.selectedPhotoId.length > 0 || filmstrip.count === 0)
            return
        if (filmstrip.currentIndex < 0)
            filmstrip.currentIndex = 0
        if (filmstrip.currentItem === null)
            return
        review.selectPhoto(filmstrip.currentItem, 0)
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.photoCanvas
    }

    ReviewPreviewViewport {
        id: heroImage
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: filmstripPanel.top
        anchors.margins: 20
        anchors.bottomMargin: 16
        // This surface stays alive in grid mode; visibility alone does not stop image loading.
        source: root.visible ? root.review.selectedVisualSource : ""
        autoTransform: root.review.selectedVisualAutoTransform
        progressiveLoading: true
        selectionKey: root.review.selectedPhotoId.length > 0
            ? root.review.selectedPhotoId + "/" + root.review.selectedRepresentationId : ""
        detailController: root.review.controller
        detailPhotoId: root.review.selectedPhotoId
        detailPath: root.review.selectedSourceAvailable && !root.review.selectedIsRemote
            ? root.review.selectedPath : ""
        onOriginalDetailReleased: {
            if (visible && canInspectOriginal && root.review.selectedHasFocusObservation) {
                root.review.controller.requestFocusDetail(detailPhotoId, detailPath,
                    root.review.selectedFocusObservationCenterX,
                    root.review.selectedFocusObservationCenterY)
            }
        }

        TapHandler {
            acceptedButtons: Qt.RightButton
            enabled: root.visible && root.review.selectedPhotoId.length > 0
            onTapped: point => {
                const photo = root.review.selectedVisualSnapshot()
                if (!photo)
                    return
                filmMenu.openAt(heroImage, point.position.x, point.position.y, root.review, photo)
            }
        }
    }

    Label {
        anchors.centerIn: heroImage
        visible: root.review.selectedPhotoId.length === 0
        text: qsTr("Select a photo to begin review")
        color: Theme.textMuted
        font.pixelSize: Theme.fontBody
    }

    Rectangle {
        objectName: "singlePhotoMissingSourceBadge"
        anchors.left: heroImage.left
        anchors.bottom: heroImage.bottom
        anchors.leftMargin: 14
        anchors.bottomMargin: 14
        z: 3
        width: missingSourceContents.implicitWidth + 16
        height: 28
        radius: Theme.compactControlRadius
        visible: root.review.selectedPhotoId.length > 0
            && !root.review.selectedSourceAvailable
        color: Theme.warningSurface
        border.width: 1
        border.color: Theme.warningBorder

        Row {
            id: missingSourceContents
            anchors.centerIn: parent
            spacing: 6

            ShadowIcon {
                source: "qrc:/icons/source-missing.svg"
                color: Theme.warningText
                size: 13
            }

            Label {
                text: qsTranslate("ReviewPhotoCard", "ORIGINAL NOT FOUND")
                color: Theme.warningText
                font.pixelSize: Theme.fontMeta
                font.weight: Font.DemiBold
            }
        }
    }

    ReviewDecisionToolbar {
        id: floatingDecisionToolbar
        anchors.right: heroImage.right
        anchors.bottom: filmstripPanel.top
        anchors.rightMargin: 14
        anchors.bottomMargin: 14
        z: 3
        review: root.review
        floating: true
        includeColorLabels: false
        visible: root.review.selectedPhotoId.length > 0
    }

    Rectangle {
        objectName: "filmstripPageStatus"
        anchors.left: heroImage.left
        anchors.bottom: filmstripPanel.top
        anchors.leftMargin: 14
        anchors.bottomMargin: 14
        z: 3
        width: pageStatus.implicitWidth + 20
        height: 30
        radius: Theme.controlRadius
        color: Theme.menuSurface
        border.width: 1
        border.color: Theme.borderStrong
        visible: root.visible && root.review.controller.loadingMore

        Label {
            id: pageStatus
            anchors.centerIn: parent
            text: qsTr("Loading more photos…")
            color: Theme.textPrimary
            font.pixelSize: Theme.fontMeta
        }
    }

    Rectangle {
        id: filmstripPanel
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: 142
        color: Theme.chrome
        border.width: 1
        border.color: Theme.border

        ListView {
            id: filmstrip
            objectName: "reviewFilmstrip"
            anchors.left: scrollPrevious.right
            anchors.right: scrollNext.left
            anchors.top: parent.top
            anchors.bottom: stripPosition.top
            anchors.leftMargin: 8
            anchors.rightMargin: 8
            anchors.topMargin: 10
            anchors.bottomMargin: 14
            orientation: ListView.Horizontal
            spacing: 8
            clip: true
            cacheBuffer: 560
            model: root.model
            focus: true
            keyNavigationEnabled: false
            highlightRangeMode: ListView.NoHighlightRange
            ScrollBar.horizontal: ScrollBar {
                objectName: "filmstripScrollBar"
                policy: ScrollBar.AlwaysOn
                height: 8
                minimumSize: 0.04
                anchors.top: parent.bottom
                anchors.topMargin: 3
            }

            function syncCurrentSelection() {
                if (!root.visible || root.selectingFromFilmstrip)
                    return
                const index = root.model.indexOfPhoto(
                    root.review.selectedPhotoId, root.review.selectedRepresentationId)
                currentIndex = index
                if (index >= 0) {
                    positionViewAtIndex(index, ListView.Contain)
                }
            }

            Component.onCompleted: Qt.callLater(root.restoreSelection)
            onCountChanged: {
                Qt.callLater(root.restoreSelection)
                Qt.callLater(root.resumePendingForward)
                Qt.callLater(root.maybeLoadMore)
            }
            onContentXChanged: Qt.callLater(root.maybeLoadMore)
            onWidthChanged: Qt.callLater(root.maybeLoadMore)
            delegate: Rectangle {
                id: filmCard
                required property string photoId
                required property string representationId
                required property string locationId
                required property string visualHandle
                required property string title
                required property string sourcePath
                required property bool sourceAvailable
                required property bool isRemote
                required property bool remoteOriginalCached
                required property string remotePreviewUnavailableReason
                required property string visualRole
                required property int visualWidth
                required property int visualHeight
                required property string visualSource
                required property bool visualAutoTransform
                required property bool hasMetadata
                required property string cameraMake
                required property string cameraModel
                required property string lensMake
                required property string lensModel
                required property var capturedAtUnixSeconds
                required property real isoSpeed
                required property real exposureTimeSeconds
                required property real apertureFNumber
                required property real focalLengthMm
                required property real focalLength35mm
                required property int rawWidth
                required property int rawHeight
                required property int imageWidth
                required property int imageHeight
                required property bool hasOrientation
                required property int orientation
                required property bool hasCoordinates
                required property real latitude
                required property real longitude
                required property bool hasAltitude
                required property real altitudeMeters
                required property int metadataSchemaVersion
                required property string localBackingPhotoId
                required property string localBackingRepresentationId
                required property int sensorBits
                required property string cfaPattern
                required property string dngVersion
                required property var decisionHeadSequence
                required property string decisionFlag
                required property int decisionRating
                required property bool liked
                required property string colorLabel
                required property bool hasDevelopmentEdits
                required property bool hasTechnicalObservation
                required property int technicalInputWidth
                required property int technicalInputHeight
                required property string technicalPreprocessingVersion
                required property string technicalImplementationVersion
                required property real meanLuma
                required property real p01Luma
                required property real p50Luma
                required property real p99Luma
                required property real nearBlackFraction
                required property real nearWhiteFraction
                required property real laplacianVariance
                required property real edgeEnergy

                readonly property bool selected: root.review.isPhotoSelected(
                    photoId, representationId)
                width: Math.max(84, Math.min(126,
                    visualWidth > 0 && visualHeight > 0
                        ? 86 * visualWidth / visualHeight : 108))
                height: filmstrip.height
                radius: Theme.compactControlRadius
                color: selected ? Theme.accentSurface : Theme.panelRaised
                border.width: 0
                clip: true
                Accessible.role: Accessible.ListItem
                Accessible.name: title
                Accessible.selected: selected

                ShadowRoundedImage {
                    anchors.fill: parent
                    anchors.margins: 4
                    source: root.visible ? filmCard.visualSource : ""
                    autoTransform: filmCard.visualAutoTransform
                    radius: filmCard.radius
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: true
                    smooth: true
                    mipmap: true
                    requestedSourceSize: Qt.size(Theme.reviewThumbnailEdge, Theme.reviewThumbnailEdge)
                }

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: parent.top
                    anchors.topMargin: 5
                    width: 7
                    height: 7
                    radius: width / 2
                    visible: filmCard.colorLabel !== "none"
                    color: Theme.colorLabel(filmCard.colorLabel)
                }

                ReviewPhotoAffinity {
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.rightMargin: 10
                    anchors.topMargin: 9
                    liked: filmCard.liked
                    showRating: false
                    iconSize: 12
                }

                Rectangle {
                    anchors.left: parent.left
                    anchors.bottom: parent.bottom
                    anchors.leftMargin: 5
                    anchors.bottomMargin: 5
                    width: 22
                    height: 22
                    radius: Theme.compactControlRadius
                    visible: !filmCard.sourceAvailable
                    color: Theme.warningSurface
                    border.width: 1
                    border.color: Theme.warningBorder

                    ShadowIcon {
                        anchors.centerIn: parent
                        source: "qrc:/icons/source-missing.svg"
                        color: Theme.warningText
                        size: 12
                    }
                }

                ReviewPhotoAffinity {
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.rightMargin: 5
                    anchors.bottomMargin: 5
                    liked: false
                    rating: filmCard.decisionRating
                    showLike: false
                    floating: true
                    iconSize: 8
                }

                Rectangle {
                    anchors.fill: parent
                    radius: filmCard.radius
                    color: Theme.transparent
                    objectName: "filmstripSelectionOutline"
                    border.width: filmCard.selected ? 3 : 1
                    border.color: filmCard.selected
                        ? Theme.accent : Theme.border
                }

                MouseArea {
                    id: filmMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onClicked: mouse => {
                        if (mouse.button !== Qt.RightButton || !filmCard.selected)
                            root.selectFilmstripPhoto(filmCard,
                                mouse.button === Qt.RightButton ? Qt.NoModifier : mouse.modifiers)
                        else
                            root.forceGalleryFocus()
                        if (mouse.button === Qt.RightButton) {
                            filmMenu.openAt(filmMouse, mouse.x, mouse.y, root.review,
                                root.review.snapshotForCard(filmCard))
                        }
                    }
                    onDoubleClicked: mouse => {
                        if (mouse.button !== Qt.LeftButton)
                            return
                        root.selectFilmstripPhoto(filmCard, 0)
                        root.review.openSelectedPhoto()
                    }
                }
            }
        }

        ShadowIconButton {
            id: scrollPrevious
            objectName: "filmstripScrollPrevious"
            anchors.left: parent.left
            anchors.leftMargin: 8
            anchors.verticalCenter: filmstrip.verticalCenter
            source: "qrc:/icons/chevron-down.svg"
            rotation: 90
            toolTipText: qsTr("Scroll filmstrip left")
            enabled: filmstrip.contentX > filmstrip.originX + 1
            focusPolicy: Qt.TabFocus
            onClicked: filmstrip.flick(900, 0)
        }

        ShadowIconButton {
            id: scrollNext
            objectName: "filmstripScrollNext"
            anchors.right: parent.right
            anchors.rightMargin: 8
            anchors.verticalCenter: filmstrip.verticalCenter
            source: "qrc:/icons/chevron-down.svg"
            rotation: -90
            toolTipText: qsTr("Scroll filmstrip right")
            enabled: filmstrip.contentX + filmstrip.width
                < filmstrip.originX + filmstrip.contentWidth - 1
                || root.review.controller.hasMore
            focusPolicy: Qt.TabFocus
            onClicked: {
                filmstrip.flick(-900, 0)
                root.maybeLoadMore(true)
            }
        }

        Label {
            id: stripPosition
            objectName: "filmstripPosition"
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 6
            text: String(root.review.selectionOutsideLoadedRangeMessage || "")
                || qsTr("%1 / %2 photos").arg(Math.max(0, filmstrip.currentIndex + 1))
                    .arg(String(filmstrip.count) + (root.review.controller.hasMore ? "+" : ""))
            color: Theme.textSecondary
            font.pixelSize: Theme.fontMeta
        }
    }

    ReviewPhotoContextMenu {
        id: filmMenu
        objectName: "filmstripPhotoContextMenu"
        onClosed: if (root.visible) root.forceGalleryFocus()
        onSmartCategoryCorrectionRequested: filmFeedback.openFor(
            root, root.review, filmMenu.photoId,
            String(filmMenu.photoSnapshot.representationId || ""), filmMenu.photoTitle)
    }

    ReviewSmartCategoryFeedbackPopup { id: filmFeedback }

    Component.onDestruction: filmMenu.releaseOwner(root)

    Connections {
        target: root.model
        function onRowsRemoved() {
            Qt.callLater(function() {
                if (root.pendingForwardPhotoId.length > 0
                        && root.model.indexOfPhoto(root.pendingForwardPhotoId,
                            root.pendingForwardRepresentationId) < 0)
                    root.clearPendingForward()
            })
        }
        function onRowsInserted() {
            Qt.callLater(root.resumePendingForward)
        }
        function onModelReset() {
            root.clearPendingForward()
            root.lastPageRequestCount = -1
            Qt.callLater(root.restoreSelection)
            Qt.callLater(root.maybeLoadMore)
        }
        function onLayoutChanged() { Qt.callLater(root.restoreSelection) }
    }

    Connections {
        target: root.review.justifiedReviewLayout
        function onRowsInserted() { Qt.callLater(root.resumePendingForward) }
        function onDataChanged() { Qt.callLater(root.resumePendingForward) }
        function onModelReset() { Qt.callLater(root.resumePendingForward) }
    }

    Connections {
        target: root.review.controller
        function onLoadingMoreChanged() {
            if (!root.review.controller.loadingMore)
                Qt.callLater(root.resumePendingForward)
        }
        function onHasMoreChanged() {
            Qt.callLater(root.resumePendingForward)
            Qt.callLater(root.maybeLoadMore)
        }
        function onScanningChanged() {
            Qt.callLater(root.resumePendingForward)
            Qt.callLater(root.maybeLoadMore)
        }
        function onRefreshingChanged() {
            Qt.callLater(root.resumePendingForward)
            Qt.callLater(root.maybeLoadMore)
        }
        function onBusyChanged() { Qt.callLater(root.maybeLoadMore) }
        function onComparisonStateChanged() { Qt.callLater(root.maybeLoadMore) }
        function onDecisionStateChanged() { Qt.callLater(root.maybeLoadMore) }
    }

    Connections {
        target: root.review
        function onSelectedPhotoIdChanged() {
            root.browsingAnchorChanged()
            if (root.pendingForwardPhotoId.length > 0
                    && root.review.selectedPhotoId !== root.pendingForwardPhotoId)
                root.clearPendingForward()
            if (!root.selectingFromFilmstrip)
                Qt.callLater(filmstrip.syncCurrentSelection)
        }
        function onSelectedRepresentationIdChanged() {
            root.browsingAnchorChanged()
            if (root.pendingForwardRepresentationId.length > 0
                    && root.review.selectedRepresentationId
                        !== root.pendingForwardRepresentationId)
                root.clearPendingForward()
            if (!root.selectingFromFilmstrip)
                Qt.callLater(filmstrip.syncCurrentSelection)
        }
    }
}
