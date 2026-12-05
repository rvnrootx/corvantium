import QtQuick
import QtQuick.Layouts
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions

// Game-settings style value: a compact bracketed number you nudge left or right.
// It never writes its own value; it only reports the requested value so the
// caller's binding to the config stays intact.
Rectangle {
    id: root
    property real value: 0
    property real from: -100000
    property real to: 100000
    property real stepSize: 1
    property string suffix: ""

    signal changed(real value)

    implicitWidth: 94
    implicitHeight: 28
    Layout.alignment: Qt.AlignVCenter
    radius: 7
    color: ColorUtils.applyAlpha(Appearance.colors.colOnLayer0, 0.05)
    border.width: 1
    border.color: ColorUtils.applyAlpha(Appearance.colors.colOnLayer0, 0.09)

    function nudge(direction) {
        const next = Math.min(root.to, Math.max(root.from, root.value + direction * root.stepSize));
        if (next !== root.value)
            root.changed(next);
    }

    RowLayout {
        anchors {
            fill: parent
            leftMargin: 2
            rightMargin: 2
        }
        spacing: 0

        Item {
            implicitWidth: 20
            implicitHeight: 24

            MaterialSymbol {
                anchors.centerIn: parent
                text: "chevron_left"
                iconSize: 15
                color: leftHover.hovered ? Appearance.colors.colPrimary : Appearance.colors.colSubtext
            }
            HoverHandler {
                id: leftHover
                cursorShape: Qt.PointingHandCursor
            }
            MouseArea {
                anchors.fill: parent
                onClicked: root.nudge(-1)
            }
        }

        StyledText {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            text: Math.round(root.value) + root.suffix
            font.pixelSize: Appearance.font.pixelSize.smaller
            font.family: Appearance.font.family.monospace
            color: Appearance.colors.colOnLayer0
        }

        Item {
            implicitWidth: 20
            implicitHeight: 24

            MaterialSymbol {
                anchors.centerIn: parent
                text: "chevron_right"
                iconSize: 15
                color: rightHover.hovered ? Appearance.colors.colPrimary : Appearance.colors.colSubtext
            }
            HoverHandler {
                id: rightHover
                cursorShape: Qt.PointingHandCursor
            }
            MouseArea {
                anchors.fill: parent
                onClicked: root.nudge(1)
            }
        }
    }
}
