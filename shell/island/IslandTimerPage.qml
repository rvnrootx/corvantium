import QtQuick
import "../Core"
import "../services"
import "../components"

// Island page: countdown timer.
//
// The timer lives in Services.Countdown, so closing the island does not stop
// it. When it ends the shell raises a notification and an on-screen display.
Item {
    id: page

    property bool active: true
    opacity: active ? 1 : 0
    enabled: active

    Behavior on opacity {
        NumberAnimation { duration: Motion.quick; easing.type: Motion.outCurve }
    }

    Column {
        anchors.centerIn: parent
        width: parent.width
        spacing: 12

        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: Countdown.finished ? "TIME"
                : (Countdown.idle ? "TIMER" : (Countdown.running ? "COUNTING" : "PAUSED"))
            color: Countdown.finished ? Theme.mint : Theme.accent
            font.family: Theme.mono
            font.pixelSize: Theme.micro
            font.letterSpacing: 1.8
            font.bold: true
        }

        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: Countdown.idle ? "5:00" : Countdown.label
            color: Countdown.finished ? Theme.mint : Theme.ink
            font.family: Theme.mono
            font.pixelSize: Theme.hero
            font.weight: Font.Light
        }

        Meter {
            width: parent.width - 80
            height: 3
            anchors.horizontalCenter: parent.horizontalCenter
            value: Countdown.fraction
            accent: Countdown.finished ? Theme.mint : Theme.accent
            thickness: 3
        }

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 6

            component Chip: Interactive {
                id: chip
                property string label: ""
                property bool filled: false
                width: Math.max(52, chipText.width + 22)
                height: 28
                implicitWidth: width
                implicitHeight: 28

                Rectangle {
                    anchors.fill: parent
                    radius: Theme.r1
                    color: chip.filled ? Theme.alpha(Theme.accent, 0.18)
                                       : (chip.active ? Theme.alpha(Theme.ink, 0.10)
                                                      : Theme.alpha(Theme.ink, 0.045))
                    border.width: 1
                    border.color: chip.filled ? Theme.alpha(Theme.accent, 0.4) : "transparent"
                }
                Text {
                    id: chipText
                    anchors.centerIn: parent
                    text: chip.label
                    color: chip.filled ? Theme.accent : Theme.inkDim
                    font.family: Theme.mono
                    font.pixelSize: Theme.micro
                }
            }

            Chip {
                label: Countdown.running ? "PAUSE" : (Countdown.remaining > 0 ? "RESUME" : "START")
                filled: !Countdown.running
                onClicked: Countdown.toggle()
            }
            Chip { label: "+1 MIN"; onClicked: Countdown.addMinutes(1) }
            Chip { label: "-1 MIN"; onClicked: Countdown.addMinutes(-1) }
            Chip { label: "RESET"; onClicked: Countdown.reset() }
        }

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 6

            Repeater {
                model: [1, 5, 10, 25]

                delegate: Chip {
                    id: preset
                    required property var modelData
                    label: modelData + " MIN"
                    filled: Countdown.running && Countdown.total === preset.modelData * 60
                    onClicked: Countdown.startMinutes(preset.modelData)
                }
            }
        }
    }
}
