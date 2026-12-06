import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.SystemTray
import "../Core"
import "../services"
import "../components"

// Status cluster: tray, audio, network, battery and clock.
Item {
    id: root

    implicitWidth: cluster.width + 16
    implicitHeight: 30

    property date now: new Date()

    Timer {
        interval: 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.now = new Date()
    }

    Surface {
        id: pill
        anchors.fill: parent
        radius: 15
        flat: true

        Row {
            id: cluster
            anchors.centerIn: parent
            spacing: 4

            Row {
                spacing: 2
                visible: SystemTray.items.values.length > 0

                Repeater {
                    model: SystemTray.items.values.slice(0, 4)

                    delegate: Interactive {
                        id: tray

                        required property var modelData
                        width: 20
                        height: 20
                        implicitWidth: 20
                        implicitHeight: 20

                        Rectangle {
                            anchors.fill: parent
                            radius: 6
                            color: tray.active ? Theme.alpha(Theme.ink, 0.1) : "transparent"
                        }

                        Image {
                            anchors.centerIn: parent
                            width: 15
                            height: 15
                            sourceSize.width: 32
                            sourceSize.height: 32
                            fillMode: Image.PreserveAspectFit
                            source: tray.modelData.icon
                            smooth: true
                        }

                        onClicked: {
                            if (typeof tray.modelData.activate === "function")
                                tray.modelData.activate();
                        }
                        onRightClicked: {
                            if (typeof tray.modelData.secondaryActivate === "function")
                                tray.modelData.secondaryActivate();
                        }
                    }
                }

                Rectangle {
                    width: 1
                    height: 12
                    anchors.verticalCenter: parent.verticalCenter
                    color: Theme.alpha(Theme.ink, 0.09)
                }
            }

            // Audio
            Interactive {
                width: audioRow.width + 10
                height: 20
                implicitHeight: 20
                onClicked: Ui.openSurface("control")

                Rectangle {
                    anchors.fill: parent
                    radius: 7
                    color: parent.active ? Theme.alpha(Theme.ink, 0.1) : "transparent"
                }
                Row {
                    id: audioRow
                    anchors.centerIn: parent
                    spacing: 4
                    Glyph {
                        name: Audio.muted ? "volumeMute" : "volume"
                        size: 11
                        tint: Audio.muted ? Theme.warning : Theme.inkDim
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Text {
                        text: Math.round(Audio.volume * 100) + "%"
                        color: Theme.inkDim
                        font.family: Theme.mono
                        font.pixelSize: Theme.micro
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
            }

            // Network
            Interactive {
                width: 20
                height: 20
                implicitWidth: 20
                implicitHeight: 20
                onClicked: Ui.openSurface("control")

                Rectangle {
                    anchors.fill: parent
                    radius: 6
                    color: parent.active ? Theme.alpha(Theme.ink, 0.1) : "transparent"
                }
                Glyph {
                    anchors.centerIn: parent
                    name: Net.wifiEnabled ? "wifi" : "wifiOff"
                    size: 11
                    tint: Net.connectedWifi ? Theme.ice : Theme.inkFaint
                }
            }

            // Battery
            Row {
                spacing: 3
                visible: Power.batteryReady
                anchors.verticalCenter: parent.verticalCenter

                Glyph {
                    name: Power.charging ? "batteryCharging" : "battery"
                    size: 11
                    tint: Power.level < 0.15 && !Power.charging ? Theme.danger : Theme.inkDim
                    anchors.verticalCenter: parent.verticalCenter
                }
                Text {
                    text: Math.round(Power.level * 100) + "%"
                    color: Theme.inkDim
                    font.family: Theme.mono
                    font.pixelSize: Theme.micro
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            Rectangle {
                width: 1
                height: 12
                anchors.verticalCenter: parent.verticalCenter
                color: Theme.alpha(Theme.ink, 0.09)
            }

            // Clock
            Interactive {
                width: clockRow.width + 10
                height: 22
                implicitHeight: 22
                onClicked: Ui.openSurface("notifications")

                Rectangle {
                    anchors.fill: parent
                    radius: 7
                    color: parent.active ? Theme.alpha(Theme.ink, 0.1) : "transparent"
                }
                Row {
                    id: clockRow
                    anchors.centerIn: parent
                    spacing: 6
                    Text {
                        text: Fmt.clock(root.now)
                        color: Theme.ink
                        font.family: Theme.mono
                        font.pixelSize: Theme.label + 1
                        font.bold: true
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Text {
                        text: Qt.formatDate(root.now, "ddd d MMM").toUpperCase()
                        color: Theme.inkFaint
                        font.family: Theme.mono
                        font.pixelSize: Theme.micro
                        font.letterSpacing: 0.6
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
            }
        }
    }
}
