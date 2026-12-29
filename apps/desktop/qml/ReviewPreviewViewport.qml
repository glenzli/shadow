pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Window

// The filmstrip can inspect original pixels without opening an edit session.
// Linked comparison panes keep their bounded display-only previews.
Item {
    id: viewport
    objectName: "reviewPreviewViewport"

    required property url source
    required property bool autoTransform
    required property string selectionKey
    property bool progressiveLoading: false
    property var detailController: null
    property string detailPhotoId: ""
    property string detailPath: ""
    readonly property bool compactPreview: progressiveLoading && String(source).startsWith("image://shadow/visual?")
    readonly property bool detailedImageReady: readyPreviewKey.length > 0
        && readyPreviewKey === selectionKey
    readonly property bool smallImageReady: compactPreview && smallPreview.status === Image.Ready
        && String(smallPreview.source) === String(source)
    readonly property bool fitView: view.fitView
    readonly property real zoomFactor: view.zoomFactor
    readonly property bool imageReady: detailedImageReady || smallImageReady
    readonly property bool imageFailed: !imageReady && preview.status === Image.Error
    readonly property real centerX: view.centerX
    readonly property real centerY: view.centerY
    property bool applyingLinkedView: false
    property var pendingLinkedView: null
    property bool initialized: false
    property url detailedSource: ""
    property string readyPreviewKey: ""
    readonly property size imageBasis: Qt.size(view.imagePixelWidth, view.imagePixelHeight)
    property bool originalGeometryKnown: false
    property bool actualPixelsRequested: false
    property string lastDetailRequest: ""
    readonly property bool canInspectOriginal: detailController !== null && visible
        && detailPhotoId.length > 0 && detailPath.length > 0 && selectionKey.length > 0
    readonly property var originalDetail: detailController ? detailController.viewportDetail : ({})
    readonly property bool matchingDetail: originalDetail.key === selectionKey
    readonly property bool showingOriginalDetail: matchingDetail && original.status === Image.Ready
        && coversVisibleImage(originalDetail)
    readonly property bool originalDetailFailed: matchingDetail
        && (originalDetail.failed || (String(original.source).length > 0 && original.status === Image.Error))
    readonly property bool originalDetailPending: matchingDetail && !originalDetailFailed
        && (originalDetail.busy || (String(original.source).length > 0 && original.status === Image.Loading))
    readonly property real fitZoomFactor: view.fitScale * view.deviceScale

    signal viewChanged(var transform)
    signal originalDetailReleased()

    function scheduleDetailedPreview() {
        if (!initialized)
            return
        detailDelay.stop()
        if (compactPreview)
            detailDelay.restart()
    }

    onSourceChanged: {
        scheduleDetailedPreview()
        originalGeometryKnown = false
        if (String(source).length === 0) {
            detailedSource = ""
            readyPreviewKey = ""
        }
        if (initialized && (!fitView || actualPixelsRequested)) {
            cancelOriginalDetail()
            Qt.callLater(requestOriginalDetail)
        }
    }
    onCompactPreviewChanged: scheduleDetailedPreview()
    onSmallImageReadyChanged: {
        if (smallImageReady && !detailedImageReady && !originalGeometryKnown)
            view.replaceImageGeometry(smallPreview.implicitWidth, smallPreview.implicitHeight)
        if (smallImageReady && initialized && String(detailedSource) !== String(source))
            detailDelay.restart()
    }
    Component.onCompleted: {
        initialized = true
        acceptPreview()
        scheduleDetailedPreview()
    }

    Timer {
        id: detailDelay
        interval: viewport.smallImageReady ? 240 : 420
        onTriggered: viewport.detailedSource = viewport.source
    }

    function acceptPreview() {
        if (preview.status !== Image.Ready || String(preview.source) !== String(source))
            return
        if (!originalGeometryKnown)
            view.replaceImageGeometry(preview.implicitWidth, preview.implicitHeight)
        readyPreviewKey = selectionKey
    }

    function coversVisibleImage(tile) {
        if (!originalGeometryKnown || view.fitView || !tile.source
                || tile.fullWidth !== imageBasis.width || tile.fullHeight !== imageBasis.height)
            return false
        const left = view.normalizedX(0) * imageBasis.width
        const top = view.normalizedY(0) * imageBasis.height
        const right = view.normalizedX(width) * imageBasis.width
        const bottom = view.normalizedY(height) * imageBasis.height
        // The backend places viewports on whole source pixels.
        return left >= tile.x - 0.5 && top >= tile.y - 0.5
            && right <= tile.x + tile.width + 0.5 && bottom <= tile.y + tile.height + 0.5
    }

    function cancelOriginalDetail() {
        lastDetailRequest = ""
        if (detailController && matchingDetail)
            detailController.clearViewportDetail()
    }

    function requestOriginalDetail() {
        if (!initialized || !canInspectOriginal || view.continuousZoomActive
                || (view.fitView && !actualPixelsRequested) || showingOriginalDetail)
            return
        const pixelsPerPoint = originalGeometryKnown ? 1 / view.displayScale : view.deviceScale
        const requestedWidth = originalGeometryKnown
            ? Math.min(imageBasis.width, Math.ceil(width * pixelsPerPoint) + 2)
            : Math.max(1, Math.min(4096, Math.ceil(width * pixelsPerPoint)))
        const requestedHeight = originalGeometryKnown
            ? Math.min(imageBasis.height, Math.ceil(height * pixelsPerPoint) + 2)
            : Math.max(1, Math.min(4096, Math.ceil(height * pixelsPerPoint)))
        if (requestedWidth > 4096 || requestedHeight > 4096) {
            cancelOriginalDetail()
            return
        }
        const request = [view.centerX, view.centerY, requestedWidth, requestedHeight]
        const identity = JSON.stringify(request)
        if (lastDetailRequest === identity)
            return
        lastDetailRequest = identity
        detailController.requestViewportDetail(detailPhotoId, detailPath, selectionKey,
            request[0], request[1], request[2], request[3])
    }

    function acceptOriginalDetail() {
        if (originalDetail.key !== selectionKey || !originalDetail.source
                || view.continuousZoomActive || (view.fitView && !actualPixelsRequested)
                || !canInspectOriginal)
            return
        originalGeometryKnown = true
        view.replaceImageGeometry(originalDetail.fullWidth, originalDetail.fullHeight)
        if (actualPixelsRequested) {
            actualPixelsRequested = false
            view.zoomAt(width / 2, height / 2, 1)
            publishView()
        }
        if (!coversVisibleImage(originalDetail))
            Qt.callLater(requestOriginalDetail)
    }
    onOriginalDetailChanged: acceptOriginalDetail()
    onCanInspectOriginalChanged: {
        if (!canInspectOriginal)
            cancelOriginalDetail()
    }

    function currentView() {
        return { fitView: view.fitView, zoomFactor: view.zoomFactor,
            centerX: view.normalizedX(width / 2), centerY: view.normalizedY(height / 2) }
    }
    function publishView() {
        if (!applyingLinkedView && !view.applyingTransform)
            viewChanged(currentView())
    }
    function applyView(transform) {
        if (!transform)
            return
        // Keep only the latest transform if this pane's preview is still loading.
        pendingLinkedView = imageReady ? null : transform
        if (!imageReady)
            return
        applyingLinkedView = true
        pan.cancelFlick()
        if (transform.fitView) {
            view.reset()
        } else {
            view.zoomAt(width / 2, height / 2, transform.zoomFactor)
            view.place(transform.centerX, transform.centerY, width / 2, height / 2)
        }
        applyingLinkedView = false
    }

    function resetView() {
        const wasInspecting = matchingDetail
        actualPixelsRequested = false
        cancelOriginalDetail()
        pendingLinkedView = null
        view.reset()
        publishView()
        if (wasInspecting)
            originalDetailReleased()
    }
    function zoomAt(x, y, value) {
        if (!detailedImageReady)
            return
        actualPixelsRequested = false
        view.zoomAt(x, y, value)
        publishView()
        requestOriginalDetail()
    }
    function zoomBy(factor) {
        const value = (view.fitView ? fitZoomFactor : view.zoomFactor) * factor
        if (factor < 1 && value <= fitZoomFactor)
            resetView()
        else
            zoomAt(width / 2, height / 2, value)
    }
    function toggleZoom(x, y) {
        if (view.fitView)
            zoomAt(x, y, fitZoomFactor * 2)
        else
            resetView()
    }

    function showActualPixels() {
        lastDetailRequest = ""
        if (canInspectOriginal && !originalGeometryKnown) {
            actualPixelsRequested = true
            requestOriginalDetail()
        } else {
            zoomAt(width / 2, height / 2, 1)
        }
    }

    onSelectionKeyChanged: {
        if (!initialized)
            return
        if (detailController)
            detailController.clearViewportDetail()
        readyPreviewKey = ""
        originalGeometryKnown = false
        detailedSource = ""
        resetView()
        view.replaceImageGeometry(1, 1)
        scheduleDetailedPreview()
    }
    onImageReadyChanged: {
        if (imageReady && pendingLinkedView)
            applyView(pendingLinkedView)
    }
    onVisibleChanged: if (!visible) resetView()
    Keys.onPressed: event => {
        if (event.key === Qt.Key_Plus || event.key === Qt.Key_Equal) {
            zoomBy(1.5)
            event.accepted = true
        } else if (event.key === Qt.Key_Minus) {
            zoomBy(1 / 1.5)
            event.accepted = true
        } else if (event.key === Qt.Key_Escape && (!fitView || actualPixelsRequested)) {
            resetView()
            event.accepted = true
        }
    }

    PrecisionViewportState {
        id: view
        flickable: pan
        deviceScale: viewport.progressiveLoading ? Math.max(1, viewport.Screen.devicePixelRatio) : 1
        // A small embedded raster must not cap the user's intended framing
        // before the level-zero size arrives. Bound provisional zoom to Fit.
        maximumZoom: viewport.canInspectOriginal && !viewport.originalGeometryKnown
            ? Math.max(4, viewport.fitZoomFactor * 16) : 4
    }

    Flickable {
        id: pan
        objectName: "reviewPreviewPan"
        anchors.fill: parent
        clip: true
        contentWidth: view.contentWidth
        contentHeight: view.contentHeight
        boundsBehavior: Flickable.StopAtBounds
        interactive: viewport.imageReady && !view.fitView && !view.continuousZoomActive
        // Only a user's drag/flick publishes position. Layout and linked writes
        // may update content offsets after bindings settle; never echo those.
        onContentXChanged: if (moving) viewport.publishView()
        onContentYChanged: if (moving) viewport.publishView()
        onMovementEnded: {
            viewport.publishView()
            viewport.requestOriginalDetail()
        }
        onWidthChanged: Qt.callLater(viewport.requestOriginalDetail)
        onHeightChanged: Qt.callLater(viewport.requestOriginalDetail)

        Image {
            id: smallPreview
            x: view.imageX
            y: view.imageY
            width: view.imageWidth
            height: view.imageHeight
            source: viewport.compactPreview ? viewport.source : ""
            autoTransform: viewport.autoTransform
            fillMode: Image.Stretch
            asynchronous: true
            cache: true
            visible: viewport.smallImageReady && !viewport.detailedImageReady
            onStatusChanged: if (status === Image.Error && viewport.compactPreview
                                 && String(source) === String(viewport.source))
                viewport.detailedSource = viewport.source
            // The filmstrip asks for this size too, so adjacent photos are often
            // already decoded when the keyboard moves to them.
            sourceSize: Qt.size(Theme.reviewThumbnailEdge, Theme.reviewThumbnailEdge)
        }

        Image {
            id: preview
            objectName: "reviewPreviewImage"
            x: view.imageX
            y: view.imageY
            width: view.imageWidth
            height: view.imageHeight
            source: viewport.compactPreview ? viewport.detailedSource : viewport.source
            autoTransform: viewport.autoTransform
            fillMode: Image.Stretch
            asynchronous: true
            cache: true
            retainWhileLoading: true
            smooth: true
            mipmap: true
            visible: viewport.detailedImageReady
            sourceSize: Qt.size(2048, 2048)
            onStatusChanged: {
                if (status === Image.Error)
                    viewport.readyPreviewKey = ""
                else
                    viewport.acceptPreview()
            }
        }

        Image {
            id: original
            objectName: "reviewOriginalDetailImage"
            x: view.imageX + Number(viewport.originalDetail.x || 0) * view.displayScale
            y: view.imageY + Number(viewport.originalDetail.y || 0) * view.displayScale
            width: Number(viewport.originalDetail.width || 0) * view.displayScale
            height: Number(viewport.originalDetail.height || 0) * view.displayScale
            source: viewport.matchingDetail ? String(viewport.originalDetail.source || "") : ""
            visible: viewport.showingOriginalDetail
            asynchronous: true
            cache: false
            smooth: view.zoomFactor < 1
            fillMode: Image.Stretch
        }
    }

    MouseArea {
        enabled: viewport.imageReady
        acceptedButtons: Qt.LeftButton
        // Keep this inside the Flickable's input filtering so a drag can take
        // over the press while a double click remains a local zoom action.
        parent: pan.contentItem
        x: pan.contentX
        y: pan.contentY
        width: pan.width
        height: pan.height
        onPressed: viewport.forceActiveFocus()
        onDoubleClicked: mouse => viewport.toggleZoom(mouse.x, mouse.y)
    }

    PrecisionCanvasZoomInput {
        anchors.fill: parent
        interactionEnabled: viewport.detailedImageReady && viewport.visible
        toolActive: false
        fitView: view.fitView
        zoomFactor: view.zoomFactor
        fitZoomFactor: viewport.fitZoomFactor
        maximumZoom: view.maximumZoom
        onContinuousZoomStarted: view.beginContinuousZoom()
        onContinuousZoomRequested: (x, y, value) => viewport.zoomAt(x, y, value)
        onContinuousZoomFinished: {
            view.finishContinuousZoom()
            viewport.acceptPreview()
            viewport.acceptOriginalDetail()
            viewport.requestOriginalDetail()
        }
    }

    Rectangle {
        objectName: "reviewDetailStatus"
        anchors.top: zoomControls.bottom
        anchors.right: zoomControls.right
        anchors.topMargin: 6
        width: detailStatusRow.implicitWidth + 18
        height: 30
        radius: Theme.controlRadius
        color: Theme.chrome
        border.width: 1
        border.color: viewport.originalDetailFailed ? Theme.errorBorder : Theme.borderStrong
        visible: viewport.originalDetailPending || viewport.originalDetailFailed || viewport.showingOriginalDetail

        Row {
            id: detailStatusRow
            anchors.centerIn: parent
            spacing: 6

            BusyIndicator {
                anchors.verticalCenter: parent.verticalCenter
                width: 15
                height: 15
                padding: 0
                visible: viewport.originalDetailPending
                running: visible
                palette.dark: Theme.accent
            }

            Label {
                objectName: "reviewDetailStatusText"
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(implicitWidth, Math.max(0, viewport.width - 64))
                text: viewport.showingOriginalDetail ? qsTr("Original detail")
                    : viewport.originalDetailFailed
                        ? qsTranslate("PrecisionWorkspace", "Full-detail viewport unavailable · showing proxy")
                        : qsTr("Loading original detail…")
                color: viewport.originalDetailFailed ? Theme.errorText : Theme.textPrimary
                font.pixelSize: Theme.fontMeta
                font.weight: Font.Medium
                renderType: Theme.controlTextRenderType
                elide: Text.ElideRight
            }
        }
    }

    Rectangle {
        id: zoomControls
        objectName: "reviewPreviewZoomControls"
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.margins: 10
        width: previewCommands.implicitWidth + 12
        height: previewCommands.implicitHeight + 8
        radius: Theme.controlRadius
        color: Theme.chrome
        border.width: 1
        border.color: Theme.border
        visible: viewport.selectionKey.length > 0

        Row {
            id: previewCommands
            anchors.centerIn: parent
            spacing: 8
            ShadowIconButton {
                objectName: "reviewPreviewZoomOut"
                source: "qrc:/icons/zoom-out.svg"
                variant: ShadowIconButton.Ghost
                accessibleName: qsTr("Zoom out preview")
                toolTipText: accessibleName
                enabled: viewport.detailedImageReady && !viewport.fitView
                onClicked: viewport.zoomBy(1 / 1.5)
            }
            ShadowIconButton {
                objectName: "reviewPreviewZoomIn"
                source: "qrc:/icons/zoom-in.svg"
                variant: ShadowIconButton.Ghost
                accessibleName: qsTr("Zoom in preview")
                toolTipText: accessibleName
                enabled: viewport.detailedImageReady
                    && (viewport.fitView ? viewport.fitZoomFactor : viewport.zoomFactor) < view.maximumZoom
                onClicked: viewport.zoomBy(1.5)
            }
            ShadowButton {
                objectName: "reviewPreviewActualSize"
                text: "100%"
                accessibleName: viewport.canInspectOriginal
                    ? qsTr("Show original pixels at 100%") : qsTr("Preview 100%")
                compact: true
                minimumButtonWidth: 54
                variant: ShadowButton.Ghost
                selected: !viewport.fitView && Math.abs(viewport.zoomFactor - 1.0) < 0.001
                    && (!viewport.canInspectOriginal || viewport.originalGeometryKnown)
                toolTipText: viewport.canInspectOriginal
                    ? qsTr("Show original pixels at 100%")
                    : qsTr("Show preview pixels at 100%; use Precision for original detail")
                enabled: viewport.detailedImageReady
                onClicked: viewport.showActualPixels()
            }
            ShadowIconButton {
                objectName: "reviewPreviewFit"
                source: "qrc:/icons/fit-view.svg"
                variant: ShadowIconButton.Ghost
                accessibleName: qsTr("Fit")
                selected: viewport.fitView
                toolTipText: qsTr("Fit preview to window")
                enabled: viewport.detailedImageReady
                onClicked: viewport.resetView()
            }
        }
    }
}
