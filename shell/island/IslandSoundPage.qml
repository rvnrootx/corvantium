import QtQuick
import QtQuick.Layouts
import "../Core"
import "../services"
import "../components"

// Island page: output volume and screen brightness.
//
// Both faders are bound to the system value (PipeWire sink, brightnessctl
// backlight) and only report changes; the drawn position always comes back from
// the service, so the panel cannot show a stale level.
Item {
    id: page

    property bool active: true
    opacity: active ? 1 : 0
    enabled: active

    Behavior on opacity {
        NumberAnimation { duration: Motion.quick; easing.type: Motion.outCurve }
    }

    Column {
        anchors.fill: parent
        spacing: 12

        // ── Volume ───────────────────────────────────────────────────────────
        Row {
            width: parent.width
            spacing: 12

            Interactive {
                anchors.verticalCenter: parent.verticalCenter
                width: 34
                height: 34
                implicitWidth: 34
                implicitHeight: 34
                onClicked: Audio.toggleMute()

                Rectangle {
                    anchors.fill: parent
                    radius: 10
                    color: Audio.muted ? Theme.alpha(Theme.warning, 0.16) : Theme.alpha(Theme.ink, 0.06)
                }
                Glyph {
                    anchors.centerIn: parent
                    name: Audio.muted ? "volumeMute" : "volume"
                    size: 15
                    tint: Audio.muted ? Theme.warning : Theme.inkSoft
                }
            }

            Column {
                width: parent.width - 34 - 12 - 44
                spacing: 2

                Text {
                    text: Audio.sinkName !== "" ? Audio.sinkName : "No audio output"
                    color: Theme.inkSoft
                    font.family: Theme.sans
                    font.pixelSize: Theme.body
                    elide: Text.ElideRight
                    width: parent.width
                }
                Text {
                    text: Audio.available
                        ? (Audio.muted ? "Muted" : Math.round(Audio.volume * 100) + "%")
                        : "PipeWire is not reporting a sink"
                    color: Theme.inkFaint
                    font.family: Theme.mono
                    font.pixelSize: Theme.micro
                }
            }

            Fader {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 34 - 12 - (parent.width - 34 - 12 - 44) - 12
                value: Audio.volume
                from: 0
                to: 1.5
                accent: Theme.accent
                interactive: Audio.available
                onMoved: value => Audio.setVolume(value)
            }
        }

        // ── Brightness ───────────────────────────────────────────────────────
        Row {
            width: parent.width
            spacing: 12

            Interactive {
                anchors.verticalCenter: parent.verticalCenter
                width: 34
                height: 34
                implicitWidth: 34
                implicitHeight: 34
                enabled: Power.brightnessSupported
                onClicked: Power.toggleNightLight()

                Rectangle {
                    anchors.fill: parent
                    radius: 10
                    color: Power.nightLightEnabled ? Theme.alpha(Theme.warning, 0.16) : Theme.alpha(Theme.ink, 0.06)
                }
                Glyph {
                    anchors.centerIn: parent
                    name: Power.nightLightEnabled ? "moon" : "brightness"
                    size: 15
                    tint: Power.nightLightEnabled ? Theme.warning : Theme.inkSoft
                }
            }

            Column {
                width: parent.width - 34 - 12 - 44
                spacing: 2

                Text {
                    width: parent.width
                    text: Power.brightnessSupported ? "Screen brightness" : "Brightness unavailable"
                    color: Theme.inkSoft
                    font.family: Theme.sans
                    font.pixelSize: Theme.body
                    elide: Text.ElideRight
                }
                Text {
                    text: Power.brightnessSupported
                        ? Math.round(Power.brightness * 100) + "%  ·  "
                            + (Power.nightLightEnabled ? "night light on" : "night light off")
                        : "brightnessctl sees no backlight"
                    color: Theme.inkFaint
                    font.family: Theme.mono
                    font.pixelSize: Theme.micro
                }
            }

            Fader {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 34 - 12 - (parent.width - 34 - 12 - 44) - 12
                value: Power.brightness
                from: 0.01
                to: 1
                accent: Theme.ink
                interactive: Power.brightnessSupported
                onMoved: value => Power.setBrightness(value)
            }
        }

        // ── Meters: kept from the original signal rail ────────────────────────
        Row {
            width: parent.width
            spacing: 16

            Column {
                width: (parent.width - 32) / 2
                spacing: 4
                Row {
                    width: parent.width
                    Text {
                        text: "CPU"
                        color: Theme.inkFaint
                        font.family: Theme.mono
                        font.pixelSize: Theme.micro
                    }
                    Text {
                        x: parent.width - width
                        text: Stats.cpuLabel
                        color: Theme.inkSoft
                        font.family: Theme.mono
                        font.pixelSize: Theme.micro
                    }
                }
                Meter { width: parent.width; value: Stats.cpu; accent: Theme.mint }
            }

            Column {
                width: (parent.width - 32) / 2
                spacing: 4
                Row {
                    width: parent.width
                    Text {
                        text: "MEM"
                        color: Theme.inkFaint
                        font.family: Theme.mono
                        font.pixelSize: Theme.micro
                    }
                    Text {
                        x: parent.width - width
                        text: Stats.memoryLabel
                        color: Theme.inkSoft
                        font.family: Theme.mono
                        font.pixelSize: Theme.micro
                    }
                }
                Meter { width: parent.width; value: Stats.memory; accent: Theme.ice }
            }
        }
    }
}
