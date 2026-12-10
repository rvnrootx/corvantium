import QtQuick
import "../Core"
import "../services"
import "../components"

// Island page: recent notifications.
Item {
    id: page

    property bool active: true
    opacity: active ? 1 : 0
    enabled: active

    Behavior on opacity {
        NumberAnimation { duration: Motion.quick; easing.type: Motion.outCurve }
    }

    Row {
        width: parent.width
        anchors.top: parent.top
        spacing: 8

        Text {
            text: Notify.unread > 0
                ? Notify.unread + (Notify.unread === 1 ? " unread signal" : " unread signals")
                : "All quiet"
            color: Notify.unread > 0 ? Theme.ink : Theme.inkDim
            font.family: Theme.sans
            font.pixelSize: Theme.body
        }

        Item { width: parent.width - 190; height: 1 }

        Interactive {
            width: 74
            height: 22
            implicitWidth: 74
            implicitHeight: 22
            onClicked: Notify.doNotDisturb = !Notify.doNotDisturb

            Rectangle {
                anchors.fill: parent
                radius: Theme.r1
                color: Notify.doNotDisturb ? Theme.alpha(Theme.ember, 0.18) : Theme.alpha(Theme.ink, 0.05)
            }
            Text {
                anchors.centerIn: parent
                text: Notify.doNotDisturb ? "DND ON" : "DND OFF"
                color: Notify.doNotDisturb ? Theme.ember : Theme.inkFaint
                font.family: Theme.mono
                font.pixelSize: 9
            }
        }

        Interactive {
            width: 44
            height: 22
            implicitWidth: 44
            implicitHeight: 22
            onClicked: Notify.clearAll()

            Text {
                anchors.centerIn: parent
                text: "CLEAR"
                color: Theme.inkFaint
                font.family: Theme.mono
                font.pixelSize: 9
            }
        }

        Interactive {
            width: 56
            height: 22
            implicitWidth: 56
            implicitHeight: 22
            onClicked: Ui.openSurface("notifications")

            Text {
                anchors.centerIn: parent
                text: "OPEN"
                color: Theme.accent
                font.family: Theme.mono
                font.pixelSize: 9
            }
        }
    }

    Column {
        width: parent.width
        anchors.top: parent.top
        anchors.topMargin: 30
        spacing: 2

        Repeater {
            model: Notify.items.slice(0, 5)

            delegate: Row {
                id: notificationRow
                required property var modelData

                width: page.width
                height: 30
                spacing: 8

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 30
                    height: 30
                    radius: 9
                    color: Theme.alpha(Theme.ink, 0.05)

                    Glyph {
                        anchors.centerIn: parent
                        name: "bell"
                        size: 12
                        tint: notificationRow.modelData.read ? Theme.inkFaint : Theme.accent
                    }
                }

                Column {
                    width: parent.width - 38 - 60
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 0

                    Text {
                        width: parent.width
                        text: notificationRow.modelData.summary || notificationRow.modelData.appName
                        color: notificationRow.modelData.read ? Theme.inkDim : Theme.ink
                        font.family: Theme.sans
                        font.pixelSize: Theme.label
                        elide: Text.ElideRight
                    }
                    Text {
                        width: parent.width
                        text: notificationRow.modelData.body || notificationRow.modelData.appName
                        color: Theme.inkFaint
                        font.family: Theme.sans
                        font.pixelSize: Theme.micro
                        elide: Text.ElideRight
                    }
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Fmt.relative(notificationRow.modelData.time)
                    color: Theme.inkFaint
                    font.family: Theme.mono
                    font.pixelSize: 9
                }
            }
        }

        Text {
            width: parent.width
            visible: Notify.items.length === 0
            text: "No notifications yet"
            color: Theme.inkFaint
            font.family: Theme.sans
            font.pixelSize: Theme.micro
        }
    }
}
