import QtQuick
import "../Core"

Item {
    id: root

    property bool checked: false
    property bool interactive: true
    property color accent: Theme.accent

    signal toggled(bool checked)

    implicitWidth: 38
    implicitHeight: 22

    Rectangle {
        id: track
        anchors.fill: parent
        radius: height / 2
        color: root.checked ? root.accent : Theme.alpha(Theme.ink, 0.14)
        border.width: root.checked ? 0 : 1
        border.color: Theme.alpha(Theme.ink, 0.08)

        Behavior on color {
            ColorAnimation { duration: Motion.quick; easing.type: Motion.outCurve }
        }
    }

    Rectangle {
        id: knob
        width: 16
        height: 16
        radius: 8
        y: (parent.height - height) / 2
        x: root.checked ? parent.width - width - 3 : 3
        color: root.checked ? Theme.onAccent : Theme.inkSoft

        Behavior on x {
            NumberAnimation { duration: Motion.quick; easing.type: Motion.outQuint }
        }
        Behavior on color {
            ColorAnimation { duration: Motion.quick }
        }
    }

    MouseArea {
        anchors.fill: parent
        anchors.margins: -6
        enabled: root.interactive
        cursorShape: root.interactive ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: {
            if (!root.interactive)
                return;
            root.checked = !root.checked;
            root.toggled(root.checked);
        }
    }
}
