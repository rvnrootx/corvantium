import QtQuick
import QtQuick.Layouts
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions

// - value + number control with a monospace readout.
Rectangle {
    id: root
    property real value: 0
    property real from: 0
    property real to: 100
    property real stepSize: 1
    property string suffix: ""

    signal changed(real value)

    implicitWidth: 128
    implicitHeight: 32
    Layout.alignment: Qt.AlignVCenter
    radius: 10
    color: ColorUtils.applyAlpha(Appearance.colors.colOnLayer0, 0.06)
    border.width: 1
    border.color: ColorUtils.applyAlpha(Appearance.colors.colOnLayer0, 0.08)

    function shift(direction) {
        const next = Math.max(root.from, Math.min(root.to, root.value + direction * root.stepSize));
        if (next !== root.value) {
            root.value = next;
            root.changed(next);
        }
    }

    component StepButton: Item {
        id: stepButton
        property string icon: ""
        signal activated

        implicitWidth: 32
        implicitHeight: 32

        Rectangle {
            anchors.fill: parent
            radius: 9
            color: stepHover.hovered ? ColorUtils.applyAlpha(Appearance.colors.colOnLayer0, 0.1) : "transparent"
        }

        MaterialSymbol {
            anchors.centerIn: parent
            text: stepButton.icon
            iconSize: 16
            color: Appearance.colors.colOnLayer0
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: stepButton.activated()
        }
        HoverHandler {
            id: stepHover
        }
    }

    RowLayout {
        anchors.fill: parent
        spacing: 0

        StepButton {
            icon: "remove"
            onActivated: root.shift(-1)
        }

        StyledText {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            text: (Number.isInteger(root.value) ? String(root.value) : root.value.toFixed(1)) + root.suffix
            font.pixelSize: Appearance.font.pixelSize.smaller
            font.family: Appearance.font.family.monospace
            color: Appearance.colors.colOnLayer0
        }

        StepButton {
            icon: "add"
            onActivated: root.shift(1)
        }
    }
}
