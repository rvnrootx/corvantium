import QtQuick
import QtQuick.Layouts
import "../Core"
import "../services"
import "../components"

// Island page: Wi-Fi and Bluetooth. Every row reads live NetworkManager and
// BlueZ state through Net, and every press writes it back.
Item {
    id: page

    property bool active: true
    opacity: active ? 1 : 0
    enabled: active

    Behavior on opacity {
        NumberAnimation { duration: Motion.quick; easing.type: Motion.outCurve }
    }

    Row {
        anchors.fill: parent
        spacing: 18

        // ── Wi-Fi ────────────────────────────────────────────────────────────
        Column {
            width: (page.width - 18) / 2
            spacing: 8

            RowLayout {
                width: parent.width
                spacing: 8

                Glyph {
                    name: Net.wifiEnabled ? "wifi" : "wifiOff"
                    size: 13
                    tint: Net.wifiEnabled ? Theme.ice : Theme.inkFaint
                }
                Text {
                    Layout.fillWidth: true
                    text: Net.wifiEnabled ? (Net.wifiLabel) : "Wi-Fi off"
                    color: Theme.ink
                    font.family: Theme.sans
                    font.pixelSize: Theme.body
                    elide: Text.ElideRight
                }
                Switch {
                    checked: Net.wifiEnabled
                    interactive: Net.wifiAvailable
                    accent: Theme.ice
                    opacity: Net.wifiAvailable ? 1 : 0.4
                    onToggled: value => Net.setWifiEnabled(value)
                }
            }

            Column {
                width: parent.width
                spacing: 2

                Repeater {
                    model: Net.wifiEnabled ? Net.wifiNetworks.slice(0, 5) : []

                    delegate: Interactive {
                        id: networkRow
                        required property var modelData

                        width: page.width / 2
                        height: 26

                        Rectangle {
                            anchors.fill: parent
                            radius: Theme.r1
                            color: networkRow.modelData.connected
                                ? Theme.alpha(Theme.mint, 0.10)
                                : (networkRow.active ? Theme.alpha(Theme.ink, 0.07) : "transparent")
                        }
                        Row {
                            anchors.fill: parent
                            anchors.leftMargin: 7
                            anchors.rightMargin: 7
                            spacing: 7

                            Glyph {
                                anchors.verticalCenter: parent.verticalCenter
                                name: "wifi"
                                size: 10
                                tint: networkRow.modelData.connected ? Theme.mint : Theme.inkFaint
                                opacity: Math.max(0.3, (networkRow.modelData.signalStrength || 0) / 100)
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - 40
                                text: networkRow.modelData.name || "Hidden network"
                                color: networkRow.modelData.connected ? Theme.ink : Theme.inkSoft
                                font.family: Theme.sans
                                font.pixelSize: Theme.label
                                elide: Text.ElideRight
                            }
                            Glyph {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: networkRow.modelData.connected
                                name: "check"
                                size: 9
                                tint: Theme.mint
                            }
                        }

                        onClicked: {
                            if (networkRow.modelData.connected)
                                return;
                            Net.connectTo(networkRow.modelData, "");
                        }
                    }
                }

                Text {
                    width: parent.width
                    visible: !Net.wifiEnabled || Net.wifiNetworks.length === 0
                    text: Net.wifiEnabled ? "No networks in range" : "Turn Wi-Fi on to scan"
                    color: Theme.inkFaint
                    font.family: Theme.sans
                    font.pixelSize: Theme.micro
                }

                Text {
                    width: parent.width
                    visible: Net.lastError !== ""
                    text: Net.lastError
                    color: Theme.danger
                    font.family: Theme.sans
                    font.pixelSize: Theme.micro
                    elide: Text.ElideRight
                }
            }
        }

        // ── Bluetooth ────────────────────────────────────────────────────────
        Column {
            width: (page.width - 18) / 2
            spacing: 8

            RowLayout {
                width: parent.width
                spacing: 8

                Glyph {
                    name: "bluetooth"
                    size: 13
                    tint: Net.bluetoothEnabled ? Theme.plasma : Theme.inkFaint
                }
                Text {
                    Layout.fillWidth: true
                    text: !Net.bluetoothAvailable
                        ? "No adapter"
                        : (Net.connectedDevices.length > 0
                            ? Net.connectedDevices[0].name
                            : (Net.discovering ? "Scanning…" : "Bluetooth off"))
                    color: Theme.ink
                    font.family: Theme.sans
                    font.pixelSize: Theme.body
                    elide: Text.ElideRight
                }
                Interactive {
                    width: 22
                    height: 22
                    implicitWidth: 22
                    implicitHeight: 22
                    visible: Net.bluetoothAvailable && Net.bluetoothEnabled
                    onClicked: Net.toggleDiscovery()

                    Glyph {
                        anchors.centerIn: parent
                        name: "search"
                        size: 11
                        tint: Net.discovering ? Theme.plasma : Theme.inkDim
                    }
                }
                Switch {
                    checked: Net.bluetoothEnabled
                    interactive: Net.bluetoothAvailable
                    accent: Theme.plasma
                    opacity: Net.bluetoothAvailable ? 1 : 0.4
                    onToggled: value => Net.setBluetoothEnabled(value)
                }
            }

            Column {
                width: parent.width
                spacing: 2

                Repeater {
                    model: Net.bluetoothEnabled ? Net.bluetoothDevices.slice(0, 5) : []

                    delegate: Interactive {
                        id: deviceRow
                        required property var modelData

                        width: page.width / 2
                        height: 26

                        Rectangle {
                            anchors.fill: parent
                            radius: Theme.r1
                            color: deviceRow.modelData.connected
                                ? Theme.alpha(Theme.plasma, 0.10)
                                : (deviceRow.active ? Theme.alpha(Theme.ink, 0.07) : "transparent")
                        }
                        Row {
                            anchors.fill: parent
                            anchors.leftMargin: 7
                            anchors.rightMargin: 7
                            spacing: 7

                            Glyph {
                                anchors.verticalCenter: parent.verticalCenter
                                name: "bluetooth"
                                size: 10
                                tint: deviceRow.modelData.connected ? Theme.plasma : Theme.inkFaint
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - 60
                                text: deviceRow.modelData.name || deviceRow.modelData.address || "Unknown device"
                                color: Theme.inkSoft
                                font.family: Theme.sans
                                font.pixelSize: Theme.label
                                elide: Text.ElideRight
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: deviceRow.modelData.connected ? "on" : "off"
                                color: deviceRow.modelData.connected ? Theme.plasma : Theme.inkFaint
                                font.family: Theme.mono
                                font.pixelSize: 9
                            }
                        }

                        onClicked: Net.connectDevice(deviceRow.modelData)
                    }
                }

                Text {
                    width: parent.width
                    visible: !Net.bluetoothEnabled || Net.bluetoothDevices.length === 0
                    text: Net.bluetoothEnabled ? "No paired devices" : "Turn Bluetooth on"
                    color: Theme.inkFaint
                    font.family: Theme.sans
                    font.pixelSize: Theme.micro
                }
            }
        }
    }
}
