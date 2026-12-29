pragma ComponentBehavior: Bound
pragma Translator: "ReviewWorkspace"

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// A guided 1:1 duel over one temporary candidate draft. One pass finds the
// top preference tier and the photos that lost directly to it; lower-ranked
// photos are deliberately not forced through a complete ordering.
Rectangle {
    id: arena
    objectName: "reviewCullingArena"

    required property var review
    property bool linkedViews: true
    readonly property var results: review.culling.unresolvedCandidates.length > 0
        ? review.culling.tiers.concat([review.culling.unresolvedCandidates]) : review.culling.tiers
    readonly property bool canJudge: leftPane.frameReady && rightPane.frameReady
        && !review.culling.arenaComplete

    visible: review.culling.arenaActive
    enabled: visible
    focus: visible
    color: Theme.window
    z: 6

    onVisibleChanged: {
        if (visible)
            forceActiveFocus()
    }

    function judge(side) {
        if (!canJudge)
            return
        if (side < 0)
            review.culling.chooseLeft()
        else if (side > 0)
            review.culling.chooseRight()
        else
            review.culling.chooseEqual()
        forceActiveFocus()
    }

    Keys.onPressed: event => {
        if (event.key === Qt.Key_Escape)
            review.culling.leaveArena()
        else if (!review.culling.arenaComplete
                 && event.key === Qt.Key_Left)
            judge(-1)
        else if (!review.culling.arenaComplete
                 && event.key === Qt.Key_Right)
            judge(1)
        else if (!review.culling.arenaComplete
                 && event.key === Qt.Key_Equal)
            judge(0)
        else
            return
        event.accepted = true
    }

    component ArenaPhotoPane: Rectangle {
        id: photoPane

        required property var snapshot
        required property string sideLabel
        property alias viewport: arenaImage
        readonly property bool frameReady: arenaImage.imageReady

        radius: Theme.controlRadius
        color: Theme.panelRaised
        border.width: 1
        border.color: Theme.border

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 10
            spacing: 8

            RowLayout {
                Layout.fillWidth: true

                Label {
                    text: photoPane.sideLabel
                    color: Theme.accent
                    font.pixelSize: Theme.fontMeta
                    font.weight: Font.Bold
                }

                Label {
                    Layout.fillWidth: true
                    text: photoPane.snapshot
                        ? String(photoPane.snapshot.title || "") : ""
                    color: Theme.textPrimary
                    horizontalAlignment: Text.AlignRight
                    elide: Text.ElideMiddle
                    font.pixelSize: Theme.fontBody
                    font.weight: Font.Medium
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumHeight: 240
                color: Theme.comparisonCanvas
                border.width: 1
                border.color: Theme.imageBorder
                clip: true

                ReviewPreviewViewport {
                    id: arenaImage
                    anchors.fill: parent
                    anchors.margins: 1
                    source: photoPane.snapshot
                        ? String(photoPane.snapshot.visualSource || "") : ""
                    autoTransform: photoPane.snapshot ? Boolean(photoPane.snapshot.visualAutoTransform) : false
                    progressiveLoading: true
                    selectionKey: photoPane.snapshot
                        ? photoPane.snapshot.photoId + "/" + photoPane.snapshot.representationId
                            + "/" + photoPane.snapshot.visualSource : ""
                }

                Label {
                    anchors.centerIn: parent
                    visible: !arenaImage.imageReady
                    text: arenaImage.imageFailed
                        ? qsTr("IMAGE LOAD FAILED") : qsTr("LOADING PHOTO…")
                    color: arenaImage.imageFailed
                        ? Theme.errorText : Theme.textMuted
                    font.pixelSize: Theme.fontMeta
                    font.weight: Font.DemiBold
                }
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 18
        spacing: 12

        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                Label {
                    text: arena.review.culling.arenaComplete
                        ? arena.review.culling.refinementRound > 0
                            ? qsTr("RUNNER-UP RESULTS")
                            : qsTr("CANDIDATE RESULTS")
                        : arena.review.culling.refinementRound > 0
                            ? qsTr("RUNNER-UP DUEL")
                            : qsTr("CANDIDATE DUEL")
                    color: Theme.textPrimary
                    font.pixelSize: Theme.fontTitle
                    font.weight: Font.DemiBold
                    font.letterSpacing: 1.0
                }

                Label {
                    text: arena.review.culling.arenaComplete
                        ? arena.review.culling.topResults.length > 0
                            ? qsTr("The top choice and its direct runner-up pool are ready. No photo metadata has changed.")
                            : qsTr("No preference recorded. Skipped photos are still undecided.")
                        : qsTr("%L1 of %L2 candidates compared · %L3 decisions")
                            .arg(arena.review.culling.rankedCandidateCount)
                            .arg(arena.review.culling.totalArenaCandidateCount)
                            .arg(arena.review.culling.comparisonCount)
                    color: Theme.textMuted
                    font.pixelSize: Theme.fontMeta
                }
            }

            ShadowButton {
                objectName: "cullingArenaUndoButton"
                compact: true
                text: qsTr("Undo")
                enabled: arena.review.culling.history.length > 0
                onClicked: arena.review.culling.undoLastChoice()
            }

            ShadowCheckBox {
                visible: !arena.review.culling.arenaComplete
                text: qsTr("Link zoom and pan")
                checked: arena.linkedViews
                onToggled: {
                    arena.linkedViews = checked
                    if (checked)
                        rightPane.viewport.applyView(leftPane.viewport.currentView())
                    arena.forceActiveFocus()
                }
            }

            ShadowIconButton {
                source: "qrc:/icons/clear.svg"
                toolTipText: qsTr("Leave the candidate duel")
                accessibleName: toolTipText
                onClicked: arena.review.culling.leaveArena()
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: !arena.review.culling.arenaComplete
            spacing: 12

            ArenaPhotoPane {
                id: leftPane
                objectName: "cullingArenaLeftPane"
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 1
                snapshot: arena.review.culling.currentLeft
                sideLabel: qsTr("CURRENT LEADER")

                Connections {
                    target: leftPane.viewport
                    function onViewChanged(transform) {
                        if (arena.linkedViews)
                            rightPane.viewport.applyView(transform)
                    }
                }
            }

            ArenaPhotoPane {
                id: rightPane
                objectName: "cullingArenaRightPane"
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 1
                snapshot: arena.review.culling.currentRight
                sideLabel: qsTr("CHALLENGER")

                Connections {
                    target: rightPane.viewport
                    function onViewChanged(transform) {
                        if (arena.linkedViews)
                            leftPane.viewport.applyView(transform)
                    }
                }
            }
        }

        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            visible: !arena.review.culling.arenaComplete
            spacing: 8

            ShadowButton {
                objectName: "cullingArenaChooseLeftButton"
                compact: true
                text: qsTr("Choose left")
                enabled: arena.canJudge
                toolTipText: qsTr("Choose the left photo (Left Arrow)")
                onClicked: arena.judge(-1)
            }

            ShadowButton {
                objectName: "cullingArenaChooseEqualButton"
                compact: true
                text: qsTr("Tie (=)")
                enabled: arena.canJudge
                toolTipText: qsTr("Place both photos in the same preference tier")
                onClicked: arena.judge(0)
            }

            ShadowButton {
                objectName: "cullingArenaChooseRightButton"
                compact: true
                text: qsTr("Choose right")
                enabled: arena.canJudge
                toolTipText: qsTr("Choose the right photo (Right Arrow)")
                onClicked: arena.judge(1)
            }

            ShadowButton {
                objectName: "cullingArenaSkipButton"
                compact: true
                text: qsTr("Decide later")
                toolTipText: qsTr("Leave this photo unresolved")
                onClicked: {
                    arena.review.culling.skipCurrent()
                    arena.forceActiveFocus()
                }
            }
        }

        ScrollView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: arena.review.culling.arenaComplete
            clip: true
            contentWidth: availableWidth
            ScrollBar.horizontal.policy: ScrollBar.AlwaysOff

            ColumnLayout {
                width: parent.width
                spacing: 10

                Repeater {
                    model: arena.results

                    delegate: Rectangle {
                        id: resultTier

                        required property int index
                        required property var modelData
                        readonly property bool undecided: index === arena.review.culling.tiers.length
                        readonly property bool topTier: index === 0 && !undecided

                        Layout.fillWidth: true
                        Layout.preferredHeight: 128
                        radius: Theme.controlRadius
                        color: topTier
                            ? Theme.accentSurfaceQuiet : Theme.panelRaised
                        border.width: 1
                        border.color: topTier
                            ? Theme.accent : Theme.border

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 10
                            spacing: 10

                            Label {
                                Layout.preferredWidth: 64
                                text: resultTier.undecided ? qsTr("Undecided")
                                    : resultTier.topTier ? qsTr("TOP PICKS")
                                    : arena.review.culling.refinementRound > 0 && resultTier.index === 1
                                        ? qsTr("Preferred backup") : qsTr("RUNNER-UP POOL")
                                color: resultTier.topTier
                                    ? Theme.accentSelectionText : Theme.textMuted
                                font.pixelSize: Theme.fontMeta
                                font.weight: Font.Bold
                            }

                            ListView {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                orientation: ListView.Horizontal
                                spacing: 8
                                clip: true
                                model: resultTier.modelData

                                delegate: Rectangle {
                                    id: resultPhoto

                                    required property var modelData
                                    width: 150
                                    height: 108
                                    radius: Theme.compactControlRadius
                                    color: Theme.comparisonCanvas
                                    clip: true

                                    Image {
                                        anchors.fill: parent
                                        source: String(resultPhoto.modelData
                                            ? resultPhoto.modelData.visualSource || "" : "")
                                        fillMode: Image.PreserveAspectCrop
                                        asynchronous: true
                                        cache: true
                                        sourceSize.width: 320
                                        sourceSize.height: 240
                                    }

                                    Rectangle {
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.bottom: parent.bottom
                                        height: 28
                                        color: Theme.thumbnailCaptionOverlay

                                        Label {
                                            anchors.fill: parent
                                            anchors.leftMargin: 7
                                            anchors.rightMargin: 7
                                            text: String(resultPhoto.modelData
                                                ? resultPhoto.modelData.title || "" : "")
                                            color: Theme.textPrimary
                                            verticalAlignment: Text.AlignVCenter
                                            elide: Text.ElideRight
                                            font.pixelSize: Theme.fontMeta
                                        }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: arena.review.culling
                                            .selectResult(resultPhoto.modelData)
                                    }

                                    ToolTip.visible: resultHover.hovered
                                    ToolTip.text: qsTr("Return to this photo in the Library")

                                    HoverHandler { id: resultHover }
                                }
                            }
                        }
                    }
                }

                Label {
                    Layout.fillWidth: true
                    visible: arena.review.culling.unresolvedCandidates.length > 0
                    text: qsTr("%L1 skipped candidates remain unresolved.")
                        .arg(arena.review.culling.unresolvedCandidates.length)
                    color: Theme.warningText
                    font.pixelSize: Theme.fontMeta
                }
            }
        }

        RowLayout {
            Layout.alignment: Qt.AlignRight
            visible: arena.review.culling.arenaComplete
            spacing: 8

            ShadowButton {
                objectName: "cullingArenaRefineButton"
                visible: arena.review.culling.canRefineRunnerUps
                text: qsTr("Refine runners-up")
                onClicked: arena.review.culling.refineRunnerUps()
            }

            ShadowButton {
                text: qsTr("Return to Library")
                onClicked: arena.review.culling.leaveArena()
            }

            ShadowButton {
                variant: ShadowButton.Primary
                text: qsTr("View top result")
                enabled: arena.review.culling.topResults.length > 0
                onClicked: arena.review.culling.selectTopResult()
            }

            ShadowButton {
                text: qsTr("Add top picks to album")
                enabled: arena.review.culling.topResults.length > 0
                    && !arena.review.culling.topResults.some(photo => photo.isRemote)
                    && !arena.review.controller.libraryAlbumsBusy
                onClicked: arena.review.addTargetsToManualAlbum(arena.review.culling.topResults)
            }

            ShadowButton {
                variant: ShadowButton.Danger
                text: qsTr("Clear candidates")
                onClicked: arena.review.culling.clearCandidates()
            }
        }
    }
}
