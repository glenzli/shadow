import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// Owns the selected visual's compact identity and dimensions summary.
ColumnLayout {
    id: summary

    required property var review
    readonly property bool hasSelection: review.selectedPhotoId.length > 0

    function localizedVisualRole(role) {
        switch (String(role).trim().toLowerCase()) {
        case "recipe":
            return qsTranslate("ReviewWorkspace", "RECIPE")
        case "proxy":
            return qsTranslate("ReviewWorkspace", "PROXY")
        default:
            return String(role).toUpperCase()
        }
    }

    spacing: 8

    Label {
        text: qsTranslate("ReviewWorkspace", "Photo")
        color: summary.review.textPrimary
        renderType: Theme.controlTextRenderType
        font.pixelSize: Theme.fontTitle
        font.weight: Font.DemiBold
    }

    Label {
        Layout.fillWidth: true
        text: summary.review.selectedTitle.length > 0
            ? summary.review.selectedTitle
            : qsTranslate("ReviewWorkspace", "Nothing selected")
        color: summary.hasSelection ? summary.review.textPrimary : summary.review.textMuted
        renderType: Theme.controlTextRenderType
        font.pixelSize: Theme.fontBody
        font.weight: summary.hasSelection ? Font.DemiBold : Font.Normal
        elide: Text.ElideRight
    }

    Label {
        Layout.fillWidth: true
        visible: summary.hasSelection && text.length > 0
        text: summary.review.selectedPath
        color: summary.review.textMuted
        renderType: Theme.controlTextRenderType
        font.pixelSize: Theme.fontMeta
        wrapMode: Text.NoWrap
        maximumLineCount: 1
        elide: Text.ElideMiddle
    }

    RowLayout {
        Layout.fillWidth: true
        visible: summary.hasSelection
        spacing: 6

        Label {
            text: summary.review.selectedRole.length > 0
                ? summary.localizedVisualRole(summary.review.selectedRole)
                : qsTranslate("ReviewWorkspace", "PENDING")
            color: summary.review.textPrimary
            font.pixelSize: Theme.fontMeta
            font.weight: Font.Medium
        }

        Rectangle {
            Layout.preferredWidth: 3
            Layout.preferredHeight: 3
            radius: 1.5
            color: summary.review.textMuted
        }

        Label {
            Layout.fillWidth: true
            text: summary.review.selectedWidth > 0
                ? qsTranslate("ReviewWorkspace", "%L1 × %L2")
                    .arg(summary.review.selectedWidth)
                    .arg(summary.review.selectedHeight)
                : "—"
            color: summary.review.textMuted
            font.pixelSize: Theme.fontMeta
        }
    }

    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 1
        visible: summary.hasSelection
        color: summary.review.border
    }
}
