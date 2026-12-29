pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls

TextField {
    id: control

    implicitHeight: Theme.controlHeight
    renderType: Theme.controlTextRenderType
    font.pixelSize: Theme.fontBody
    color: enabled ? Theme.textPrimary : Theme.textDisabled
    placeholderTextColor: Theme.textPlaceholder
    selectionColor: Theme.accent
    selectedTextColor: Theme.selectionForeground
    selectByMouse: true
    hoverEnabled: true
    leftPadding: 10
    rightPadding: 10
    topPadding: 6
    bottomPadding: 6

    background: Rectangle {
        radius: Theme.controlRadius
        color: control.enabled ? Theme.controlQuiet : Theme.controlDisabled
        border.width: 1
        border.color: control.activeFocus ? Theme.focusRing
            : !control.enabled ? Theme.borderDisabled
            : control.hovered ? Theme.borderEmphasis : Theme.borderStrong
    }
}
