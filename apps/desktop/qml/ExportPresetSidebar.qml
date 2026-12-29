pragma ComponentBehavior: Bound
pragma Translator: "ExportDialog"

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// Owns preset-library selection and preset transactions. The settings pane
// remains the owner of the live export draft applied by each selection.
Item {
    id: sidebar

    required property var exportController
    required property var optionProvider
    property bool rasterOnly: false
    readonly property var presets: {
        const all = exportController.presets || []
        return rasterOnly ? all.filter(preset => String(preset.format).toLowerCase() !== "dng") : all
    }
    property string currentPresetId: ""
    property bool multiple: false
    property var includedIds: []
    property var drafts: ({})
    readonly property var includedPresets: presets.filter(preset =>
        includedIds.includes(String(preset.id)))
    readonly property int outputCount: multiple ? includedPresets.length : 1

    signal presetActivated(var preset)

    function presetAt(index) {
        return index >= 0 && index < presets.length ? presets[index] : null
    }

    function selectedPreset() {
        for (let index = 0; index < presets.length; ++index) {
            if (String(presets[index].id || "") === currentPresetId)
                return presets[index]
        }
        return null
    }

    function selectedPresetIsCustom() {
        const preset = selectedPreset()
        return preset !== null && !String(preset.id || "").startsWith("builtin-")
    }

    function setMultiple(enabled) {
        multiple = enabled
        includedIds = enabled ? [currentPresetId] : []
        drafts = ({})
    }

    function setIncluded(presetId, include) {
        if (!multiple || exportController.busy || include === includedIds.includes(presetId))
            return
        if (include) {
            includedIds = includedIds.concat([presetId])
            return
        }
        if (includedIds.length < 2)
            return
        includedIds = includedIds.filter(id => id !== presetId)
    }

    function optionsFor(preset) {
        const id = String(preset.id)
        if (id === currentPresetId)
            return optionProvider()
        return drafts[id] || preset
    }

    function selectedOptions() {
        if (!multiple)
            return optionProvider()
        if (includedPresets.length === 1)
            return optionsFor(includedPresets[0])
        // Preset order (not click order) defines each photo's durable positions.
        return { outputs: includedPresets.map(preset => Object.assign({}, optionsFor(preset), {
            id: preset.id, name: preset.name
        })) }
    }

    function selectPresetId(presetId) {
        activatePreset(presetId, false)
    }

    function activatePreset(presetId, reload) {
        if (exportController.busy)
            return
        let selected = null
        for (let index = 0; index < presets.length; ++index) {
            if (String(presets[index].id || "") === String(presetId)) {
                selected = presets[index]
                break
            }
        }
        if (selected === null && presets.length > 0)
            selected = presets[0]
        const nextId = selected ? String(selected.id || "") : ""
        if (multiple) {
            if (currentPresetId === nextId && !reload)
                return
            const updated = Object.assign({}, drafts)
            if (currentPresetId && currentPresetId !== nextId)
                updated[currentPresetId] = optionProvider()
            if (reload)
                delete updated[nextId]
            drafts = updated
        }
        currentPresetId = nextId
        if (selected)
            presetActivated(drafts[nextId] || selected)
    }

    function resetSelection() {
        setMultiple(false)
        selectPresetId("")
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.panel

        ColumnLayout {
            anchors.fill: parent
            spacing: 0

            Label {
                Layout.fillWidth: true
                Layout.leftMargin: 16
                Layout.rightMargin: 12
                Layout.topMargin: 16
                Layout.bottomMargin: 10
                text: qsTr("EXPORT PRESETS")
                color: Theme.textMuted
                renderType: Theme.controlTextRenderType
                font.pixelSize: Theme.fontMeta
                font.weight: Font.DemiBold
            }

            ShadowCheckBox {
                objectName: "exportMultiplePresets"
                Layout.fillWidth: true
                Layout.leftMargin: 16
                Layout.rightMargin: 12
                Layout.bottomMargin: 8
                text: qsTr("Multiple presets")
                compact: true
                checked: sidebar.multiple
                enabled: !sidebar.exportController.busy && sidebar.presets.length > 1
                onToggled: sidebar.setMultiple(checked)
            }

            Label {
                Layout.fillWidth: true
                Layout.leftMargin: 16
                Layout.rightMargin: 12
                Layout.bottomMargin: 10
                visible: sidebar.multiple
                text: qsTr("Select a row to edit its settings. Each checked preset creates a file.")
                wrapMode: Text.WordWrap
                color: Theme.textMuted
                font.pixelSize: Theme.fontCaption
            }

            ListView {
                id: presetList
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.leftMargin: 8
                Layout.rightMargin: 8
                clip: true
                spacing: 3
                model: sidebar.presets

                delegate: Rectangle {
                    id: presetDelegate
                    required property var modelData
                    readonly property string presetId: String(modelData.id || "")
                    readonly property var output: sidebar.multiple
                        ? sidebar.optionsFor(modelData) : modelData
                    objectName: "exportPreset-" + presetId
                    width: presetList.width
                    height: 54
                    radius: Theme.compactControlRadius
                    color: sidebar.currentPresetId === String(modelData.id || "")
                           ? Theme.accentSurface
                           : presetMouse.containsMouse ? Theme.controlQuiet : "transparent"
                    border.width: sidebar.currentPresetId === String(modelData.id || "") ? 1 : 0
                    border.color: Theme.accentBorder

                    ShadowCheckBox {
                        id: included
                        objectName: "exportInclude-" + presetDelegate.presetId
                        anchors.left: parent.left
                        anchors.leftMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        width: 24
                        visible: sidebar.multiple
                        compact: true
                        accessibleName: String(presetDelegate.modelData.name || "")
                        checked: sidebar.includedIds.includes(presetDelegate.presetId)
                        enabled: !sidebar.exportController.busy && (!checked || sidebar.outputCount > 1)
                        onToggled: sidebar.setIncluded(presetDelegate.presetId, checked)
                    }

                    Column {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.leftMargin: sidebar.multiple ? 36 : 10
                        anchors.rightMargin: 8
                        spacing: 3

                        Label {
                            width: parent.width
                            text: String(presetDelegate.modelData.name || "")
                            textFormat: Text.PlainText
                            color: Theme.textPrimary
                            font.pixelSize: Theme.fontSection
                            font.weight: Font.Medium
                            elide: Text.ElideRight
                        }
                        Label {
                            width: parent.width
                            text: {
                                const format = String(presetDelegate.output.format || "jpeg").toUpperCase()
                                const edge = Number(presetDelegate.output.maxEdge || 0)
                                return edge > 0
                                    ? qsTr("%1 · %L2 px").arg(format).arg(edge)
                                    : qsTr("%1 · original size").arg(format)
                            }
                            color: Theme.textMuted
                            font.pixelSize: Theme.fontCaption
                            elide: Text.ElideRight
                        }
                    }

                    MouseArea {
                        id: presetMouse
                        anchors.fill: parent
                        anchors.leftMargin: sidebar.multiple ? 34 : 0
                        enabled: !sidebar.exportController.busy
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: sidebar.selectPresetId(String(presetDelegate.modelData.id || ""))
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 1
                color: Theme.border
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 10
                Layout.rightMargin: 10
                Layout.topMargin: 8
                Layout.bottomMargin: 8
                spacing: 4

                ShadowIconButton {
                    source: "qrc:/icons/node-add.svg"
                    toolTipText: qsTr("Save current settings as a preset")
                    accessibleName: toolTipText
                    enabled: !sidebar.exportController.busy
                    onClicked: presetMenus.openSave(sidebar.optionProvider())
                }
                ShadowIconButton {
                    source: "qrc:/icons/edit.svg"
                    toolTipText: qsTr("Update selected preset")
                    accessibleName: toolTipText
                    enabled: !sidebar.exportController.busy && sidebar.selectedPresetIsCustom()
                    onClicked: presetMenus.openEdit(
                                   sidebar.selectedPreset(), sidebar.optionProvider())
                }
                ShadowIconButton {
                    source: "qrc:/icons/trash.svg"
                    toolTipText: qsTr("Remove selected export preset")
                    accessibleName: toolTipText
                    enabled: !sidebar.exportController.busy && sidebar.selectedPresetIsCustom()
                    onClicked: presetMenus.openRemove(sidebar.selectedPreset())
                }
                Item { Layout.fillWidth: true }
            }
        }
    }

    ExportPresetMenus {
        id: presetMenus
        exportController: sidebar.exportController
        onPresetSaved: presetId => sidebar.activatePreset(presetId, true)
        onPresetRemoved: {
            if (sidebar.selectedPreset() !== null)
                return
            const remaining = sidebar.includedPresets.map(preset => String(preset.id))
            if (sidebar.multiple && remaining.length > 0) {
                sidebar.includedIds = remaining
                sidebar.selectPresetId(remaining[0])
            } else {
                sidebar.resetSelection()
            }
        }
    }
}
