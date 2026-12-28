pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Layouts

Item {
    id: card

    required property var workspace
    required property var entry
    required property bool inViewport
    property bool upgradePreview: false
    readonly property int captionHeight: 48
    readonly property int surfaceRadius: 9

    readonly property string photoId: String(entry.photoId || "")
    readonly property string representationId: String(entry.representationId || "")
    readonly property int representationCount: Number(entry.representationCount || 1)
    readonly property int sourceLocationCount: Number(entry.sourceLocationCount || 1)
    readonly property bool hasRawRepresentation: Boolean(entry.hasRawRepresentation)
    readonly property bool hasRasterRepresentation: Boolean(entry.hasRasterRepresentation)
    readonly property string locationId: String(entry.locationId || "")
    readonly property string visualHandle: String(entry.visualHandle || "")
    readonly property var decisionHeadSequence: entry.decisionHeadSequence || 0
    readonly property string decisionFlag: String(entry.decisionFlag || "unflagged")
    readonly property int decisionRating: Number(entry.decisionRating || 0)
    readonly property bool liked: Boolean(entry.liked)
    readonly property string colorLabel: String(entry.colorLabel || "none")
    readonly property bool hasDevelopmentEdits: Boolean(entry.hasDevelopmentEdits)
    readonly property string title: String(entry.title || "")
    readonly property string sourcePath: String(entry.sourcePath || "")
    readonly property bool sourceAvailable: entry.sourceAvailable === undefined
        ? true : Boolean(entry.sourceAvailable)
    readonly property bool isRemote: Boolean(entry.isRemote)
    readonly property bool remoteOriginalCached: Boolean(entry.remoteOriginalCached)
    readonly property string remoteConnectionId:
        String(entry.remoteConnectionId || "")
    readonly property string remotePreviewUnavailableReason:
        String(entry.remotePreviewUnavailableReason || "")
    readonly property string visualRole: String(entry.visualRole || "")
    readonly property int visualWidth: Number(entry.visualWidth || 0)
    readonly property int visualHeight: Number(entry.visualHeight || 0)
    readonly property string visualSource: String(entry.visualSource || "")
    readonly property bool visualAutoTransform: Boolean(entry.visualAutoTransform)
    readonly property string localBackingPhotoId:
        String(entry.localBackingPhotoId || "")
    readonly property string localBackingRepresentationId:
        String(entry.localBackingRepresentationId || "")
    readonly property bool visualLoadFailed: thumbnail.status === Image.Error
    readonly property bool awaitingImportPreview: !isRemote && sourceAvailable
        && visualSource.length === 0 && workspace.controller.scanning
    readonly property bool remotePreviewUnavailable: isRemote
        && (visualSource.length === 0 || visualLoadFailed)
    readonly property bool remoteServerOffline: isRemote
        && remoteConnectionId.length > 0
        && workspace.remoteLibraryConnectionOffline(remoteConnectionId)
    readonly property bool hasMetadata: Boolean(entry.hasMetadata)
    readonly property int metadataSchemaVersion:
        Number(entry.metadataSchemaVersion || 0)
    readonly property string cameraMake: String(entry.cameraMake || "")
    readonly property string cameraModel: String(entry.cameraModel || "")
    readonly property string lensMake: String(entry.lensMake || "")
    readonly property string lensModel: String(entry.lensModel || "")
    readonly property var capturedAtUnixSeconds: entry.capturedAtUnixSeconds || 0
    readonly property real isoSpeed: Number(entry.isoSpeed || 0)
    readonly property real exposureTimeSeconds: Number(entry.exposureTimeSeconds || 0)
    readonly property real apertureFNumber: Number(entry.apertureFNumber || 0)
    readonly property real focalLengthMm: Number(entry.focalLengthMm || 0)
    readonly property real focalLength35mm: Number(entry.focalLength35mm || 0)
    readonly property int rawWidth: Number(entry.rawWidth || 0)
    readonly property int rawHeight: Number(entry.rawHeight || 0)
    readonly property int imageWidth: Number(entry.imageWidth || 0)
    readonly property int imageHeight: Number(entry.imageHeight || 0)
    readonly property bool hasOrientation: Boolean(entry.hasOrientation)
    readonly property int orientation: Number(entry.orientation || 0)
    readonly property bool hasCoordinates: Boolean(entry.hasCoordinates)
    readonly property real latitude: Number(entry.latitude || 0)
    readonly property real longitude: Number(entry.longitude || 0)
    readonly property bool hasAltitude: Boolean(entry.hasAltitude)
    readonly property real altitudeMeters: Number(entry.altitudeMeters || 0)
    readonly property int sensorBits: Number(entry.sensorBits || 0)
    readonly property string cfaPattern: String(entry.cfaPattern || "")
    readonly property string dngVersion: String(entry.dngVersion || "")
    readonly property bool hasTechnicalObservation: Boolean(entry.hasTechnicalObservation)
    readonly property int technicalInputWidth: Number(entry.technicalInputWidth || 0)
    readonly property int technicalInputHeight: Number(entry.technicalInputHeight || 0)
    readonly property string technicalPreprocessingVersion: String(entry.technicalPreprocessingVersion || "")
    readonly property string technicalImplementationVersion: String(entry.technicalImplementationVersion || "")
    readonly property real meanLuma: Number(entry.meanLuma || 0)
    readonly property real p01Luma: Number(entry.p01Luma || 0)
    readonly property real p50Luma: Number(entry.p50Luma || 0)
    readonly property real p99Luma: Number(entry.p99Luma || 0)
    readonly property real nearBlackFraction: Number(entry.nearBlackFraction || 0)
    readonly property real nearWhiteFraction: Number(entry.nearWhiteFraction || 0)
    readonly property real laplacianVariance: Number(entry.laplacianVariance || 0)
    readonly property real edgeEnergy: Number(entry.edgeEnergy || 0)
    readonly property bool selected:
        workspace.isPhotoSelected(photoId, representationId)
    readonly property bool smartCategoryUncertain: {
        const revision = workspace.smartCategoryController.uncertaintyRevision
        return revision >= 0 && workspace.smartCategoryController.isUncertain(
            photoId, representationId)
    }

    function remotePreviewStatusText() {
        switch (remotePreviewUnavailableReason) {
        case "decoder_capability_missing":
            return qsTr("PRIVATE RAW PREVIEW UNAVAILABLE")
        default:
            return qsTr("REMOTE PREVIEW UNAVAILABLE")
        }
    }

    signal contextMenuRequested(Item anchor, real localX, real localY, var snapshot)
    signal categoryCorrectionRequested(Item anchor, var snapshot)

    Accessible.role: Accessible.ListItem
    Accessible.name: title
    Accessible.selected: selected

    RectangularShadow {
        x: 5
        y: 5
        width: parent.width - 10
        height: parent.height - 10
        offset: Qt.vector2d(0, 2)
        radius: card.surfaceRadius
        blur: 12
        spread: -2
        color: Theme.shadowSoft
        opacity: card.selected ? 0.9 : cardMouse.containsMouse ? 0.35 : 0.0
        cached: true

        Behavior on opacity {
            NumberAnimation { duration: 120 }
        }
    }

    Rectangle {
        id: cardSurface
        anchors.fill: parent
        anchors.margins: 0
        radius: card.surfaceRadius
        clip: true
        color: Theme.panelRaised
        border.width: 0
        scale: cardMouse.pressed ? 0.995 : 1.0

        Behavior on scale {
            NumberAnimation { duration: 80 }
        }

        ShadowRoundedImage {
            id: thumbnail
            objectName: "reviewPhotoThumbnail"
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.bottom: caption.top
            anchors.bottomMargin: -card.surfaceRadius
            source: card.inViewport || card.isRemote ? card.visualSource : ""
            autoTransform: card.visualAutoTransform
            radius: card.surfaceRadius
            // During import a new visual can arrive in a card with provisional
            // geometry. Show the complete composition until the grid reflows.
            fillMode: card.workspace.controller.scanning
                ? Image.PreserveAspectFit : Image.PreserveAspectCrop
            asynchronous: true
            cache: true
            // This delegate belongs to one photo and representation. Keep its
            // current pixels while a newer preview for the same card loads.
            retainWhileLoading: true
            smooth: true
            mipmap: true
            requestedSourceSize: card.isRemote ? Qt.size(640, 640)
                : Qt.size(Theme.reviewThumbnailEdge, Theme.reviewThumbnailEdge)
            opacity: card.sourceAvailable ? 1.0 : 0.46

            Behavior on opacity {
                NumberAnimation { duration: 120 }
            }
        }

        Loader {
            id: largerThumbnail
            anchors.fill: thumbnail
            active: card.upgradePreview && !card.isRemote && thumbnail.status === Image.Ready
            asynchronous: true
            visible: item !== null && item.status === Image.Ready
            sourceComponent: ShadowRoundedImage {
                source: card.visualSource
                autoTransform: card.visualAutoTransform
                radius: thumbnail.radius
                fillMode: thumbnail.fillMode
                requestedSourceSize: Qt.size(320, 320)
                opacity: thumbnail.opacity
            }
        }

        Rectangle {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.topMargin: 12
            anchors.leftMargin: 12
            width: 9
            height: 9
            radius: width / 2
            visible: card.colorLabel !== "none"
            color: Theme.colorLabel(card.colorLabel)
        }

        Rectangle {
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.topMargin: 10
            anchors.rightMargin: 10
            width: 24
            height: 24
            radius: Theme.compactControlRadius
            visible: card.decisionFlag !== "unflagged"
            color: card.decisionFlag === "picked"
                ? Theme.successSurface : Theme.dangerSurface
            border.color: card.decisionFlag === "picked"
                ? Theme.successBorder : Theme.dangerBorder

            ShadowIcon {
                anchors.centerIn: parent
                source: card.decisionFlag === "picked"
                    ? "qrc:/icons/pick.svg" : "qrc:/icons/reject.svg"
                color: card.decisionFlag === "picked"
                    ? Theme.successText : Theme.dangerText
                size: 14
            }
        }

        Rectangle {
            id: noVisualPlaceholder
            anchors.fill: thumbnail
            visible: card.visualSource.length === 0 || card.visualLoadFailed
            color: Theme.surfaceSubtle
            opacity: card.sourceAvailable ? 1.0 : 0.46

            Column {
                anchors.centerIn: parent
                spacing: 8
                ReviewRemoteSourceIndicator {
                    anchors.horizontalCenter: parent.horizontalCenter
                    visible: card.remoteServerOffline
                    cached: card.remoteOriginalCached
                    offline: true
                    iconSize: 28
                }
                Label {
                    anchors.horizontalCenter: parent.horizontalCenter
                    visible: !card.remoteServerOffline
                    text: "RAW"
                    color: Theme.rawPlaceholderText
                    font.pixelSize: Theme.fontHero
                    font.weight: Font.DemiBold
                    font.letterSpacing: 2
                }
                Label {
                    width: Math.min(180, card.width - 28)
                    text: card.remoteServerOffline
                        ? qsTr("SERVER OFFLINE")
                        : card.isRemote
                        && (card.remotePreviewUnavailableReason.length > 0
                            || card.visualLoadFailed)
                        ? card.remotePreviewStatusText()
                        : card.awaitingImportPreview
                            ? qsTr("PREVIEW PENDING") : qsTr("NO VISUAL")
                    color: Theme.textMuted
                    font.pixelSize: Theme.fontCaption
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                }
            }
        }

        Rectangle {
            anchors.fill: thumbnail
            visible: card.isRemote
                && card.workspace.controller.remoteLibraryMaterializingPhotoId
                    === card.photoId
            color: Theme.busyOverlay

            Column {
                anchors.centerIn: parent
                spacing: 8

                BusyIndicator {
                    anchors.horizontalCenter: parent.horizontalCenter
                    running: parent.parent.visible
                    width: 30
                    height: 30
                }

                Label {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: qsTr("DOWNLOADING RAW")
                    color: Theme.textPrimary
                    font.pixelSize: Theme.fontMeta
                    font.weight: Font.DemiBold
                }
            }
        }

        Rectangle {
            id: caption
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: card.captionHeight
            z: 1
            topLeftRadius: 0
            topRightRadius: 0
            bottomLeftRadius: card.surfaceRadius
            bottomRightRadius: card.surfaceRadius
            color: card.selected
                ? Theme.accentSelectionSurface : Theme.thumbnailCaptionOverlay

            Rectangle {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                width: 3
                height: 24
                radius: 1.5
                visible: card.selected
                color: Theme.accent
            }

            Column {
                anchors.left: parent.left
                anchors.right: cardMetadata.left
                anchors.verticalCenter: parent.verticalCenter
                anchors.leftMargin: 9
                spacing: 2
                Label {
                    width: parent.width
                    text: card.title
                    color: Theme.textPrimary
                    elide: Text.ElideRight
                    font.pixelSize: Theme.fontSection
                }
                Label {
                    text: card.visualWidth > 0
                        ? qsTr("%L1 × %L2").arg(card.visualWidth)
                            .arg(card.visualHeight) : "—"
                    color: Theme.textMuted
                    font.pixelSize: Theme.fontCaption
                }
            }

            ColumnLayout {
                id: cardMetadata
                anchors.right: parent.right
                anchors.rightMargin: 9
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2

                RowLayout {
                    Layout.alignment: Qt.AlignRight
                    spacing: 6

                    ReviewRemoteSourceIndicator {
                        objectName: "cardCaptionRemoteSourceIndicator"
                        visible: card.isRemote
                        cached: card.remoteOriginalCached
                        offline: card.remoteServerOffline
                        iconSize: 13
                    }

                    Label {
                        visible: card.representationCount > 1
                            && card.hasRawRepresentation
                            && card.hasRasterRepresentation
                        text: "RAW+JPEG"
                        color: Theme.textMuted
                        font.pixelSize: Theme.fontMicro
                        font.weight: Font.DemiBold
                        Accessible.name: qsTr("RAW and JPEG representations")
                    }

                    RowLayout {
                        visible: card.sourceLocationCount > 1
                        spacing: 2

                        ShadowIcon {
                            source: "qrc:/icons/source-stack.svg"
                            color: Theme.textSecondary
                            size: 12
                        }

                        Label {
                            text: card.sourceLocationCount
                            color: Theme.textSecondary
                            font.pixelSize: Theme.fontCaption
                            font.weight: Font.DemiBold
                        }

                        Accessible.name: qsTr("%L1 source locations")
                            .arg(card.sourceLocationCount)
                    }

                    ShadowIcon {
                        objectName: "cardCaptionMissingSourceIndicator"
                        visible: !card.sourceAvailable
                        source: "qrc:/icons/source-missing.svg"
                        color: Theme.warningText
                        size: 13
                        Accessible.name: qsTr("Original file not found")
                    }

                    ReviewPhotoAffinity {
                        objectName: "cardCaptionLikeIndicator"
                        liked: card.liked
                        showRating: false
                        iconSize: 12
                    }

                    ShadowIcon {
                        objectName: "cardCaptionEditedIndicator"
                        visible: card.hasDevelopmentEdits
                        source: "qrc:/icons/edit.svg"
                        color: Theme.accent
                        size: 13
                    }
                }

                ReviewPhotoAffinity {
                    Layout.alignment: Qt.AlignRight
                    liked: false
                    rating: card.decisionRating
                    showLike: false
                    iconSize: 8
                }
            }
        }

        MouseArea {
            id: cardMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: mouse => {
                card.workspace.focusGallery()
                const preserveSelection = mouse.button === Qt.RightButton
                    && card.selected
                if (!preserveSelection)
                    card.workspace.selectPhoto(card,
                        mouse.button === Qt.RightButton ? Qt.NoModifier : mouse.modifiers)
                if (mouse.button === Qt.RightButton) {
                    card.contextMenuRequested(cardMouse, mouse.x, mouse.y,
                        card.workspace.snapshotForCard(card))
                }
            }
            onDoubleClicked: mouse => {
                if (mouse.button !== Qt.LeftButton)
                    return
                card.workspace.selectPhoto(card, 0)
                card.workspace.galleryPresentation
                    = ReviewWorkspace.SinglePhotoFilmstrip
            }
        }

        ShadowIconButton {
            id: smartCorrectionButton
            anchors.right: parent.right
            anchors.bottom: caption.top
            anchors.rightMargin: 9
            anchors.bottomMargin: 8
            buttonSize: 26
            iconSize: 14
            z: 4
            visible: card.workspace.smartCategoryController.hasPublishedResults
                && (card.smartCategoryUncertain
                    || cardMouse.containsMouse || card.selected
                    || smartCorrectionButton.hovered)
            opacity: visible ? 1.0 : 0.0
            source: "qrc:/icons/tag.svg"
            variant: ShadowIconButton.Secondary
            selected: card.smartCategoryUncertain
            selectedSurfaceColor: Theme.warningSurface
            selectedHoverSurfaceColor: Theme.warningSurface
            selectedPressedSurfaceColor: Theme.warningSurface
            selectedOutlineColor: Theme.warningBorder
            selectedIconColor: Theme.warningText
            toolTipText: card.smartCategoryUncertain
                ? qsTr("Smart category needs review")
                : qsTr("Correct smart categories")
            accessibleName: toolTipText
            onClicked: {
                card.workspace.selectPhoto(card, 0)
                card.categoryCorrectionRequested(smartCorrectionButton,
                    card.workspace.snapshotForCard(card))
            }

            Behavior on opacity { NumberAnimation { duration: 100 } }
        }
    }

    Rectangle {
        anchors.fill: parent
        anchors.margins: 0
        z: 2
        radius: card.surfaceRadius
        color: Theme.transparent
        border.width: card.selected ? 3 : 0
        border.color: card.selected ? Theme.accent : Theme.border
    }
}
