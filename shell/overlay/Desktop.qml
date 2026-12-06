import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import "../Core"
import "../services"
import "../components"

// The desktop itself: the wallpaper and a right-click context menu on empty
// workspace space. Windows are above this layer, so right-clicks inside an
// application never reach it.
Variants {
    model: Quickshell.screens

    PanelWindow {
        id: win

        required property var modelData

        screen: modelData
        visible: true
        color: "transparent"
        exclusiveZone: 0

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        WlrLayershell.layer: WlrLayer.Background
        WlrLayershell.namespace: "corvantium:desktop"
        WlrLayershell.keyboardFocus: menu.visible ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

        Rectangle {
            anchors.fill: parent
            color: Theme.void0
        }

        Image {
            anchors.fill: parent
            source: Theme.wallpaperPath !== "" ? "file://" + Theme.wallpaperPath : ""
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: true
        }

        MouseArea {
            id: background
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton

            onClicked: mouse => {
                if (mouse.button === Qt.RightButton) {
                    menu.openAt(mouse.x, mouse.y);
                } else {
                    menu.visible = false;
                }
            }
        }

        // ── Context menu ─────────────────────────────────────────────────────
        Surface {
            id: menu

            visible: false
            width: 224
            height: menuColumn.implicitHeight + 12
            radius: Theme.r3
            topColor: Theme.glassFloatTop
            bottomColor: Theme.glassFloatBottom
            rimColor: Theme.alpha(Theme.ink, 0.14)
            shadowStrength: 0.55

            function openAt(x, y) {
                menu.x = Math.max(8, Math.min(win.width - menu.width - 8, x));
                menu.y = Math.max(8, Math.min(win.height - menu.height - 8, y));
                menu.visible = true;
            }

            Column {
                id: menuColumn
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 6
                spacing: 1

                MenuItem {
                    label: "Change wallpaper…"
                    glyph: "window"
                    onActivated: {
                        menu.visible = false;
                        Wallpaper.choose();
                    }
                }
                MenuItem {
                    label: "Corvantium settings"
                    glyph: "settings"
                    onActivated: {
                        menu.visible = false;
                        Ui.openSurface("settings");
                    }
                }
                MenuItem {
                    label: "Open terminal"
                    glyph: "terminal"
                    onActivated: {
                        menu.visible = false;
                        terminalProcess.running = true;
                    }
                }
            }
        }

        Process {
            id: terminalProcess
            command: [Quickshell.shellDir + "/../scripts/corvantium-launch", "terminal"]
        }

        component MenuItem: Interactive {
            id: item

            property string label: ""
            property string glyph: ""

            signal activated()

            width: parent.width
            height: 34
            implicitHeight: 34

            Rectangle {
                anchors.fill: parent
                radius: Theme.r1
                color: item.active ? Theme.alpha(Theme.ink, 0.09) : "transparent"
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 9
                anchors.rightMargin: 9
                spacing: 9

                Glyph { name: item.glyph; size: 12; tint: Theme.inkDim }
                Text {
                    Layout.fillWidth: true
                    text: item.label
                    color: Theme.inkSoft
                    font.family: Theme.sans
                    font.pixelSize: Theme.body
                    elide: Text.ElideRight
                }
            }

            onClicked: item.activated()
        }

        Shortcut {
            sequence: "Escape"
            enabled: menu.visible
            onActivated: menu.visible = false
        }
    }
}
