import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// Library-side navigation index. Collection, album, import, and comparison
// lifecycles remain independently navigable in their semantic owners.
Rectangle {
    id: sidebar

    required property var workspace
    required property var albumDialogs

    Layout.preferredWidth: 210
    Layout.fillHeight: true
    color: sidebar.workspace.panel

    ColumnLayout {
        anchors.fill: parent
        anchors.leftMargin: Theme.panelPadding
        anchors.rightMargin: Theme.panelPadding
        anchors.topMargin: Theme.panelPadding
        anchors.bottomMargin: Theme.panelPadding
        spacing: 8

        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: 8
            Layout.bottomMargin: 4

            Label {
                Layout.fillWidth: true
                text: qsTranslate("ReviewWorkspace", "Library")
                color: sidebar.workspace.textPrimary
                renderType: Theme.controlTextRenderType
                font.pixelSize: Theme.fontTitle
                font.weight: Font.DemiBold
            }

            ShadowIconButton {
                objectName: "reviewSidebarImportFolder"
                source: "qrc:/icons/add-folder.svg"
                variant: ShadowIconButton.Secondary
                toolTipText: qsTranslate("ReviewWorkspace", "Add Photo Folder…")
                enabled: sidebar.workspace.canChoosePhotoFolder
                onClicked: sidebar.workspace.choosePhotoFolderRequested()
            }
        }

        ReviewSystemCollections {
            Layout.fillWidth: true
            workspace: sidebar.workspace
        }

        ReviewDailyCollection {
            Layout.fillWidth: true
            workspace: sidebar.workspace
        }

        ReviewTravelCollections {
            Layout.fillWidth: true
            workspace: sidebar.workspace
        }

        ReviewAlbumList {
            Layout.fillWidth: true
            workspace: sidebar.workspace
            albumDialogs: sidebar.albumDialogs
        }

        ReviewImportProgressCard {
            Layout.fillWidth: true
            workspace: sidebar.workspace
        }

        ReviewSmartCategoryList {
            Layout.fillWidth: true
            workspace: sidebar.workspace
        }

        ReviewComparisonEvidence {
            Layout.fillWidth: true
            workspace: sidebar.workspace
        }

        Item { Layout.fillHeight: true }
    }
}
