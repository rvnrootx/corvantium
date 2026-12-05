import QtQuick
import QtQuick.Layouts
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions

// Square-shouldered switch: thin track, sliding bar knob.
Item {
    id: root
    property bool checked: false
    signal toggled

    implicitWidth: 42
    implicitHeight: 22
    Layout.alignment: Qt.AlignVCenter

    Rectangle {
        id: track
        anchors.fill: parent
        radius: 5
        color: root.checked
            ? ColorUtils.applyAlpha(Appearance.colors.colPrimary, 0.28)
            : ColorUtils.applyAlpha(Appearance.colors.colOnLayer0, 0.10)
        border.width: 1
        border.color: root.checked
            ? ColorUtils.applyAlpha(Appearance.colors.colPrimary, 0.75)
            : ColorUtils.applyAlpha(Appearance.colors.colOnLayer0, 0.14)

        Behavior on color {
            animation: Appearance.animation.elementMoveFast.colorAnimation.createObject(this)
        }

        Rectangle {
            width: root.checked ? 16 : 8
            height: 12
            radius: 3
            y: (track.height - height) / 2
            x: root.checked ? track.width - width - 4 : 4
            color: root.checked ? Appearance.colors.colPrimary : Appearance.colors.colSubtext

            Behavior on x {
                animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
            }
            Behavior on width {
                animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
            }
        }
    }

    HoverHandler {
        cursorShape: Qt.PointingHandCursor
    }

    MouseArea {
        anchors.fill: parent
        onClicked: {
            root.checked = !root.checked;
            root.toggled();
        }
    }
}
