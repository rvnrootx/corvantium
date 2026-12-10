import QtQuick
import Quickshell
import "../Core"
import "../services"
import "../components"

// The island's expanded body.
//
// One sheet, five pages: media, network, sound, notifications and a timer. The
// page area cross-fades between pages, while the tab strip and the quick
// controls stay put so switching never loses context.
Item {
    id: root

    implicitHeight: 310

    property int page: 0

    readonly property var pages: [
        { "glyph": "music", "label": "Media" },
        { "glyph": "wifi", "label": "Network" },
        { "glyph": "volume", "label": "Sound" },
        { "glyph": "bell", "label": "Alerts" },
        { "glyph": "clock", "label": "Timer" }
    ]

    // ── Tabs ─────────────────────────────────────────────────────────────────
    Row {
        id: tabs
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: 26
        spacing: 4

        Repeater {
            model: root.pages

            delegate: Interactive {
                id: tab
                required property var modelData
                required property int index

                readonly property bool current: index === root.page

                width: tabText.width + tabIcon.width + 22
                height: 26
                implicitWidth: width
                implicitHeight: 26
                Accessible.name: modelData.label

                Rectangle {
                    anchors.fill: parent
                    radius: 13
                    color: tab.current ? Theme.alpha(Theme.accent, 0.16)
                                       : (tab.active ? Theme.alpha(Theme.ink, 0.08) : "transparent")
                    border.width: 1
                    border.color: tab.current ? Theme.alpha(Theme.accent, 0.32) : "transparent"

                    Behavior on color {
                        ColorAnimation { duration: Motion.quick }
                    }
                }

                Row {
                    anchors.centerIn: parent
                    spacing: 5

                    Glyph {
                        id: tabIcon
                        anchors.verticalCenter: parent.verticalCenter
                        name: tab.modelData.glyph
                        size: 11
                        tint: tab.current ? Theme.accent : Theme.inkFaint
                    }
                    Text {
                        id: tabText
                        anchors.verticalCenter: parent.verticalCenter
                        text: tab.modelData.label
                        color: tab.current ? Theme.accent : Theme.inkDim
                        font.family: Theme.mono
                        font.pixelSize: Theme.micro
                        font.letterSpacing: 0.6
                    }
                }

                onClicked: root.page = index
            }
        }

        Item { width: 1; height: 1 }

        // Real spectrum, only while audio is flowing.
        SpectrumBars {
            anchors.verticalCenter: parent.verticalCenter
            visible: Media.playing && Spectrum.bars.length > 0
            width: 22
            height: 12
            bars: 4
            accent: Theme.accent
        }

        Interactive {
            width: 18
            height: 18
            implicitWidth: 18
            implicitHeight: 18
            anchors.verticalCenter: parent.verticalCenter
            Accessible.name: "Collapse island"
            onClicked: Ui.collapseIsland()

            Rectangle {
                anchors.fill: parent
                radius: 9
                color: parent.active ? Theme.alpha(Theme.ink, 0.1) : "transparent"
            }
            Glyph {
                anchors.centerIn: parent
                name: "chevronDown"
                size: 11
                tint: Theme.inkDim
                rotation: 180
            }
        }
    }

    // ── Pages ────────────────────────────────────────────────────────────────
    Item {
        id: pageArea
        anchors.top: tabs.bottom
        anchors.topMargin: 10
        anchors.left: parent.left
        anchors.right: parent.right
        height: 236
        clip: true

        IslandMediaPage {
            anchors.fill: parent
            active: root.page === 0
        }
        IslandNetworkPage {
            anchors.fill: parent
            active: root.page === 1
        }
        IslandSoundPage {
            anchors.fill: parent
            active: root.page === 2
        }
        IslandNotificationsPage {
            anchors.fill: parent
            active: root.page === 3
        }
        IslandTimerPage {
            anchors.fill: parent
            active: root.page === 4
        }
    }

    // ── Quick controls (kept from the original signal rail) ───────────────────
    Row {
        id: footer
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        height: 30
        spacing: 6

        Interactive {
            width: 30
            height: 30
            implicitWidth: 30
            implicitHeight: 30
            onClicked: Ui.openSurface("notifications")

            Rectangle {
                anchors.fill: parent
                radius: Theme.r2
                color: Notify.unread > 0 ? Theme.alpha(Theme.ember, 0.16) : Theme.alpha(Theme.ink, 0.045)
            }
            Glyph {
                anchors.centerIn: parent
                name: Notify.doNotDisturb ? "bellOff" : "bell"
                size: 13
                tint: Notify.doNotDisturb ? Theme.ember : Theme.inkDim
            }
        }

        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6

            Text {
                text: "↓"
                color: Theme.mint
                font.family: Theme.mono
                font.pixelSize: Theme.micro
                anchors.verticalCenter: parent.verticalCenter
            }
            Text {
                text: Net.receiveRate > 0 ? Fmt.bytesPerSecond(Net.receiveRate) : "idle"
                color: Theme.inkFaint
                font.family: Theme.mono
                font.pixelSize: Theme.micro
                anchors.verticalCenter: parent.verticalCenter
            }
            Text {
                text: "↑"
                color: Theme.plasma
                font.family: Theme.mono
                font.pixelSize: Theme.micro
                anchors.verticalCenter: parent.verticalCenter
            }
            Text {
                text: Net.transmitRate > 0 ? Fmt.bytesPerSecond(Net.transmitRate) : "idle"
                color: Theme.inkFaint
                font.family: Theme.mono
                font.pixelSize: Theme.micro
                anchors.verticalCenter: parent.verticalCenter
            }
        }

        Item { width: 1; height: 1 }

        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6

            component RailToggle: Interactive {
                id: railButton
                property string glyph: "wifi"
                property bool on: false
                property color tint: Theme.accent
                width: 30
                height: 30
                implicitWidth: 30
                implicitHeight: 30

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
                    size: 14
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

            Interactive {
                width: 30
                height: 30
                implicitWidth: 30
                implicitHeight: 30
                Accessible.name: "Corvantium Settings"

                Rectangle {
                    anchors.fill: parent
                    radius: Theme.r2
                    color: parent.active ? Theme.alpha(Theme.ink, 0.09) : Theme.alpha(Theme.ink, 0.045)
                }
                Glyph {
                    anchors.centerIn: parent
                    name: "settings"
                    size: 14
                    tint: Theme.inkDim
                }
                onClicked: Ui.openSurface("settings")
            }
        }
    }
}
