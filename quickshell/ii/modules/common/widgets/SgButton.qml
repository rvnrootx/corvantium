import QtQuick
import QtQuick.Layouts
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions

// Flat action button: no border, tinted on hover, tracked label.
Rectangle {
    id: root
    property string icon: ""
    property string label: ""
    signal activated

    implicitWidth: actionRow.implicitWidth + 22
    implicitHeight: 30
    Layout.alignment: Qt.AlignVCenter
    radius: 7
    color: actionHover.hovered
        ? ColorUtils.applyAlpha(Appearance.colors.colPrimary, 0.16)
        : ColorUtils.applyAlpha(Appearance.colors.colOnLayer0, 0.05)

    Behavior on color {
        animation: Appearance.animation.elementMoveFast.colorAnimation.createObject(this)
    }

    RowLayout {
        id: actionRow
        anchors.centerIn: parent
        spacing: 6

        MaterialSymbol {
            visible: root.icon !== ""
            text: root.icon
            iconSize: 15
            color: Appearance.colors.colOnLayer0
        }
        StyledText {
            visible: root.label !== ""
            text: root.label
            font.pixelSize: Appearance.font.pixelSize.smaller
            font.letterSpacing: 0.4
            color: Appearance.colors.colOnLayer0
        }
    }

    HoverHandler {
        id: actionHover
        cursorShape: Qt.PointingHandCursor
    }

    MouseArea {
        anchors.fill: parent
        onClicked: root.activated()
    }
}
