import QtQuick
import QtQuick.Layouts
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions

// Value slider with a live numeric readout above the track.
Item {
    id: root
    property real value: 0
    property real from: 0
    property real to: 100
    property real stepSize: 1
    property string suffix: ""
    property int decimals: 0

    signal moved(real value)

    implicitWidth: 196
    implicitHeight: 34
    Layout.alignment: Qt.AlignVCenter

    readonly property real fraction: Math.max(0, Math.min(1, (value - from) / Math.max(0.0001, to - from)))

    function valueAt(px) {
        const raw = root.from + (px / Math.max(1, dragArea.width)) * (root.to - root.from);
        const stepped = Math.round(raw / root.stepSize) * root.stepSize;
        return Math.max(root.from, Math.min(root.to, stepped));
    }

    StyledText {
        anchors.right: parent.right
        anchors.top: parent.top
        text: root.value.toFixed(root.decimals) + root.suffix
        font.pixelSize: Appearance.font.pixelSize.smallest
        font.family: Appearance.font.family.monospace
        color: Appearance.colors.colSubtext
    }

    Rectangle {
        id: track
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 7
        height: 2
        radius: 1
        color: ColorUtils.applyAlpha(Appearance.colors.colOnLayer0, 0.14)

        Rectangle {
            width: track.width * root.fraction
            height: parent.height
            radius: parent.radius
            color: Appearance.colors.colPrimary
        }

        Rectangle { // Square knob
            width: dragArea.pressed ? 5 : 3
            height: 14
            radius: 1
            y: (track.height - height) / 2
            x: Math.max(0, Math.min(track.width - width, track.width * root.fraction - width / 2))
            color: Appearance.colors.colPrimary
        }
    }

    MouseArea {
        id: dragArea
        anchors.fill: parent
        anchors.bottomMargin: 0
        cursorShape: Qt.PointingHandCursor
        onPressed: mouse => {
            root.value = root.valueAt(mouse.x);
            root.moved(root.value);
        }
        onPositionChanged: mouse => {
            if (pressed) {
                root.value = root.valueAt(mouse.x);
                root.moved(root.value);
            }
        }
    }
}
