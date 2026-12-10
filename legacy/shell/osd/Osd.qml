import QtQuick
import Quickshell
import Quickshell.Wayland
import "../Core"
import "../services"
import "../components"

// Transient HUD for volume, microphone, brightness and night light.
PanelWindow {
    id: win

    screen: Quickshell.screens.length > 0 ? Quickshell.screens[0] : null
    visible: Ui.osdVisible
    color: "transparent"
    exclusiveZone: 0

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "corvantium:osd"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    mask: Region { item: hud }

    function glyphFor(kind) {
        if (kind === "brightness") return "brightness";
        if (kind === "microphone") return Audio.micMuted ? "microphoneOff" : "microphone";
        if (kind === "night") return "moon";
        return Audio.muted ? "volumeMute" : "volume";
    }

    function titleFor(kind) {
        if (kind === "brightness") return "Brightness";
        if (kind === "microphone") return "Microphone";
        if (kind === "night") return "Night light";
        return "Volume";
    }

    Timer {
        id: hideTimer
        interval: 1500
        onTriggered: Ui.osdVisible = false
    }

    Connections {
        target: Ui
        function onOsdTokenChanged() {
            win.visible = true;
            hideTimer.restart();
        }
    }

    Surface {
        id: hud

        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 96
        width: 244
        height: 44
        radius: 22

        opacity: Ui.osdVisible ? 1 : 0
        transform: Translate {
            y: Ui.osdVisible ? 0 : 12
            Behavior on y { NumberAnimation { duration: Motion.quick; easing.type: Motion.outQuint } }
        }
        Behavior on opacity { NumberAnimation { duration: Motion.quick; easing.type: Motion.outCurve } }

        Row {
            anchors.fill: parent
            anchors.leftMargin: 16
            anchors.rightMargin: 16
            spacing: 12

            Glyph {
                name: win.glyphFor(Ui.osdKind)
                size: 15
                tint: Theme.accent
                anchors.verticalCenter: parent.verticalCenter
            }

            Column {
                width: parent.width - 66
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4

                Row {
                    width: parent.width
                    spacing: 6
                    Text {
                        text: win.titleFor(Ui.osdKind).toUpperCase()
                        color: Theme.inkFaint
                        font.family: Theme.mono
                        font.pixelSize: 8
                        font.letterSpacing: 1
                    }
                    Item { width: parent.width - 90; height: 1 }
                    Text {
                        text: Ui.osdLabel !== "" ? Ui.osdLabel : Math.round(Ui.osdValue * 100) + "%"
                        color: Theme.inkSoft
                        font.family: Theme.mono
                        font.pixelSize: 8
                    }
                }

                Meter {
                    width: parent.width
                    value: Ui.osdValue
                    accent: Theme.accent
                    thickness: 3
                }
            }
        }
    }
}
