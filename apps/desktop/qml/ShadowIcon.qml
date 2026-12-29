pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects

Item {
    id: root

    property url source
    property color color: Theme.textSecondary
    property int size: Theme.controlIconSize
    property bool mirrored: false

    readonly property alias status: image.status

    implicitWidth: size
    implicitHeight: size
    Accessible.ignored: true

    Image {
        id: image

        anchors.centerIn: parent
        width: Math.min(root.width, root.size)
        height: Math.min(root.height, root.size)
        source: root.source
        // Rasterize the mask for the space it actually occupies, including
        // smaller slots such as dropdown chevrons.
        sourceSize: Qt.size(
            Math.ceil(width * Screen.devicePixelRatio),
            Math.ceil(height * Screen.devicePixelRatio)
        )
        fillMode: Image.PreserveAspectFit
        smooth: true
        mirror: root.mirrored
        visible: root.source.toString().length > 0

        layer.enabled: visible
        layer.smooth: true
        layer.effect: MultiEffect {
            // Monochrome SVG assets use white RGB and preserve coverage in
            // alpha, so the requested theme color reaches every stroke.
            colorization: 1.0
            colorizationColor: root.color
        }
    }

    Behavior on color {
        ColorAnimation { duration: 80 }
    }
}
