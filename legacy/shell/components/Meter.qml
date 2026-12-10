import QtQuick
import "../Core"

Item {
    id: root

    property real value: 0
    property color accent: Theme.accent
    property color trackColor: Theme.alpha(Theme.ink, 0.1)
    property int thickness: 3

    implicitHeight: root.thickness

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: root.trackColor
    }

    Rectangle {
        width: Math.max(0, Math.min(1, root.value)) * parent.width
        height: parent.height
        radius: height / 2
        color: root.accent

        Behavior on width {
            NumberAnimation { duration: Motion.base; easing.type: Motion.outCurve }
        }
    }
}
