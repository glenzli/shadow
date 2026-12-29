pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// Owns the built-in Library collection projection and selection intents.
ColumnLayout {
    id: collections

    required property var workspace
    readonly property var systemCounts:
        workspace.controller.librarySystemCollectionCounts

    spacing: 3

    Repeater {
        model: [
            {
                id: "all",
                title: qsTranslate("ReviewWorkspace", "All Photos"),
                icon: "qrc:/icons/review-grid.svg",
                count: collections.systemCounts.available ? collections.systemCounts.all
                    : collections.workspace.controller.itemCount
            },
            {
                id: "recent-imports",
                title: qsTranslate("ReviewWorkspace", "Recent Imports"),
                icon: "qrc:/icons/history.svg",
                count: collections.systemCounts.recentImports
            },
            {
                id: "liked",
                title: qsTranslate("ReviewWorkspace", "Liked"),
                icon: "qrc:/icons/heart.svg",
                count: collections.systemCounts.liked
            },
            {
                id: "five-star",
                title: qsTranslate("ReviewWorkspace", "5 Stars"),
                icon: "qrc:/icons/star.svg",
                count: collections.systemCounts.fiveStar
            }
        ]

        delegate: ShadowButton {
            id: collectionRow

            required property var modelData
            readonly property string collectionId: String(modelData.id)

            Layout.fillWidth: true
            compact: true
            variant: ShadowButton.Ghost
            text: String(modelData.title)
            selected: collections.workspace.isSystemCollectionActive(collectionId)
            Accessible.checkable: true
            Accessible.checked: selected
            onClicked: collections.workspace.applySystemCollection(collectionId)

            contentItem: RowLayout {
                spacing: 8

                ShadowIcon {
                    source: String(collectionRow.modelData.icon)
                    color: collectionRow.collectionId === "liked" ? Theme.likeAccent
                        : collectionRow.collectionId === "five-star" ? Theme.labelYellow
                        : collectionRow.resolvedForegroundColor
                    size: 15
                }

                Label {
                    Layout.fillWidth: true
                    text: collectionRow.text
                    color: collectionRow.resolvedForegroundColor
                    renderType: Theme.controlTextRenderType
                    font.pixelSize: Theme.fontBody
                    font.weight: collectionRow.selected ? Font.DemiBold : Font.Medium
                    elide: Text.ElideRight
                }

                Label {
                    objectName: collectionRow.collectionId === "all" ? "allPhotosCount" : ""
                    visible: collectionRow.collectionId === "all" || collections.systemCounts.available
                    text: qsTranslate("ReviewWorkspace", "%L1").arg(collectionRow.modelData.count)
                    color: collectionRow.selected ? Theme.accentSelectionText : Theme.textMuted
                    renderType: Theme.controlTextRenderType
                    font.pixelSize: Theme.fontMeta
                    horizontalAlignment: Text.AlignRight
                }
            }
        }
    }
}
