import QtQuick
import "../Core"

// Horizontal fader.
//
// The control never writes its own `value`: it reports a fraction through
// `moved` and renders that fraction while dragging. Callers therefore keep their
// binding to the real source (playback position, brightness, volume) and the
// control stays in sync when the source changes underneath it.
Item {
    id: root

    property real value: 0
    property real from: 0
    property real to: 1
    property color accent: Theme.accent
    property color trackColor: Theme.alpha(Theme.ink, 0.12)
    property bool interactive: true
    property real knobSize: 13
    property real trackHeight: 4
    property bool showKnob: true
    property bool dragging: pointer.pressed

    signal moved(real value)

    implicitHeight: 24

    readonly property real boundFraction: root.to > root.from
        ? Math.max(0, Math.min(1, (root.value - root.from) / (root.to - root.from)))
        : 0
    property real dragFraction: -1
    readonly property real fraction: root.dragging && root.dragFraction >= 0
        ? root.dragFraction
        : root.boundFraction

    function applyAt(x) {
        const f = Math.max(0, Math.min(1, x / Math.max(1, track.width)));
        root.dragFraction = f;
        root.moved(root.from + f * (root.to - root.from));
    }

    Rectangle {
        id: track
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: root.trackHeight
        radius: height / 2
        color: root.trackColor
    }

    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: track.width * root.fraction
        height: root.trackHeight
        radius: height / 2
        color: root.accent
    }

    Rectangle {
        id: knob
        visible: root.showKnob
        width: root.knobSize
        height: root.knobSize
        radius: width / 2
        color: Theme.ink
        anchors.verticalCenter: parent.verticalCenter
        x: Math.max(-width / 2, Math.min(track.width - width / 2, track.width * root.fraction - width / 2))
        scale: root.dragging ? 1.18 : (pointer.containsMouse ? 1.06 : 1)

        Behavior on scale {
            NumberAnimation { duration: Motion.instant; easing.type: Motion.outCurve }
        }
        Behavior on x {
            enabled: !root.dragging
            NumberAnimation { duration: Motion.instant; easing.type: Motion.outCurve }
        }
    }

    MouseArea {
        id: pointer
        anchors.fill: parent
        anchors.topMargin: -7
        anchors.bottomMargin: -7
        enabled: root.interactive
        hoverEnabled: true
        cursorShape: root.interactive ? Qt.PointingHandCursor : Qt.ArrowCursor
        onPressed: event => root.applyAt(event.x)
        onReleased: root.dragFraction = -1
        onPositionChanged: event => {
            if (pressed)
                root.applyAt(event.x);
        }
        onCanceled: root.dragFraction = -1
    }
}
