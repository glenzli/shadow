pragma ComponentBehavior: Bound
pragma Translator: PrecisionWorkspace

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ColumnLayout {
    id: root
    required property var editor
    readonly property var controller: editor.subjectEmphasis
    Layout.fillWidth: true
    Layout.leftMargin: 12
    Layout.rightMargin: 12
    Layout.topMargin: 4
    Layout.bottomMargin: 4
    spacing: 8

    RowLayout {
        Layout.fillWidth: true
        spacing: 8
        Label {
            Layout.fillWidth: true
            text: qsTr("Assisted editing")
            color: Theme.textPrimary
            font.pixelSize: Theme.fontSection
            font.weight: Font.DemiBold
        }
        PrecisionAutoStart { editor: root.editor }
        ShadowIconButton {
            objectName: "analyzeSubjectEmphasis"
            source: root.controller.automaticAvailable ? "qrc:/icons/scopes.svg" : "qrc:/icons/crop.svg"
            visible: !root.controller.active
            accessibleName: root.controller.automaticAvailable ? qsTr("Subject emphasis") : qsTr("Draw subject box")
            toolTipText: root.controller.automaticAvailable
                ? accessibleName + "\n" + qsTr("Select the subject and preview a local adjustment.")
                : accessibleName
            enabled: root.editor.active && !root.editor.stateBusy && !root.controller.busy
            onClicked: {
                root.detailsOpen = false
                query.clear()
                root.controller.analyze()
            }
        }
        ShadowIconButton {
            objectName: "subjectEmphasisStartGuided"
            source: "qrc:/icons/crop.svg"
            visible: root.controller.automaticAvailable && !root.controller.active
            accessibleName: qsTr("Draw subject box")
            toolTipText: accessibleName
            enabled: root.editor.active && !root.editor.stateBusy && !root.controller.busy
            onClicked: {
                root.detailsOpen = false
                query.clear()
                root.controller.startGuided()
            }
        }
    }
    Label {
        Layout.fillWidth: true
        visible: root.controller.status.length > 0
        text: root.controller.status
        wrapMode: Text.Wrap
        color: Theme.textSecondary
        font.pixelSize: Theme.fontMeta
        textFormat: Text.PlainText
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 4
        visible: root.controller.active
        enabled: !root.controller.selectionBusy
        ShadowIconButton {
            objectName: "subjectEmphasisBoxMode"
            source: "qrc:/icons/crop.svg"
            accessibleName: qsTr("Draw subject box")
            toolTipText: accessibleName
            selected: root.controller.promptMode === 1
            onClicked: root.controller.promptMode = selected ? 0 : 1
        }
        ShadowIconButton {
            objectName: "subjectEmphasisIncludeMode"
            source: "qrc:/icons/mask-add.svg"
            accessibleName: qsTr("Add include points")
            toolTipText: accessibleName
            selected: root.controller.promptMode === 2
            onClicked: root.controller.promptMode = selected ? 0 : 2
        }
        ShadowIconButton {
            objectName: "subjectEmphasisExcludeMode"
            source: "qrc:/icons/mask-subtract.svg"
            accessibleName: qsTr("Add exclude points")
            toolTipText: accessibleName
            selected: root.controller.promptMode === 3
            onClicked: root.controller.promptMode = selected ? 0 : 3
        }
        ShadowIconButton {
            source: "qrc:/icons/clear.svg"
            accessibleName: qsTr("Clear box and points")
            toolTipText: accessibleName
            enabled: root.controller.hasPrompts
            onClicked: root.controller.clearPrompts()
        }
        Item { Layout.fillWidth: true }
        ShadowButton {
            objectName: "subjectEmphasisRefine"
            compact: true
            text: qsTr("Update mask")
            enabled: root.controller.canRefine
            onClicked: root.controller.refine()
        }
    }
    Label {
        Layout.fillWidth: true
        visible: root.controller.active && root.controller.promptMode > 0
        text: root.controller.promptMode === 1 ? qsTr("Drag around the subject.")
              : root.controller.promptMode === 2 ? qsTr("Click areas to include, then update the mask.")
              : qsTr("Click areas to exclude, then update the mask.")
        wrapMode: Text.Wrap
        color: Theme.textMuted
        font.pixelSize: Theme.fontMeta
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 8
        visible: root.controller.active && root.controller.hasMask
        ShadowButton {
            objectName: "subjectEmphasisMaskToggle"
            compact: true
            variant: root.controller.showMask ? ShadowButton.Secondary : ShadowButton.Ghost
            text: qsTr("Show mask")
            onClicked: root.controller.showMask = !root.controller.showMask
        }
        ShadowButton {
            objectName: "subjectEmphasisPreviewToggle"
            compact: true
            variant: ShadowButton.Ghost
            visible: root.controller.hasAdjustment
            enabled: root.controller.previewSource.length > 0
            text: root.controller.previewEnabled ? qsTr("Before") : qsTr("Show adjustment")
            onClicked: root.controller.previewEnabled = !root.controller.previewEnabled
        }
        Item { Layout.fillWidth: true }
    }
    ShadowSlider {
        objectName: "subjectEmphasisStrength"
        Layout.fillWidth: true
        visible: root.controller.hasAdjustment || root.controller.applied
        label: qsTr("Strength")
        from: 0
        to: 1
        neutralValue: 1
        stepSize: 0.01
        displayMultiplier: 100
        decimals: 0
        suffix: "%"
        value: root.controller.strength
        enabled: !root.controller.selectionBusy && (root.controller.active || !root.editor.stateBusy)
        onGestureStarted: if (root.controller.applied) root.editor.beginParameterEdit("node/strength")
        onEdited: value => root.controller.strength = value
        onGestureFinished: if (root.controller.applied) root.editor.endParameterEdit("node/strength")
    }
    RowLayout {
        Layout.fillWidth: true
        visible: root.controller.active && root.controller.previewError.length > 0
        Label {
            Layout.fillWidth: true
            text: root.controller.previewError
            wrapMode: Text.Wrap
            color: Theme.textSecondary
            font.pixelSize: Theme.fontMeta
        }
        ShadowButton {
            compact: true
            text: qsTr("Retry")
            onClicked: root.controller.retryPreview()
        }
    }

    property bool detailsOpen: false
    RowLayout {
        Layout.fillWidth: true
        visible: root.controller.active
        ShadowIconButton {
            objectName: "subjectEmphasisFindByDescription"
            source: root.detailsOpen ? "qrc:/icons/chevron-up.svg" : "qrc:/icons/chevron-down.svg"
            accessibleName: qsTr("Find by description")
            toolTipText: accessibleName
            selected: root.detailsOpen
            onClicked: root.detailsOpen = !root.detailsOpen
        }
        Label {
            Layout.fillWidth: true
            text: qsTr("Find by description")
            color: Theme.textSecondary
            font.pixelSize: Theme.fontMeta
        }
        ShadowButton {
            compact: true
            objectName: "applySubjectEmphasis"
            text: root.controller.hasAdjustment && root.controller.strength > 0
                  ? qsTr("Apply emphasis") : qsTr("Save mask")
            variant: ShadowButton.Primary
            enabled: root.controller.canApply
            onClicked: root.controller.apply()
        }
    }
    ColumnLayout {
        Layout.fillWidth: true
        visible: root.controller.active && root.detailsOpen
        spacing: 6
        RowLayout {
            Layout.fillWidth: true
            ShadowTextField {
                id: query
                objectName: "subjectEmphasisQuery"
                Layout.fillWidth: true
                placeholderText: qsTr("Subject in English")
                maximumLength: 128
                onAccepted: if (text.trim().length > 0) root.controller.selectSubject(text)
            }
            ShadowIconButton {
                source: "qrc:/icons/search.svg"
                accessibleName: qsTr("Select")
                toolTipText: accessibleName
                enabled: query.text.trim().length > 0 && !root.controller.selectionBusy
                onClicked: root.controller.selectSubject(query.text)
            }
        }
        ShadowButton {
            objectName: "subjectEmphasisDescribe"
            compact: true
            text: root.controller.describing ? qsTr("Stop description") : qsTr("Describe with Qwen")
            toolTipText: root.controller.describing
                ? text : qsTr("Run local image understanding only when requested.")
            enabled: root.controller.describing || root.controller.canDescribe
            onClicked: {
                if (root.controller.describing)
                    root.controller.stopDescription()
                else
                    root.controller.describe()
            }
        }
        Label {
            Layout.fillWidth: true
            visible: root.controller.analyzed && root.controller.description.length > 0
            text: root.controller.description
            wrapMode: Text.Wrap
            textFormat: Text.PlainText
            color: Theme.textSecondary
            font.pixelSize: Theme.fontMeta
        }
        Flow {
            Layout.fillWidth: true
            visible: root.controller.queries.length > 0
            spacing: 4
            Repeater {
                model: root.controller.queries
                ShadowButton {
                    required property string modelData
                    compact: true
                    text: modelData
                    enabled: !root.controller.selectionBusy
                    onClicked: root.controller.selectSubject(modelData)
                }
            }
        }
    }
}
