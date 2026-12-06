import QtQuick
import QtQuick.Effects
import "../Core"

// A sheet of obsidian glass.
//
// Depth comes from a soft shadow and a single lit hairline along the top edge —
// never from a heavy border. `flat` removes the shadow for nested surfaces.
Item {
    id: root

    default property alias content: layer.data

    property real radius: Theme.r5
    property bool flat: false
    property bool shadow: !root.flat
    property color topColor: Theme.glassFloatTop
    property color bottomColor: Theme.glassFloatBottom
    property color rimColor: Theme.rim
    property real rimWidth: 1
    property real shadowStrength: 0.5

    Rectangle {
        id: sheet
        anchors.fill: parent
        radius: root.radius
        border.width: root.rimWidth
        border.color: root.rimColor
        visible: !root.shadow
        gradient: Gradient {
            GradientStop { position: 0.0; color: root.topColor }
            GradientStop { position: 1.0; color: root.bottomColor }
        }
    }

    MultiEffect {
        anchors.fill: sheet
        visible: root.shadow
        source: sheet
        shadowEnabled: true
        shadowColor: "#000000"
        shadowBlur: 0.85
        shadowVerticalOffset: 10
        shadowHorizontalOffset: 0
        shadowOpacity: root.shadowStrength
        blurMax: 40
    }

    // Lit edge: a hairline that fades out at the corners.
    Rectangle {
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: root.rimWidth
        height: 1
        radius: 1
        visible: !Theme.solidSurfaces
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: "transparent" }
            GradientStop { position: 0.22; color: Theme.rimLit }
            GradientStop { position: 0.6; color: Theme.alpha(Theme.ink, 0.05) }
            GradientStop { position: 1.0; color: "transparent" }
        }
    }

    Item {
        id: layer
        anchors.fill: parent
    }
}
