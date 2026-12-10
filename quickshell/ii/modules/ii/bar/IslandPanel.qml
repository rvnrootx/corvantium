pragma ComponentBehavior: Bound

import qs
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions
import qs.modules.ii.mediaControls
import qs.modules.ii.sidebarRight
import qs.modules.ii.sidebarRight.pomodoro
import qs.modules.ii.sidebarRight.notifications
import qs.services
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Services.Mpris

// Expanded island body.
//
// Five pages share one sheet: media, network, sound, alerts and a timer. The
// page area cross-fades, the tab strip stays put, and the media page keeps the
// existing player card so nothing that worked before is lost.
Item {
    id: root

    required property MprisPlayer player
    property var lyricLines: []
    property string lyricPlain: ""
    property string lyricStatus: ""
    property int currentLyricIndex: -1
    property real playbackPosition: 0
    property real trackLength: 0
    property var brightnessMonitor: null

    property string page: "media"

    readonly property var pages: [
        { "key": "media", "icon": "play_circle", "label": Translation.tr("Media") },
        { "key": "network", "icon": "lan", "label": Translation.tr("Network") },
        { "key": "sound", "icon": "volume_up", "label": Translation.tr("Sound") },
        { "key": "alerts", "icon": "notifications", "label": Translation.tr("Alerts") },
        { "key": "timer", "icon": "timer", "label": Translation.tr("Timer") }
    ]

    readonly property var wifiNetworks: Network.friendlyWifiNetworks
    readonly property var bluetoothDevices: BluetoothStatus.friendlyDeviceList
    readonly property color textColor: Qt.rgba(1, 1, 1, 0.92)
    readonly property color subtextColor: Qt.rgba(1, 1, 1, 0.6)
    readonly property color faintColor: Qt.rgba(1, 1, 1, 0.38)
    readonly property color accentColor: Appearance.colors.colPrimary
    readonly property string timeLabel: {
        const total = Math.max(0, Math.floor(root.playbackPosition));
        return Math.floor(total / 60) + ":" + String(total % 60).padStart(2, "0");
    }

    readonly property string plainLyrics: root.lyricPlain || ""
    readonly property bool hasSynced: root.lyricLines.length > 0
    readonly property bool hasPlain: root.plainLyrics.trim() !== ""

    signal closeRequested
    signal settingsRequested
    signal mixerRequested
    signal themeRequested
    signal notificationsRequested

    ColumnLayout {
        anchors.fill: parent
        spacing: 6

        // ── Tabs ─────────────────────────────────────────────────────────────
        RowLayout {
            Layout.fillWidth: true
            spacing: 4

            Repeater {
                model: root.pages

                delegate: Rectangle {
                    id: tab
                    required property var modelData

                    readonly property bool current: tab.modelData.key === root.page

                    Layout.fillWidth: true
                    implicitHeight: 26
                    radius: 8
                    color: tab.current ? Qt.rgba(1, 1, 1, 0.16)
                        : (tabHover.hovered ? Qt.rgba(1, 1, 1, 0.09) : Qt.rgba(1, 1, 1, 0.04))
                    border.width: 1
                    border.color: tab.current ? Qt.rgba(1, 1, 1, 0.18) : "transparent"

                    Behavior on color {
                        ColorAnimation { duration: 120 }
                    }

                    RowLayout {
                        anchors.centerIn: parent
                        spacing: 4

                        MaterialSymbol {
                            text: tab.modelData.icon
                            iconSize: 15
                            color: tab.current ? root.textColor : root.subtextColor
                        }
                        StyledText {
                            visible: tab.width > 76
                            text: tab.modelData.label
                            font.pixelSize: Appearance.font.pixelSize.smallest
                            color: tab.current ? root.textColor : root.subtextColor
                        }
                    }

                    HoverHandler {
                        id: tabHover
                        cursorShape: Qt.PointingHandCursor
                    }

                    MouseArea {
                        anchors.fill: parent
                        onClicked: root.page = tab.modelData.key
                    }
                }
            }
        }

        // ── Page area (cross-fade) ───────────────────────────────────────────
        Item {
            id: pageArea
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true

            // Media ──────────────────────────────────────────────────────────
            Item {
                id: mediaPage
                anchors.fill: parent
                readonly property bool active: root.page === "media"
                opacity: active ? 1 : 0
                enabled: active
                visible: opacity > 0.01

                Behavior on opacity {
                    NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
                }

                ColumnLayout {
                    anchors.fill: parent
                    spacing: 6

                    Loader {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        active: root.player !== null
                        sourceComponent: PlayerControl {
                            player: root.player
                            showBackground: false
                            radius: 16
                        }
                    }

                    StyledText {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        visible: root.player === null
                        verticalAlignment: Text.AlignVCenter
                        horizontalAlignment: Text.AlignHCenter
                        font.pixelSize: Appearance.font.pixelSize.small
                        color: root.subtextColor
                        text: Translation.tr("Nothing playing")
                    }

                    // Synced lyrics: the current line sits in the middle and the
                    // column scrolls with playback.
                    Item {
                        id: lyricBox
                        Layout.fillWidth: true
                        Layout.preferredHeight: 92
                        clip: true
                        visible: root.player !== null

                        readonly property int rowHeight: 24
                        readonly property real targetOffset: root.hasSynced
                            ? Math.max(0, Math.min(Math.max(0, lyricColumn.height - height),
                                root.currentLyricIndex * rowHeight + rowHeight / 2 - height / 2))
                            : 0

                        Item {
                            anchors.fill: parent
                            visible: root.hasSynced

                            Column {
                                id: lyricColumn
                                width: lyricBox.width
                                y: -lyricBox.targetOffset
                                spacing: 0

                                Behavior on y {
                                    NumberAnimation { duration: 320; easing.type: Easing.OutCubic }
                                }

                                Repeater {
                                    model: root.lyricLines

                                    delegate: StyledText {
                                        id: lyricRow
                                        required property var modelData
                                        required property int index

                                        readonly property bool current: index === root.currentLyricIndex

                                        width: lyricBox.width
                                        height: lyricBox.rowHeight
                                        text: modelData.text
                                        color: current ? root.accentColor
                                            : (index < root.currentLyricIndex ? root.faintColor : root.subtextColor)
                                        font.pixelSize: current ? Appearance.font.pixelSize.small
                                                                : Appearance.font.pixelSize.smaller
                                        font.weight: current ? Font.DemiBold : Font.Normal
                                        verticalAlignment: Text.AlignVCenter
                                        elide: Text.ElideRight
                                        maximumLineCount: 1
                                    }
                                }
                            }
                        }

                        // Plain lyrics fallback.
                        Flickable {
                            anchors.fill: parent
                            visible: !root.hasSynced && root.hasPlain
                            clip: true
                            contentWidth: width
                            contentHeight: plainItem.implicitHeight
                            boundsBehavior: Flickable.StopAtBounds

                            StyledText {
                                id: plainItem
                                width: parent.width
                                text: root.plainLyrics
                                color: root.subtextColor
                                font.pixelSize: Appearance.font.pixelSize.smaller
                                wrapMode: Text.WordWrap
                            }
                        }

                        // Explicit empty state.
                        StyledText {
                            anchors.centerIn: parent
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            visible: !root.hasSynced && !root.hasPlain
                            wrapMode: Text.WordWrap
                            color: root.faintColor
                            font.pixelSize: Appearance.font.pixelSize.smaller
                            text: {
                                if (root.player === null)
                                    return Translation.tr("No track to follow");
                                if (root.lyricStatus === "loading")
                                    return Translation.tr("Listening for lyrics…");
                                if (root.lyricStatus === "offline" || root.lyricStatus === "error")
                                    return Translation.tr("Lyrics service unreachable");
                                if (root.lyricStatus === "metadata-missing")
                                    return Translation.tr("This track has no title or artist");
                                return Translation.tr("No lyrics found for this track");
                            }
                        }
                    }
                }
            }

            // Network ────────────────────────────────────────────────────────
            Item {
                anchors.fill: parent
                readonly property bool active: root.page === "network"
                opacity: active ? 1 : 0
                enabled: active
                visible: opacity > 0.01

                Behavior on opacity {
                    NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
                }

                RowLayout {
                    anchors.fill: parent
                    spacing: 14

                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: 4

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            MaterialSymbol {
                                text: Network.wifiEnabled ? "wifi" : "wifi_off"
                                iconSize: 16
                                color: Network.wifiEnabled ? root.textColor : root.faintColor
                            }
                            StyledText {
                                Layout.fillWidth: true
                                text: Network.wifiEnabled ? Translation.tr("Wi-Fi") : Translation.tr("Wi-Fi off")
                                color: root.textColor
                                font.pixelSize: Appearance.font.pixelSize.small
                                elide: Text.ElideRight
                            }
                            StyledSwitch {
                                checked: Network.wifiEnabled
                                onToggled: Network.enableWifi(!Network.wifiEnabled)
                            }
                        }

                        Repeater {
                            model: Network.wifiEnabled ? root.wifiNetworks.slice(0, 5) : []

                            delegate: PanelRow {
                                id: wifiRow
                                required property var modelData
                                Layout.fillWidth: true
                                label: wifiRow.modelData.ssid || Translation.tr("Hidden network")
                                detail: wifiRow.modelData.active ? Translation.tr("Connected") : ""
                                active: wifiRow.modelData.active
                                icon: "wifi"
                                onActivated: {
                                    if (wifiRow.modelData.active)
                                        return;
                                    Network.connectToWifiNetwork(wifiRow.modelData);
                                }
                            }
                        }

                        StyledText {
                            Layout.fillWidth: true
                            visible: !Network.wifiEnabled || root.wifiNetworks.length === 0
                            text: Network.wifiEnabled
                                ? Translation.tr("No networks in range")
                                : Translation.tr("Turn Wi-Fi on to scan")
                            color: root.faintColor
                            font.pixelSize: Appearance.font.pixelSize.smallest
                        }

                        Item { Layout.fillHeight: true }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: 4

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            MaterialSymbol {
                                text: BluetoothStatus.connected ? "bluetooth_connected" : "bluetooth"
                                iconSize: 16
                                color: BluetoothStatus.enabled ? root.textColor : root.faintColor
                            }
                            StyledText {
                                Layout.fillWidth: true
                                text: BluetoothStatus.firstActiveDevice?.name
                                    ?? (BluetoothStatus.enabled ? Translation.tr("Bluetooth") : Translation.tr("Bluetooth off"))
                                color: root.textColor
                                font.pixelSize: Appearance.font.pixelSize.small
                                elide: Text.ElideRight
                            }
                            StyledSwitch {
                                checked: BluetoothStatus.enabled
                                onToggled: {
                                    if (Bluetooth.defaultAdapter)
                                        Bluetooth.defaultAdapter.enabled = !Bluetooth.defaultAdapter.enabled;
                                }
                            }
                        }

                        Repeater {
                            model: BluetoothStatus.enabled ? root.bluetoothDevices.slice(0, 5) : []

                            delegate: PanelRow {
                                id: btRow
                                required property var modelData
                                Layout.fillWidth: true
                                label: btRow.modelData.name || btRow.modelData.address || Translation.tr("Unknown device")
                                detail: btRow.modelData.connected ? Translation.tr("Connected") : ""
                                active: btRow.modelData.connected
                                icon: "bluetooth"
                                onActivated: {
                                    if (btRow.modelData.connected) {
                                        if (typeof btRow.modelData.disconnect === "function")
                                            btRow.modelData.disconnect();
                                    } else if (typeof btRow.modelData.connect === "function") {
                                        btRow.modelData.connect();
                                    }
                                }
                            }
                        }

                        StyledText {
                            Layout.fillWidth: true
                            visible: !BluetoothStatus.enabled || root.bluetoothDevices.length === 0
                            text: BluetoothStatus.enabled
                                ? Translation.tr("No paired devices")
                                : Translation.tr("Turn Bluetooth on")
                            color: root.faintColor
                            font.pixelSize: Appearance.font.pixelSize.smallest
                        }

                        Item { Layout.fillHeight: true }
                    }
                }
            }

            // Sound ──────────────────────────────────────────────────────────
            Item {
                anchors.fill: parent
                readonly property bool active: root.page === "sound"
                opacity: active ? 1 : 0
                enabled: active
                visible: opacity > 0.01

                Behavior on opacity {
                    NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
                }

                ColumnLayout {
                    anchors.fill: parent
                    spacing: 8

                    // Reuses the sidebar's brightness + volume sliders as-is.
                    QuickSliders {
                        Layout.fillWidth: true
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        PanelToggle {
                            Layout.fillWidth: true
                            icon: "bedtime"
                            label: Translation.tr("Night light")
                            active: Hyprsunset.temperatureActive
                            onActivated: Hyprsunset.toggleTemperature()
                        }
                        PanelToggle {
                            Layout.fillWidth: true
                            icon: Audio.source?.audio?.muted ? "mic_off" : "mic"
                            label: Translation.tr("Microphone")
                            active: !(Audio.source?.audio?.muted ?? false)
                            onActivated: {
                                if (Audio.source?.audio)
                                    Audio.source.audio.muted = !Audio.source.audio.muted;
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        PanelToggle {
                            Layout.fillWidth: true
                            icon: Notifications.silent ? "notifications_off" : "notifications"
                            label: Translation.tr("Do not disturb")
                            active: Notifications.silent
                            onActivated: Notifications.silent = !Notifications.silent
                        }
                        PanelToggle {
                            Layout.fillWidth: true
                            icon: "graphic_eq"
                            label: Translation.tr("Mixer")
                            active: false
                            onActivated: root.mixerRequested()
                        }
                    }

                    Item { Layout.fillHeight: true }
                }
            }

            // Alerts ──────────────────────────────────────────────────────────
            Item {
                anchors.fill: parent
                readonly property bool active: root.page === "alerts"
                opacity: active ? 1 : 0
                enabled: active
                visible: opacity > 0.01

                Behavior on opacity {
                    NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
                }

                NotificationList {
                    anchors.fill: parent
                }
            }

            // Timer ───────────────────────────────────────────────────────────
            Item {
                anchors.fill: parent
                readonly property bool active: root.page === "timer"
                opacity: active ? 1 : 0
                enabled: active
                visible: opacity > 0.01

                Behavior on opacity {
                    NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
                }

                PomodoroTimer {
                    anchors.centerIn: parent
                    width: Math.min(parent.width, 360)
                    height: Math.min(parent.height, 300)
                }
            }
        }

        // ── Quick actions (kept from the previous card) ───────────────────────
        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            PanelIconButton {
                icon: "tune"
                tooltip: Translation.tr("Settings")
                onActivated: root.settingsRequested()
            }
            PanelIconButton {
                icon: "notifications"
                badge: Notifications.list.length > 0 ? String(Notifications.list.length) : ""
                tooltip: Translation.tr("Notifications")
                onActivated: root.notificationsRequested()
            }
            PanelIconButton {
                icon: "graphic_eq"
                tooltip: Translation.tr("Mixer")
                onActivated: root.mixerRequested()
            }
            PanelIconButton {
                icon: Appearance.m3colors.darkmode ? "light_mode" : "dark_mode"
                tooltip: Translation.tr("Theme")
                onActivated: root.themeRequested()
            }

            Item { Layout.fillWidth: true }

            PanelIconButton {
                icon: "keyboard_arrow_up"
                tooltip: Translation.tr("Collapse")
                onActivated: root.closeRequested()
            }
        }
    }

    // ── Small pieces ─────────────────────────────────────────────────────────
    component PanelRow: Rectangle {
        id: row
        property string icon: "circle"
        property string label: ""
        property string detail: ""
        property bool active: false
        signal activated

        implicitHeight: 26
        radius: 7
        color: row.active ? Qt.rgba(1, 1, 1, 0.12)
            : (rowHover.hovered ? Qt.rgba(1, 1, 1, 0.08) : "transparent")

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 7
            anchors.rightMargin: 7
            spacing: 6

            MaterialSymbol {
                text: row.icon
                iconSize: 13
                color: row.active ? root.accentColor : root.faintColor
            }
            StyledText {
                Layout.fillWidth: true
                text: row.label
                color: row.active ? root.textColor : root.subtextColor
                font.pixelSize: Appearance.font.pixelSize.smaller
                elide: Text.ElideRight
            }
            StyledText {
                visible: row.detail !== ""
                text: row.detail
                color: root.faintColor
                font.pixelSize: Appearance.font.pixelSize.smallest
            }
        }

        HoverHandler {
            id: rowHover
            cursorShape: Qt.PointingHandCursor
        }

        MouseArea {
            anchors.fill: parent
            onClicked: row.activated()
        }
    }

    component PanelToggle: Rectangle {
        id: toggle
        property string icon: ""
        property string label: ""
        property bool active: false
        signal activated

        implicitHeight: 34
        radius: 9
        color: toggle.active ? Qt.rgba(1, 1, 1, 0.18) : Qt.rgba(1, 1, 1, 0.06)
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, toggle.active ? 0.16 : 0.06)

        RowLayout {
            anchors.centerIn: parent
            spacing: 5

            MaterialSymbol {
                text: toggle.icon
                iconSize: 15
                color: Qt.rgba(1, 1, 1, toggle.active ? 0.95 : 0.65)
            }
            StyledText {
                text: toggle.label
                font.pixelSize: Appearance.font.pixelSize.smallest
                color: Qt.rgba(1, 1, 1, toggle.active ? 0.95 : 0.7)
                elide: Text.ElideRight
            }
        }

        HoverHandler {
            cursorShape: Qt.PointingHandCursor
        }

        MouseArea {
            anchors.fill: parent
            onClicked: toggle.activated()
        }
    }

    component PanelIconButton: Rectangle {
        id: button
        property string icon: ""
        property string tooltip: ""
        property string badge: ""
        signal activated

        implicitWidth: 30
        implicitHeight: 30
        radius: 9
        color: buttonHover.hovered ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.05)

        MaterialSymbol {
            anchors.centerIn: parent
            text: button.icon
            iconSize: 16
            color: Qt.rgba(1, 1, 1, 0.85)
        }

        HoverHandler {
            id: buttonHover
            cursorShape: Qt.PointingHandCursor
        }

        MouseArea {
            anchors.fill: parent
            onClicked: button.activated()
        }
    }
}
