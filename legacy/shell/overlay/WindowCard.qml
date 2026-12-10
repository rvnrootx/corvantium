import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import "../Core"
import "../services"
import "../components"

// A live window preview backed by a real screencopy of a Hyprland toplevel.
Item {
    id: root

    property var toplevel: null
    property var client: null
    property bool focused: false
    property bool dragging: false

    ClippingRectangle {
        anchors.fill: parent
        radius: Theme.r1
        color: Theme.sheet

        Loader {
            anchors.fill: parent
            active: root.toplevel !== null
            sourceComponent: ScreencopyView {
                captureSource: root.toplevel
                live: true
                paintCursor: false
                constraintSize: Qt.size(Math.max(64, root.width * 1.4), Math.max(40, root.height * 1.4))
            }
        }

        Rectangle {
            anchors.fill: parent
            visible: root.toplevel === null
            gradient: Gradient {
                GradientStop { position: 0.0; color: Theme.alpha(Theme.ink, 0.07) }
                GradientStop { position: 1.0; color: Theme.alpha(Theme.void0, 0.2) }
            }
            Glyph {
                anchors.centerIn: parent
                name: "window"
                size: 16
                tint: Theme.inkFaint
            }
        }

        // Bottom label over a soft scrim.
        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: 24
            gradient: Gradient {
                GradientStop { position: 0.0; color: "transparent" }
                GradientStop { position: 1.0; color: Theme.alpha(Theme.void0, 0.72) }
            }

            Text {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: 5
                text: root.client ? (root.client.title || root.client.class || "") : ""
                color: Theme.inkSoft
                font.family: Theme.sans
                font.pixelSize: 8
                elide: Text.ElideRight
                maximumLineCount: 1
            }
        }
    }

    Rectangle {
        anchors.fill: parent
        anchors.margins: -1
        radius: Theme.r1 + 1
        color: "transparent"
        border.width: root.focused ? 1.5 : 1
        border.color: root.focused ? Theme.accent : Theme.alpha(Theme.ink, 0.12)
        Behavior on border.color { ColorAnimation { duration: Motion.quick } }
    }

    Behavior on opacity {
        NumberAnimation { duration: Motion.base; easing.type: Motion.outCurve }
    }
}
