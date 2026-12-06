import QtQuick
import "../Core"
import "../services"

// Real spectrum: each bar follows a cava sample. No idle animation exists, so a
// paused player renders a flat line rather than a decorative fake.
Item {
    id: root

    property int bars: 30
    property color accent: Theme.accent
    property bool mirrored: false

    opacity: Spectrum.bars.length > 0 ? 1 : 0.25

    Behavior on opacity {
        NumberAnimation { duration: Motion.base }
    }

    Row {
        anchors.fill: parent
        spacing: Math.max(1, (width - root.bars * barWidth) / Math.max(1, root.bars))
        readonly property real barWidth: Math.max(1.5, width / root.bars * 0.55)

        Repeater {
            model: root.bars
            delegate: Item {
                required property int index
                width: parent.barWidth
                height: parent.height

                Rectangle {
                    anchors.bottom: parent.bottom
                    width: parent.width
                    radius: width / 2
                    height: {
                        const samples = Spectrum.bars;
                        const value = samples.length > index ? samples[index] : 0;
                        return Math.max(2, value * parent.height);
                    }
                    color: root.accent
                    opacity: 0.35 + 0.65 * (height / Math.max(1, parent.height))

                    Behavior on height {
                        NumberAnimation { duration: 70; easing.type: Easing.OutQuad }
                    }
                }
            }
        }
    }
}
