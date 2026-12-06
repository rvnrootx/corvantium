import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import "../Core"
import "../services"
import "../components"

// The island's expanded body.
//
// Composition is deliberately asymmetric: the media column carries the weight,
// a narrow signal rail reports live system state, and quick controls sit at the
// bottom edge. Nothing is boxed in a repeated card.
Item {
    id: root

    implicitHeight: 214

    readonly property var player: Media.player

    // ── Artwork ──────────────────────────────────────────────────────────────
    ClippingRectangle {
        id: art
        width: 88
        height: 88
        radius: 20
        color: Theme.sheetHigh
        clip: true

        Image {
            id: artImage
            anchors.fill: parent
            source: Media.artUrl
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: true
            visible: artImage.status === Image.Ready
        }

        Rectangle {
            anchors.fill: parent
            visible: artImage.status !== Image.Ready
            gradient: Gradient {
                GradientStop { position: 0.0; color: Theme.alpha(Theme.accent, 0.30) }
                GradientStop { position: 1.0; color: Theme.alpha(Theme.plasma, 0.12) }
            }

            Glyph {
                anchors.centerIn: parent
                name: "music"
                size: 30
                tint: Theme.inkSoft
            }
        }
    }

    // ── Media column ─────────────────────────────────────────────────────────
    Column {
        id: mediaColumn
        anchors.left: art.right
        anchors.leftMargin: 16
        anchors.right: rail.left
        anchors.rightMargin: 18
        anchors.top: parent.top
        spacing: 10

        Column {
            width: parent.width
            spacing: 2

            Text {
                width: parent.width
                text: Media.hasPlayer
                    ? (Media.title !== "" ? Media.title
                        : (Media.identity !== "" ? Media.identity : "Untitled"))
                    : "Nothing playing"
                color: Theme.ink
                font.family: Theme.sans
                font.pixelSize: Theme.title
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }

            Text {
                width: parent.width
                text: Media.hasPlayer
                    ? (Media.artist !== "" ? Media.artist
                        : (Media.album !== "" ? Media.album
                            : (Media.identity !== "" ? Media.identity : "Unknown artist")))
                    : "Start a player that speaks MPRIS"
                color: Theme.inkDim
                font.family: Theme.sans
                font.pixelSize: Theme.body
                elide: Text.ElideRight
            }

            Text {
                width: parent.width
                text: Media.statusLine
                color: Media.currentLyric() !== "" ? Theme.mint : Theme.inkFaint
                font.family: Theme.mono
                font.pixelSize: Theme.micro
                font.letterSpacing: 0.2
                elide: Text.ElideRight
                visible: text !== "" && text !== Media.artist
            }
        }

        RowLayout {
            width: parent.width
            spacing: 10

            Row {
                spacing: 2

                component TransportButton: Interactive {
                    id: control
                    property string glyph: "play"
                    property int glyphSize: 16
                    property bool highlighted: false
                    width: 30
                    height: 30
                    implicitWidth: 30
                    implicitHeight: 30

                    Rectangle {
                        anchors.fill: parent
                        radius: width / 2
                        color: control.highlighted ? Theme.alpha(Theme.accent, 0.16)
                                                   : (control.active ? Theme.alpha(Theme.ink, 0.08) : "transparent")
                        Behavior on color { ColorAnimation { duration: Motion.instant } }
                    }
                    Glyph {
                        anchors.centerIn: parent
                        name: control.glyph
                        size: control.glyphSize
                        tint: control.highlighted ? Theme.accent
                            : (control.enabled ? Theme.ink : Theme.inkFaint)
                    }
                }

                TransportButton {
                    glyph: "previous"
                    enabled: Media.hasPlayer && Media.player.canGoPrevious
                    opacity: enabled ? 1 : 0.4
                    onClicked: Media.previous()
                }

                TransportButton {
                    glyph: Media.playing ? "pause" : "play"
                    glyphSize: 18
                    highlighted: true
                    enabled: Media.hasPlayer && Media.player.canTogglePlaying
                    opacity: enabled ? 1 : 0.4
                    onClicked: Media.togglePlaying()
                }

                TransportButton {
                    glyph: "next"
                    enabled: Media.hasPlayer && Media.player.canGoNext
                    opacity: enabled ? 1 : 0.4
                    onClicked: Media.next()
                }
            }

            Text {
                text: Fmt.duration(Media.position)
                color: Theme.inkFaint
                font.family: Theme.mono
                font.pixelSize: Theme.micro
            }

            Fader {
                Layout.fillWidth: true
                value: Media.position
                from: 0
                to: Math.max(1, Media.length)
                accent: Theme.accent
                interactive: Media.hasPlayer && Media.length > 0
                showKnob: true
                onMoved: seconds => Media.seekToSeconds(seconds)
            }

            Text {
                text: Media.length > 0 ? Fmt.duration(Media.length) : "--:--"
                color: Theme.inkFaint
                font.family: Theme.mono
                font.pixelSize: Theme.micro
            }
        }

        SpectrumBars {
            width: parent.width
            height: 26
            bars: 26
            accent: Theme.alpha(Theme.accent, 0.85)
        }
    }

    // ── Vertical hairline ────────────────────────────────────────────────────
    Rectangle {
        id: divider
        anchors.left: mediaColumn.right
        anchors.leftMargin: 18
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: 1
        color: Theme.alpha(Theme.ink, 0.07)
    }

    // ── Signal rail ──────────────────────────────────────────────────────────
    Column {
        id: rail
        anchors.right: parent.right
        anchors.top: parent.top
        width: 186
        spacing: 9

        Text {
            text: "SIGNAL"
            color: Theme.accent
            font.family: Theme.mono
            font.pixelSize: Theme.micro
            font.letterSpacing: 1.4
            font.bold: true
        }

        // Notifications
        Interactive {
            width: parent.width
            height: 40
            implicitHeight: 40

            Column {
                width: parent.width
                anchors.verticalCenter: parent.verticalCenter
                spacing: 1
                Text {
                    width: parent.width
                    text: Notify.unread > 0
                        ? Notify.unread + (Notify.unread === 1 ? " unread signal" : " unread signals")
                        : "All quiet"
                    color: Notify.unread > 0 ? Theme.ink : Theme.inkDim
                    font.family: Theme.sans
                    font.pixelSize: Theme.body
                    elide: Text.ElideRight
                }
                Text {
                    width: parent.width
                    text: Notify.hasItems ? Notify.items[0].summary : "No notifications"
                    color: Theme.inkFaint
                    font.family: Theme.sans
                    font.pixelSize: Theme.micro
                    elide: Text.ElideRight
                }
            }
            onClicked: Ui.openSurface("notifications")
        }

        // Live load
        Column {
            width: parent.width
            spacing: 5

            RowLayout {
                width: parent.width
                spacing: 6
                Text {
                    text: "CPU"
                    color: Theme.inkFaint
                    font.family: Theme.mono
                    font.pixelSize: Theme.micro
                }
                Item { Layout.fillWidth: true }
                Text {
                    text: Stats.cpuLabel
                    color: Theme.inkSoft
                    font.family: Theme.mono
                    font.pixelSize: Theme.micro
                }
            }
            Meter {
                width: parent.width
                value: Stats.cpu
                accent: Theme.mint
                thickness: 3
            }

            RowLayout {
                width: parent.width
                spacing: 6
                Text {
                    text: "MEM"
                    color: Theme.inkFaint
                    font.family: Theme.mono
                    font.pixelSize: Theme.micro
                }
                Item { Layout.fillWidth: true }
                Text {
                    text: Stats.memoryLabel
                    color: Theme.inkSoft
                    font.family: Theme.mono
                    font.pixelSize: Theme.micro
                }
            }
            Meter {
                width: parent.width
                value: Stats.memory
                accent: Theme.ice
                thickness: 3
            }
        }

        // Throughput
        RowLayout {
            width: parent.width
            spacing: 6
            Text {
                text: "↓"
                color: Theme.mint
                font.family: Theme.mono
                font.pixelSize: Theme.label
            }
            Text {
                text: Net.receiveRate > 0 ? Fmt.bytesPerSecond(Net.receiveRate) : "idle"
                color: Theme.inkDim
                font.family: Theme.mono
                font.pixelSize: Theme.micro
            }
            Item { Layout.fillWidth: true }
            Text {
                text: "↑"
                color: Theme.plasma
                font.family: Theme.mono
                font.pixelSize: Theme.label
            }
            Text {
                text: Net.transmitRate > 0 ? Fmt.bytesPerSecond(Net.transmitRate) : "idle"
                color: Theme.inkDim
                font.family: Theme.mono
                font.pixelSize: Theme.micro
            }
        }

        Item { width: 1; height: 2 }

        // Quick controls
        Row {
            width: parent.width
            spacing: 6

            component RailToggle: Interactive {
                id: railButton
                property string glyph: "wifi"
                property bool on: false
                property color tint: Theme.accent
                width: 32
                height: 32
                implicitWidth: 32
                implicitHeight: 32

                Rectangle {
                    anchors.fill: parent
                    radius: Theme.r2
                    color: railButton.on ? Theme.alpha(railButton.tint, 0.18)
                                         : (railButton.active ? Theme.alpha(Theme.ink, 0.09)
                                                              : Theme.alpha(Theme.ink, 0.045))
                    border.width: 1
                    border.color: railButton.on ? Theme.alpha(railButton.tint, 0.35) : "transparent"
                    Behavior on color { ColorAnimation { duration: Motion.quick } }
                }
                Glyph {
                    anchors.centerIn: parent
                    name: railButton.glyph
                    size: 15
                    tint: railButton.on ? railButton.tint : Theme.inkDim
                }
            }

            RailToggle {
                glyph: Net.wifiEnabled ? "wifi" : "wifiOff"
                on: Net.wifiEnabled
                tint: Theme.ice
                onClicked: Net.setWifiEnabled(!Net.wifiEnabled)
            }
            RailToggle {
                glyph: "bluetooth"
                on: Net.bluetoothEnabled
                tint: Theme.plasma
                enabled: Net.bluetoothAvailable
                opacity: enabled ? 1 : 0.4
                onClicked: Net.setBluetoothEnabled(!Net.bluetoothEnabled)
            }
            RailToggle {
                glyph: "moon"
                on: Power.nightLightEnabled
                tint: Theme.warning
                enabled: Power.nightLightSupported
                opacity: enabled ? 1 : 0.4
                onClicked: Power.toggleNightLight()
            }
            RailToggle {
                glyph: Notify.doNotDisturb ? "bellOff" : "bell"
                on: Notify.doNotDisturb
                tint: Theme.ember
                onClicked: Notify.toggleDoNotDisturb()
            }

            Item { width: 1; height: 1 }

            // Icon only: the labelled variant overflowed the rail's width.
            Interactive {
                width: 32
                height: 32
                implicitWidth: 32
                implicitHeight: 32
                Accessible.name: "Control Centre"

                Rectangle {
                    anchors.fill: parent
                    radius: Theme.r2
                    color: parent.active ? Theme.alpha(Theme.ink, 0.09)
                                         : Theme.alpha(Theme.ink, 0.045)
                }
                Glyph {
                    anchors.centerIn: parent
                    name: "settings"
                    size: 15
                    tint: Theme.inkDim
                }
                onClicked: Ui.openSurface("settings")
            }
        }
    }
}
