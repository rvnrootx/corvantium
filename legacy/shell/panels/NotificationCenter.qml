import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Wayland
import "../Core"
import "../services"
import "../components"

// Notification Centre: calendar, grouped history, DND and clear-all.
PanelWindow {
    id: win

    readonly property var targetScreen: {
        const screens = Quickshell.screens;
        for (let i = 0; i < screens.length; i++) {
            if (screens[i].name === Ui.focusedScreen)
                return screens[i];
        }
        return screens.length > 0 ? screens[0] : null;
    }

    screen: win.targetScreen
    visible: Ui.notificationCenterOpen && !Ui.overviewOpen
    color: "transparent"
    exclusiveZone: 0

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "corvantium:notifications"
    WlrLayershell.keyboardFocus: Ui.notificationCenterOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    property var groups: []
    property int monthOffset: 0
    property date now: new Date()

    function rebuild() {
        win.groups = Notify.grouped();
    }

    Connections {
        target: Notify
        function onItemsChanged() { win.rebuild(); }
    }

    Component.onCompleted: win.rebuild()

    Timer {
        interval: 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: win.now = new Date()
    }

    function monthStart() {
        const base = new Date(win.now.getFullYear(), win.now.getMonth() + win.monthOffset, 1);
        return base;
    }

    function cellDate(index) {
        const first = win.monthStart();
        const mondayOffset = (first.getDay() + 6) % 7;
        return new Date(first.getFullYear(), first.getMonth(), index - mondayOffset + 1);
    }

    function isToday(date) {
        const today = win.now;
        return date.getDate() === today.getDate()
            && date.getMonth() === today.getMonth()
            && date.getFullYear() === today.getFullYear();
    }

    function close() {
        Ui.closeSurface();
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.alpha(Theme.void0, 0.12)

        TapHandler { onTapped: win.close() }
    }

    Surface {
        id: panel

        anchors.right: parent.right
        anchors.rightMargin: 14
        anchors.top: parent.top
        anchors.topMargin: 48
        width: Math.min(400, win.width - 28)
        height: Math.min(640, win.height - 76)
        radius: Theme.r5
        topColor: Theme.glassFloatTop
        bottomColor: Theme.glassFloatBottom
        rimColor: Theme.alpha(Theme.ink, 0.13)

        Item {
            anchors.fill: parent
            anchors.margins: 18

            ColumnLayout {
                width: parent.width
                height: parent.height
                spacing: 12

                // Header
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0
                        Text {
                            text: Fmt.clock(win.now)
                            color: Theme.ink
                            font.family: Theme.mono
                            font.pixelSize: Theme.display
                            font.bold: true
                        }
                        Text {
                            text: Fmt.longDate(win.now)
                            color: Theme.inkDim
                            font.family: Theme.sans
                            font.pixelSize: Theme.body
                        }
                    }

                    Interactive {
                        width: 30
                        height: 30
                        implicitWidth: 30
                        implicitHeight: 30
                        onClicked: Notify.toggleDoNotDisturb()
                        Rectangle {
                            anchors.fill: parent
                            radius: 10
                            color: Notify.doNotDisturb ? Theme.alpha(Theme.ember, 0.18)
                                                       : (parent.active ? Theme.alpha(Theme.ink, 0.1) : "transparent")
                        }
                        Glyph {
                            anchors.centerIn: parent
                            name: Notify.doNotDisturb ? "bellOff" : "bell"
                            size: 13
                            tint: Notify.doNotDisturb ? Theme.ember : Theme.inkDim
                        }
                    }

                    Interactive {
                        width: 30
                        height: 30
                        implicitWidth: 30
                        implicitHeight: 30
                        visible: Notify.hasItems
                        onClicked: Notify.clearAll()
                        Rectangle {
                            anchors.fill: parent
                            radius: 10
                            color: parent.active ? Theme.alpha(Theme.ink, 0.1) : "transparent"
                        }
                        Glyph { anchors.centerIn: parent; name: "trash"; size: 12; tint: Theme.inkDim }
                    }

                    Interactive {
                        width: 30
                        height: 30
                        implicitWidth: 30
                        implicitHeight: 30
                        onClicked: win.close()
                        Rectangle {
                            anchors.fill: parent
                            radius: 10
                            color: parent.active ? Theme.alpha(Theme.ink, 0.1) : "transparent"
                        }
                        Glyph { anchors.centerIn: parent; name: "close"; size: 11; tint: Theme.inkDim }
                    }
                }

                // Calendar
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: calendar.implicitHeight + 20
                    radius: Theme.r3
                    color: Theme.alpha(Theme.ink, 0.035)
                    border.width: 1
                    border.color: Theme.alpha(Theme.ink, 0.035)

                    ColumnLayout {
                        id: calendar
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 6

                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                Layout.fillWidth: true
                                text: Qt.formatDate(win.monthStart(), "MMMM yyyy")
                                color: Theme.inkSoft
                                font.family: Theme.sans
                                font.pixelSize: Theme.body
                                font.weight: Font.DemiBold
                            }
                            Interactive {
                                width: 20
                                height: 20
                                implicitWidth: 20
                                implicitHeight: 20
                                onClicked: win.monthOffset = win.monthOffset - 1
                                Glyph { anchors.centerIn: parent; name: "chevronLeft"; size: 9; tint: Theme.inkDim }
                            }
                            Interactive {
                                width: 20
                                height: 20
                                implicitWidth: 20
                                implicitHeight: 20
                                onClicked: win.monthOffset = win.monthOffset + 1
                                Glyph { anchors.centerIn: parent; name: "chevronRight"; size: 9; tint: Theme.inkDim }
                            }
                        }

                        Row {
                            Layout.fillWidth: true
                            spacing: 0
                            Repeater {
                                model: ["M", "T", "W", "T", "F", "S", "S"]
                                delegate: Text {
                                    required property var modelData
                                    width: calendar.width / 7
                                    horizontalAlignment: Text.AlignHCenter
                                    text: modelData
                                    color: Theme.inkFaint
                                    font.family: Theme.mono
                                    font.pixelSize: 8
                                }
                            }
                        }

                        Grid {
                            Layout.fillWidth: true
                            columns: 7
                            rows: 6
                            rowSpacing: 2

                            Repeater {
                                model: 42
                                delegate: Item {
                                    id: dayCell
                                    required property int index
                                    width: calendar.width / 7
                                    height: 22

                                    readonly property date cellDate: win.cellDate(dayCell.index)
                                    readonly property bool inMonth: dayCell.cellDate.getMonth() === win.monthStart().getMonth()
                                    readonly property bool today: win.isToday(dayCell.cellDate)

                                    Rectangle {
                                        anchors.centerIn: parent
                                        width: 20
                                        height: 20
                                        radius: 10
                                        color: dayCell.today ? Theme.accent : "transparent"
                                        opacity: dayCell.inMonth ? 1 : 0.35
                                    }
                                    Text {
                                        anchors.centerIn: parent
                                        text: dayCell.cellDate.getDate()
                                        color: dayCell.today ? Theme.onAccent
                                            : (dayCell.inMonth ? Theme.inkSoft : Theme.inkFaint)
                                        font.family: Theme.mono
                                        font.pixelSize: 9
                                        font.bold: dayCell.today
                                    }
                                }
                            }
                        }
                    }
                }

                // Notification list
                Text {
                    Layout.fillWidth: true
                    visible: Notify.doNotDisturb
                    text: "Do not disturb is on — notifications are collected silently."
                    color: Theme.inkFaint
                    font.family: Theme.sans
                    font.pixelSize: Theme.micro
                    wrapMode: Text.WordWrap
                }

                Flickable {
                    id: listArea

                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    contentHeight: listColumn.implicitHeight
                    boundsBehavior: Flickable.StopAtBounds

                    ScrollBar.vertical: ScrollBar {
                        policy: ScrollBar.AsNeeded
                        contentItem: Rectangle {
                            implicitWidth: 3
                            radius: 2
                            color: Theme.alpha(Theme.ink, 0.16)
                        }
                    }

                    ColumnLayout {
                        id: listColumn
                        width: listArea.width
                        spacing: 10

                        // Empty state
                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.topMargin: 24
                            spacing: 8
                            visible: !Notify.hasItems

                            Glyph {
                                name: "bell"
                                size: 22
                                tint: Theme.inkFaint
                                Layout.alignment: Qt.AlignHCenter
                            }
                            Text {
                                Layout.fillWidth: true
                                text: Notify.daemonConflict
                                    ? "Another notification daemon owns this session."
                                    : "No signals yet."
                                color: Theme.inkDim
                                font.family: Theme.sans
                                font.pixelSize: Theme.body
                                horizontalAlignment: Text.AlignHCenter
                            }
                            Text {
                                Layout.fillWidth: true
                                text: Notify.daemonConflict
                                    ? "Corvantium stands down instead of competing for org.freedesktop.Notifications."
                                    : "Notifications from applications will collect here."
                                color: Theme.inkFaint
                                font.family: Theme.sans
                                font.pixelSize: Theme.micro
                                wrapMode: Text.WordWrap
                                horizontalAlignment: Text.AlignHCenter
                            }
                        }

                        Repeater {
                            model: win.groups

                            delegate: ColumnLayout {
                                id: group
                                required property var modelData
                                Layout.fillWidth: true
                                spacing: 4

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 6
                                    Text {
                                        text: group.modelData.appName
                                        color: Theme.accent
                                        font.family: Theme.mono
                                        font.pixelSize: Theme.micro
                                        font.letterSpacing: 0.8
                                        font.capitalization: Font.AllUppercase
                                    }
                                    Rectangle {
                                        Layout.fillWidth: true
                                        height: 1
                                        color: Theme.alpha(Theme.ink, 0.06)
                                    }
                                    Text {
                                        text: group.modelData.entries.length
                                        color: Theme.inkFaint
                                        font.family: Theme.mono
                                        font.pixelSize: 8
                                    }
                                }

                                Repeater {
                                    model: group.modelData.entries

                                    delegate: Rectangle {
                                        id: card
                                        required property var modelData
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: cardContent.implicitHeight + 20
                                        radius: Theme.r2
                                        color: card.hovered ? Theme.alpha(Theme.ink, 0.075)
                                                            : (card.modelData.read ? Theme.alpha(Theme.ink, 0.035)
                                                                                   : Theme.alpha(Theme.ink, 0.055))
                                        border.width: 1
                                        border.color: card.modelData.read ? "transparent"
                                                                          : Theme.alpha(Theme.accent, 0.12)

                                        property bool hovered: hoverHandler.hovered

                                        HoverHandler { id: hoverHandler }

                                        Behavior on color {
                                            ColorAnimation { duration: Motion.quick }
                                        }

                                        ColumnLayout {
                                            id: cardContent
                                            anchors.fill: parent
                                            anchors.margins: 10
                                            spacing: 4

                                            RowLayout {
                                                Layout.fillWidth: true
                                                spacing: 6

                                                Text {
                                                    Layout.fillWidth: true
                                                    text: card.modelData.summary
                                                    color: Theme.ink
                                                    font.family: Theme.sans
                                                    font.pixelSize: Theme.body
                                                    font.weight: Font.DemiBold
                                                    elide: Text.ElideRight
                                                }
                                                Text {
                                                    text: Fmt.relative(card.modelData.time)
                                                    color: Theme.inkFaint
                                                    font.family: Theme.mono
                                                    font.pixelSize: 8
                                                }
                                                Interactive {
                                                    width: 16
                                                    height: 16
                                                    implicitWidth: 16
                                                    implicitHeight: 16
                                                    onClicked: Notify.dismiss(card.modelData)
                                                    Glyph {
                                                        anchors.centerIn: parent
                                                        name: "close"
                                                        size: 8
                                                        tint: Theme.inkFaint
                                                    }
                                                }
                                            }

                                            Text {
                                                Layout.fillWidth: true
                                                visible: card.modelData.body !== ""
                                                text: card.modelData.body
                                                color: Theme.inkDim
                                                font.family: Theme.sans
                                                font.pixelSize: Theme.micro
                                                wrapMode: Text.WordWrap
                                                maximumLineCount: 4
                                                elide: Text.ElideRight
                                            }

                                            RowLayout {
                                                Layout.fillWidth: true
                                                spacing: 6
                                                visible: card.modelData.actions && card.modelData.actions.length > 0

                                                Repeater {
                                                    model: card.modelData.actions

                                                    delegate: Interactive {
                                                        id: actionButton
                                                        required property var modelData
                                                        height: 22
                                                        implicitHeight: 22
                                                        width: actionLabel.width + 16

                                                        Rectangle {
                                                            anchors.fill: parent
                                                            radius: 7
                                                            color: actionButton.active ? Theme.alpha(Theme.accent, 0.16)
                                                                                       : Theme.alpha(Theme.ink, 0.06)
                                                        }
                                                        Text {
                                                            id: actionLabel
                                                            anchors.centerIn: parent
                                                            text: actionButton.modelData.text
                                                            color: Theme.accent
                                                            font.family: Theme.mono
                                                            font.pixelSize: 8
                                                        }
                                                        onClicked: Notify.invoke(card.modelData, actionButton.modelData)
                                                    }
                                                }
                                            }
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            acceptedButtons: Qt.MiddleButton
                                            onPressed: Notify.dismiss(card.modelData)
                                        }
                                    }
                                }
                            }
                        }

                        Item { Layout.fillHeight: true; Layout.preferredHeight: 8 }
                    }
                }
            }
        }
    }

    Shortcut {
        sequence: "Escape"
        enabled: Ui.notificationCenterOpen
        onActivated: win.close()
    }
}
