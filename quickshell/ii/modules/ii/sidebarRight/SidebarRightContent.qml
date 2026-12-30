import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions
import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Widgets

import qs.modules.ii.sidebarRight.bluetoothDevices
import qs.modules.ii.sidebarRight.wifiNetworks
import qs.modules.ii.sidebarRight

// Control centre: two connectivity cards, tall brightness/volume sliders and a
// notification feed. Flat dark panels, wide corner radii, no separators.
Item {
    id: root
    property int sidebarWidth: Appearance.sizes.sidebarWidth
    property int sidebarPadding: 12
    property string settingsQmlPath: Quickshell.shellPath("settings.qml")
    property bool showBluetoothDialog: false
    property bool showWifiDialog: false
    property bool notificationsCollapsed: false

    property string pendingSessionAction: ""
    property int sessionCountdown: 0
    property string sessionStatus: SessionControl.status

    readonly property var brightnessMonitor: Brightness.getMonitorForScreen(root.QsWindow.window?.screen)
    readonly property color panelColor: ColorUtils.applyAlpha(Appearance.colors.colOnLayer0, Appearance.m3colors.darkmode ? 0.055 : 0.04)
    readonly property color panelBorder: ColorUtils.applyAlpha(Appearance.colors.colOnLayer0, 0.08)

    function armSessionAction(action) {
        if (root.pendingSessionAction === action) {
            root.runSessionAction(action);
            return;
        }
        root.pendingSessionAction = action;
        root.sessionCountdown = 5;
        root.sessionStatus = "";
    }

    function cancelSessionAction() {
        root.pendingSessionAction = "";
        root.sessionCountdown = 0;
        SessionControl.status = Translation.tr("Cancelled.");
    }

    function runSessionAction(action) {
        root.pendingSessionAction = "";
        root.sessionCountdown = 0;
        if (action === "logout")
            SessionControl.logout();
        else if (action === "reboot")
            SessionControl.reboot();
        else if (action === "poweroff")
            SessionControl.poweroff();
    }

    // (Process components moved to services/SessionControl.qml)

    Timer {
        id: sessionCountdownTimer
        interval: 1000
        repeat: true
        running: root.pendingSessionAction !== ""
        onTriggered: {
            root.sessionCountdown -= 1;
            if (root.sessionCountdown <= 0) {
                sessionCountdownTimer.stop();
                const action = root.pendingSessionAction;
                if (action !== "")
                    root.runSessionAction(action);
            }
        }
    }


    Connections {
        target: GlobalStates
        function onSidebarRightOpenChanged() {
            if (!GlobalStates.sidebarRightOpen) {
                root.showWifiDialog = false;
                root.showBluetoothDialog = false;
            }
        }
    }

    implicitHeight: sidebarBackground.implicitHeight
    implicitWidth: sidebarBackground.implicitWidth

    StyledRectangularShadow {
        target: sidebarBackground
    }

    Rectangle {
        id: sidebarBackground
        anchors.fill: parent
        implicitHeight: parent.height - Appearance.sizes.hyprlandGapsOut * 2
        implicitWidth: sidebarWidth - Appearance.sizes.hyprlandGapsOut * 2
        radius: 20
        color: ColorUtils.mix(Appearance.colors.colLayer0, "#000000", Appearance.m3colors.darkmode ? 0.3 : 0.02)
        border.width: 1
        border.color: ColorUtils.applyAlpha(Appearance.colors.colOnLayer0, 0.10)

        ColumnLayout {
            anchors {
                fill: parent
                margins: root.sidebarPadding
            }
            spacing: 10

            RowLayout { // Clock, battery, settings
                Layout.fillWidth: true
                Layout.leftMargin: 4
                Layout.rightMargin: 2
                Layout.topMargin: 2
                spacing: 8

                StyledText {
                    text: DateTime.time
                    font.pixelSize: Math.round(24 * Appearance.font.scale)
                    font.weight: Font.Bold
                    color: Appearance.colors.colOnLayer0
                }
                StyledText {
                    Layout.alignment: Qt.AlignBottom
                    Layout.bottomMargin: 4
                    text: Qt.locale().toString(DateTime.clock.date, "ddd, MMM d")
                    font.pixelSize: Appearance.font.pixelSize.smaller
                    color: Appearance.colors.colSubtext
                }

                Item { Layout.fillWidth: true }

                Rectangle { // Battery pill
                    visible: Battery.available
                    implicitWidth: batteryRow.implicitWidth + 18
                    implicitHeight: 26
                    radius: 13
                    color: root.panelColor
                    border.width: 1
                    border.color: root.panelBorder

                    RowLayout {
                        id: batteryRow
                        anchors.centerIn: parent
                        spacing: 6

                        StyledText {
                            text: Math.round(Battery.percentage * 100) + "%"
                            font.pixelSize: Appearance.font.pixelSize.smaller
                            font.family: Appearance.font.family.monospace
                            color: Appearance.colors.colOnLayer0
                        }
                        Rectangle { // Tiny battery shell
                            implicitWidth: 20
                            implicitHeight: 10
                            radius: 3
                            color: "transparent"
                            border.width: 1
                            border.color: Appearance.colors.colSubtext

                            Rectangle {
                                x: 2
                                y: 2
                                height: parent.height - 4
                                width: Math.max(1, (parent.width - 4) * Math.max(0, Math.min(1, Battery.percentage)))
                                radius: 1
                                color: Battery.isLow ? Appearance.colors.colError : Appearance.colors.colPrimary
                            }
                        }
                    }
                }

                IconButton {
                    icon: "settings"
                    onActivated: {
                        GlobalStates.sidebarRightOpen = false;
                        Quickshell.execDetached(["qs", "-p", root.settingsQmlPath]);
                    }
                }
            }

            Item { // Connectivity cards beside the two slider tiles
                Layout.fillWidth: true
                Layout.preferredHeight: 158

                readonly property int sliderCellWidth: 148

                ColumnLayout {
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    anchors.left: parent.left
                    width: Math.max(120, parent.width - parent.sliderCellWidth - 10)
                    spacing: 10

                    ConnectivityCard {
                        icon: Network.ethernet ? "settings_ethernet" : (Network.wifiEnabled ? "wifi" : "wifi_off")
                        label: Translation.tr("Wi-Fi")
                        subtitle: Network.wifiEnabled
                            ? (Network.networkName !== "" ? Network.networkName : Translation.tr("Connected"))
                            : Translation.tr("Off")
                        active: Network.wifiEnabled
                        onToggled: Network.toggleWifi()
                        onOpened: root.showWifiDialog = true
                    }

                    ConnectivityCard {
                        icon: BluetoothStatus.connected ? "bluetooth_connected" : (BluetoothStatus.enabled ? "bluetooth" : "bluetooth_disabled")
                        label: Translation.tr("Bluetooth")
                        subtitle: !BluetoothStatus.available
                            ? Translation.tr("Unavailable")
                            : (BluetoothStatus.enabled
                                ? (BluetoothStatus.firstActiveDevice?.name ?? Translation.tr("On"))
                                : Translation.tr("Off"))
                        active: BluetoothStatus.enabled
                        available: BluetoothStatus.available
                        onToggled: {
                            if (Bluetooth.defaultAdapter)
                                Bluetooth.defaultAdapter.enabled = !Bluetooth.defaultAdapter.enabled;
                        }
                        onOpened: root.showBluetoothDialog = true
                    }
                }

                RowLayout {
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    anchors.right: parent.right
                    width: parent.sliderCellWidth
                    spacing: 8

                    CentreSlider {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        value: root.brightnessMonitor?.brightness ?? 0
                        icon: "brightness_6"
                        onMoved: value => {
                            root.brightnessMonitor?.setBrightness(value);
                            if (Hyprsunset.gamma !== 100)
                                Hyprsunset.setGamma(100);
                        }
                    }

                    CentreSlider {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        value: Audio.sink?.audio?.volume ?? 0
                        icon: "volume_up"
                        onMoved: value => {
                            if (Audio.sink?.audio)
                                Audio.sink.audio.volume = value;
                        }
                    }
                }
            }

            Rectangle { // Display arrangement
                Layout.fillWidth: true
                visible: Displays.canArrange
                implicitHeight: displayColumn.implicitHeight + 22
                radius: 16
                color: root.panelColor
                border.width: 1
                border.color: root.panelBorder

                ColumnLayout {
                    id: displayColumn
                    anchors {
                        fill: parent
                        margins: 12
                    }
                    spacing: 9

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        MaterialSymbol {
                            text: "devices"
                            iconSize: 17
                            color: Appearance.colors.colSubtext
                        }
                        StyledText {
                            text: Translation.tr("Displays")
                            font.pixelSize: Appearance.font.pixelSize.small
                            font.weight: Font.Medium
                            color: Appearance.colors.colOnLayer0
                        }
                        Item { Layout.fillWidth: true }
                        StyledText {
                            visible: Displays.busy
                            text: Translation.tr("Applying…")
                            font.pixelSize: Appearance.font.pixelSize.smallest
                            font.family: Appearance.font.family.monospace
                            color: Appearance.colors.colSubtext
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        Repeater {
                            model: [
                                { "id": "extend-right", "label": Translation.tr("Extend right") },
                                { "id": "extend-left", "label": Translation.tr("Extend left") },
                                { "id": "duplicate", "label": Translation.tr("Duplicate") }
                            ]

                            ChoicePill {
                                selected: Displays.arrangement === modelData.id
                                onActivated: Displays.apply(modelData.id)
                            }
                        }
                    }

                    StyledText {
                        Layout.fillWidth: true
                        visible: Displays.error !== ""
                        text: Displays.error
                        font.pixelSize: Appearance.font.pixelSize.smallest
                        color: Appearance.colors.colError
                        wrapMode: Text.WordWrap
                    }
                }
            }

            Rectangle { // Night light
                Layout.fillWidth: true
                implicitHeight: nightLightRow.implicitHeight + 22
                radius: 16
                color: root.panelColor
                border.width: 1
                border.color: root.panelBorder
                opacity: Hyprsunset.available ? 1 : 0.65

                RowLayout {
                    id: nightLightRow
                    anchors {
                        fill: parent
                        margins: 12
                    }
                    spacing: 10

                    MaterialSymbol {
                        text: Config.options.light.night.automatic ? "night_sight_auto" : "bedtime"
                        iconSize: 18
                        color: Hyprsunset.available && Hyprsunset.temperatureActive
                            ? Appearance.colors.colPrimary
                            : Appearance.colors.colSubtext
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1

                        StyledText {
                            Layout.fillWidth: true
                            text: Translation.tr("Night light")
                            font.pixelSize: Appearance.font.pixelSize.small
                            font.weight: Font.Medium
                            color: Appearance.colors.colOnLayer0
                        }
                        StyledText {
                            Layout.fillWidth: true
                            text: !Hyprsunset.available
                                ? Translation.tr("Unavailable: hyprsunset is not running in this session")
                                : (Hyprsunset.temperatureActive ? Translation.tr("On") : Translation.tr("Off"))
                            font.pixelSize: Appearance.font.pixelSize.smallest
                            color: Appearance.colors.colSubtext
                            elide: Text.ElideRight
                        }
                    }

                    CentreSwitch {
                        visible: Hyprsunset.available
                        checked: Hyprsunset.temperatureActive
                        onSwitched: Hyprsunset.toggleTemperature()
                    }
                }
            }

            Rectangle { // Keep awake
                Layout.fillWidth: true
                implicitHeight: keepAwakeColumn.implicitHeight + 22
                radius: 16
                color: root.panelColor
                border.width: 1
                border.color: root.panelBorder

                ColumnLayout {
                    id: keepAwakeColumn
                    anchors {
                        fill: parent
                        margins: 12
                    }
                    spacing: 9

                    RowLayout { // Header and state
                        Layout.fillWidth: true
                        spacing: 8

                        MaterialSymbol {
                            text: "timer"
                            iconSize: 17
                            color: KeepAwake.active ? Appearance.colors.colPrimary : Appearance.colors.colSubtext
                        }
                        StyledText {
                            text: Translation.tr("Keep awake")
                            font.pixelSize: Appearance.font.pixelSize.small
                            font.weight: Font.Medium
                            color: Appearance.colors.colOnLayer0
                        }
                        Item { Layout.fillWidth: true }
                        StyledText {
                            text: KeepAwake.label
                            font.pixelSize: Appearance.font.pixelSize.smallest
                            font.family: Appearance.font.family.monospace
                            color: KeepAwake.active ? Appearance.colors.colPrimary : Appearance.colors.colSubtext
                        }
                    }

                    RowLayout { // Four choices
                        Layout.fillWidth: true
                        spacing: 6

                        Repeater {
                            model: [
                                { "label": "15 min", "minutes": 15 },
                                { "label": "30 min", "minutes": 30 },
                                { "label": "1 hour", "minutes": 60 },
                                { "label": Translation.tr("Always"), "minutes": -1 }
                            ]

                            ChoicePill {
                                selected: KeepAwake.active && KeepAwake.minutes === modelData.minutes
                                onActivated: KeepAwake.setChoice(modelData.minutes)
                            }
                        }
                    }
                }
            }

            Rectangle { // Power profiles
                Layout.fillWidth: true
                visible: PowerProfiles.available
                implicitHeight: powerColumn.implicitHeight + 22
                radius: 16
                color: root.panelColor
                border.width: 1
                border.color: root.panelBorder

                ColumnLayout {
                    id: powerColumn
                    anchors {
                        fill: parent
                        margins: 12
                    }
                    spacing: 9

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        MaterialSymbol {
                            text: "bolt"
                            iconSize: 17
                            color: Appearance.colors.colSubtext
                        }
                        StyledText {
                            text: Translation.tr("Power profile")
                            font.pixelSize: Appearance.font.pixelSize.small
                            font.weight: Font.Medium
                            color: Appearance.colors.colOnLayer0
                        }
                        Item { Layout.fillWidth: true }
                        StyledText {
                            text: PowerProfiles.label(PowerProfiles.current)
                            font.pixelSize: Appearance.font.pixelSize.smallest
                            font.family: Appearance.font.family.monospace
                            color: Appearance.colors.colSubtext
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        Repeater {
                            model: PowerProfiles.profiles

                            ChoicePill {
                                selected: PowerProfiles.current === modelData.id
                                onActivated: PowerProfiles.setProfile(modelData.id)
                            }
                        }
                    }
                }
            }

            Rectangle { // Session control
                Layout.fillWidth: true
                visible: (Config.options.sidebar.sessionControls?.enable ?? true)
                implicitHeight: sessionColumn.implicitHeight + 22
                radius: 16
                color: root.panelColor
                border.width: 1
                border.color: root.panelBorder

                ColumnLayout {
                    id: sessionColumn
                    anchors {
                        fill: parent
                        margins: 12
                    }
                    spacing: 9

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        MaterialSymbol {
                            text: "power_settings_new"
                            iconSize: 17
                            color: Appearance.colors.colSubtext
                        }
                        StyledText {
                            text: Translation.tr("Session")
                            font.pixelSize: Appearance.font.pixelSize.small
                            font.weight: Font.Medium
                            color: Appearance.colors.colOnLayer0
                        }
                        Item { Layout.fillWidth: true }
                        StyledText {
                            visible: root.sessionStatus !== ""
                            text: root.sessionStatus
                            font.pixelSize: Appearance.font.pixelSize.smallest
                            color: Appearance.colors.colSubtext
                            elide: Text.ElideRight
                            Layout.maximumWidth: 160
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        Repeater {
                            model: [
                                { "id": "logout", "label": Translation.tr("Logout"), "icon": "logout" },
                                { "id": "reboot", "label": Translation.tr("Reboot"), "icon": "restart_alt" },
                                { "id": "poweroff", "label": Translation.tr("Power off"), "icon": "power_settings_new" }
                            ]

                            Rectangle {
                                required property var modelData
                                Layout.fillWidth: true
                                implicitHeight: 44
                                radius: 10
                                color: root.pendingSessionAction === modelData.id
                                    ? ColorUtils.applyAlpha(Appearance.colors.colPrimary, 0.22)
                                    : (sessionButtonHover.hovered
                                        ? ColorUtils.applyAlpha(Appearance.colors.colOnLayer0, 0.10)
                                        : root.panelColor)
                                border.width: 1
                                border.color: root.pendingSessionAction === modelData.id
                                    ? ColorUtils.applyAlpha(Appearance.colors.colPrimary, 0.45)
                                    : root.panelBorder

                                ColumnLayout {
                                    anchors.centerIn: parent
                                    spacing: 2

                                    MaterialSymbol {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: modelData.icon
                                        iconSize: 16
                                        color: root.pendingSessionAction === modelData.id
                                            ? Appearance.colors.colPrimary
                                            : Appearance.colors.colSubtext
                                    }
                                    StyledText {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: root.pendingSessionAction === modelData.id
                                            ? (Translation.tr("Confirm") + " " + root.sessionCountdown + "s")
                                            : modelData.label
                                        font.pixelSize: Appearance.font.pixelSize.smallest
                                        color: root.pendingSessionAction === modelData.id
                                            ? Appearance.colors.colPrimary
                                            : Appearance.colors.colOnLayer0
                                    }
                                }

                                HoverHandler {
                                    id: sessionButtonHover
                                    cursorShape: Qt.PointingHandCursor
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    onClicked: root.armSessionAction(modelData.id)
                                }
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        visible: root.pendingSessionAction !== ""
                        spacing: 8

                        StyledText {
                            Layout.fillWidth: true
                            text: Translation.tr("Click the button again or wait %1 s. Cancel to stop.").arg(root.sessionCountdown)
                            font.pixelSize: Appearance.font.pixelSize.smallest
                            color: Appearance.colors.colSubtext
                            wrapMode: Text.WordWrap
                        }
                        Rectangle {
                            implicitWidth: 74
                            implicitHeight: 26
                            radius: 8
                            color: cancelHover.hovered
                                ? ColorUtils.applyAlpha(Appearance.colors.colError, 0.16)
                                : ColorUtils.applyAlpha(Appearance.colors.colOnLayer0, 0.06)
                            border.width: 1
                            border.color: ColorUtils.applyAlpha(Appearance.colors.colError, 0.35)

                            StyledText {
                                anchors.centerIn: parent
                                text: Translation.tr("Cancel")
                                font.pixelSize: Appearance.font.pixelSize.smallest
                                color: Appearance.colors.colError
                            }
                            HoverHandler {
                                id: cancelHover
                                cursorShape: Qt.PointingHandCursor
                            }
                            MouseArea {
                                anchors.fill: parent
                                onClicked: root.cancelSessionAction()
                            }
                        }
                    }
                }
            }

            Rectangle { // Notifications
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumHeight: 120
                radius: 18
                color: root.panelColor
                border.width: 1
                border.color: root.panelBorder
                clip: true

                ColumnLayout {
                    anchors {
                        fill: parent
                        margins: 12
                    }
                    spacing: 8

                    RowLayout { // Header
                        Layout.fillWidth: true
                        spacing: 8

                        MaterialSymbol {
                            text: "notifications"
                            iconSize: 17
                            color: Appearance.colors.colSubtext
                        }
                        StyledText {
                            text: Translation.tr("Notifications")
                            font.pixelSize: Appearance.font.pixelSize.small
                            font.weight: Font.Medium
                            color: Appearance.colors.colOnLayer0
                        }
                        Rectangle {
                            visible: Notifications.list.length > 0
                            implicitWidth: Math.max(22, countLabel.implicitWidth + 12)
                            implicitHeight: 20
                            radius: 10
                            color: ColorUtils.applyAlpha(Appearance.colors.colPrimary, 0.22)

                            StyledText {
                                id: countLabel
                                anchors.centerIn: parent
                                text: Notifications.list.length
                                font.pixelSize: Appearance.font.pixelSize.smallest
                                font.family: Appearance.font.family.monospace
                                font.weight: Font.DemiBold
                                color: Appearance.colors.colPrimary
                            }
                        }
                        Item { Layout.fillWidth: true }
                        IconButton {
                            icon: "delete_sweep"
                            onActivated: Notifications.discardAllNotifications()
                        }
                        IconButton {
                            icon: root.notificationsCollapsed ? "expand_more" : "expand_less"
                            onActivated: root.notificationsCollapsed = !root.notificationsCollapsed
                        }
                    }

                    Flickable {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        visible: !root.notificationsCollapsed && Notifications.list.length > 0
                        contentHeight: notificationColumn.implicitHeight
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        flickableDirection: Flickable.VerticalFlick

                        ColumnLayout {
                            id: notificationColumn
                            width: parent.width
                            spacing: 6

                            Repeater {
                                model: Notifications.list

                                Rectangle {
                                    required property var modelData

                                    Layout.fillWidth: true
                                    implicitHeight: notificationLayout.implicitHeight + 18
                                    radius: 12
                                    color: ColorUtils.applyAlpha(Appearance.colors.colOnLayer0, Appearance.m3colors.darkmode ? 0.07 : 0.04)

                                    RowLayout {
                                        id: notificationLayout
                                        anchors {
                                            left: parent.left
                                            right: parent.right
                                            top: parent.top
                                            margins: 9
                                        }
                                        spacing: 9

                                        Rectangle { // App icon, letter when there is none
                                            Layout.alignment: Qt.AlignTop
                                            implicitWidth: 30
                                            implicitHeight: 30
                                            radius: 9
                                            color: ColorUtils.applyAlpha(Appearance.colors.colOnLayer0, 0.09)

                                            IconImage {
                                                anchors.centerIn: parent
                                                implicitSize: 18
                                                asynchronous: true
                                                visible: (modelData.appIcon ?? "") !== ""
                                                source: Quickshell.iconPath(modelData.appIcon ?? "", "image-missing")
                                            }
                                            StyledText {
                                                anchors.centerIn: parent
                                                visible: (modelData.appIcon ?? "") === ""
                                                text: (String(modelData.appName ?? "?").charAt(0) || "?").toUpperCase()
                                                font.pixelSize: Appearance.font.pixelSize.smallest
                                                font.weight: Font.DemiBold
                                                color: Appearance.colors.colOnLayer0
                                            }
                                        }

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            Layout.alignment: Qt.AlignTop
                                            spacing: 1

                                            RowLayout {
                                                Layout.fillWidth: true
                                                spacing: 6

                                                StyledText {
                                                    text: String(modelData.appName ?? "").toUpperCase()
                                                    font.pixelSize: Appearance.font.pixelSize.smallest
                                                    font.letterSpacing: 1
                                                    font.weight: Font.DemiBold
                                                    color: Appearance.colors.colSubtext
                                                    elide: Text.ElideRight
                                                    Layout.fillWidth: true
                                                }
                                                StyledText {
                                                    text: NotificationUtils.getFriendlyNotifTimeString(modelData.time)
                                                    font.pixelSize: Appearance.font.pixelSize.smallest
                                                    font.family: Appearance.font.family.monospace
                                                    color: Appearance.colors.colSubtext
                                                }
                                            }
                                            StyledText {
                                                Layout.fillWidth: true
                                                visible: (modelData.summary ?? "") !== ""
                                                text: modelData.summary
                                                font.pixelSize: Appearance.font.pixelSize.small
                                                font.weight: Font.Medium
                                                color: Appearance.colors.colOnLayer0
                                                elide: Text.ElideRight
                                                maximumLineCount: 1
                                            }
                                            StyledText {
                                                Layout.fillWidth: true
                                                visible: (modelData.body ?? "") !== ""
                                                text: modelData.body
                                                font.pixelSize: Appearance.font.pixelSize.smallest
                                                color: Appearance.colors.colSubtext
                                                wrapMode: Text.WordWrap
                                                maximumLineCount: 2
                                                elide: Text.ElideRight
                                            }
                                        }

                                        IconButton {
                                            Layout.alignment: Qt.AlignTop
                                            icon: "close"
                                            iconSize: 14
                                            onActivated: Notifications.discardNotification(modelData.notificationId)
                                        }
                                    }
                                }
                            }
                        }
                    }

                    StyledText {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        visible: root.notificationsCollapsed || Notifications.list.length === 0
                        text: root.notificationsCollapsed
                            ? Translation.tr("Collapsed")
                            : Translation.tr("No notifications")
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        font.pixelSize: Appearance.font.pixelSize.smaller
                        color: Appearance.colors.colSubtext
                    }
                }
            }

            CvMediaStrip {
                Layout.fillWidth: true
            }
        }
    }

    ToggleDialog {
        shownPropertyString: "showBluetoothDialog"
        dialog: BluetoothDialog {}
        onShownChanged: {
            if (!shown) {
                Bluetooth.defaultAdapter.discovering = false;
            } else if (Bluetooth.defaultAdapter) {
                Bluetooth.defaultAdapter.enabled = true;
                Bluetooth.defaultAdapter.discovering = true;
            }
        }
    }

    ToggleDialog {
        shownPropertyString: "showWifiDialog"
        dialog: WifiDialog {}
        onShownChanged: {
            if (!shown) return;
            Network.enableWifi();
            Network.rescanWifi();
        }
    }

    component ToggleDialog: Loader {
        id: toggleDialogLoader
        required property string shownPropertyString
        property alias dialog: toggleDialogLoader.sourceComponent
        readonly property bool shown: root[shownPropertyString]
        anchors.fill: parent

        onShownChanged: if (shown) toggleDialogLoader.active = true;
        active: shown
        onActiveChanged: {
            if (active) {
                item.show = true;
                item.forceActiveFocus();
            }
        }
        Connections {
            target: toggleDialogLoader.item
            function onDismiss() {
                toggleDialogLoader.item.show = false;
                root[toggleDialogLoader.shownPropertyString] = false;
            }
            function onVisibleChanged() {
                if (!toggleDialogLoader.item.visible && !root[toggleDialogLoader.shownPropertyString]) toggleDialogLoader.active = false;
            }
        }
    }

    component IconButton: Rectangle {
        id: iconButton
        property string icon: ""
        property int iconSize: 17
        signal activated

        implicitWidth: 28
        implicitHeight: 28
        radius: 8
        color: iconHover.hovered ? ColorUtils.applyAlpha(Appearance.colors.colOnLayer0, 0.08) : "transparent"

        MaterialSymbol {
            anchors.centerIn: parent
            text: iconButton.icon
            iconSize: iconButton.iconSize
            color: Appearance.colors.colSubtext
        }

        HoverHandler {
            id: iconHover
            cursorShape: Qt.PointingHandCursor
        }

        MouseArea {
            anchors.fill: parent
            onClicked: iconButton.activated()
        }
    }

    component CentreSwitch: Item {
        id: centreSwitch
        property bool checked: false
        signal switched

        implicitWidth: 40
        implicitHeight: 22
        Layout.alignment: Qt.AlignVCenter

        Rectangle {
            id: switchTrack
            anchors.fill: parent
            radius: 11
            color: centreSwitch.checked
                ? Appearance.colors.colPrimary
                : ColorUtils.applyAlpha(Appearance.colors.colOnLayer0, 0.16)

            Behavior on color {
                animation: Appearance.animation.elementMoveFast.colorAnimation.createObject(this)
            }
        }

        Rectangle {
            width: 16
            height: 16
            radius: 8
            y: 3
            x: centreSwitch.checked ? switchTrack.width - width - 3 : 3
            color: centreSwitch.checked ? Appearance.colors.colOnPrimary : Appearance.colors.colBackground

            Behavior on x {
                animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
            }
            Behavior on color {
                animation: Appearance.animation.elementMoveFast.colorAnimation.createObject(this)
            }
        }

        HoverHandler {
            cursorShape: Qt.PointingHandCursor
        }

        MouseArea {
            anchors.fill: parent
            onClicked: centreSwitch.switched()
        }
    }

    component ConnectivityCard: Rectangle {
        id: card
        property string icon: ""
        property string label: ""
        property string subtitle: ""
        property bool active: false
        property bool available: true
        signal toggled
        signal opened

        Layout.fillWidth: true
        Layout.fillHeight: true
        implicitHeight: 74
        radius: 16
        color: root.panelColor
        border.width: 1
        border.color: root.panelBorder
        opacity: card.available ? 1 : 0.55

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: card.opened()
        }

        RowLayout {
            anchors {
                fill: parent
                leftMargin: 14
                rightMargin: 14
            }
            spacing: 12

            MaterialSymbol {
                text: card.icon
                iconSize: 22
                color: card.active ? Appearance.colors.colPrimary : Appearance.colors.colSubtext
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1

                StyledText {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    text: card.label
                    font.pixelSize: Appearance.font.pixelSize.small
                    font.weight: Font.Medium
                    color: Appearance.colors.colOnLayer0
                    elide: Text.ElideRight
                }
                StyledText {
                    Layout.fillWidth: true
                    text: card.subtitle
                    font.pixelSize: Appearance.font.pixelSize.smallest
                    color: Appearance.colors.colSubtext
                    elide: Text.ElideRight
                }
            }

            CentreSwitch {
                checked: card.active
                onSwitched: card.toggled()
            }
        }
    }

    component ChoicePill: Rectangle {
        id: awakeChoice
        required property var modelData

        property bool selected: false
        signal activated

        Layout.fillWidth: true
        implicitHeight: 28
        radius: 9
        color: awakeChoice.selected
            ? ColorUtils.applyAlpha(Appearance.colors.colPrimary, 0.18)
            : ColorUtils.applyAlpha(Appearance.colors.colOnLayer0, 0.05)
        border.width: 1
        border.color: awakeChoice.selected
            ? ColorUtils.applyAlpha(Appearance.colors.colPrimary, 0.38)
            : root.panelBorder

        StyledText {
            anchors.centerIn: parent
            text: awakeChoice.modelData.label
            font.pixelSize: Appearance.font.pixelSize.smallest
            font.weight: awakeChoice.selected ? Font.Medium : Font.Normal
            color: awakeChoice.selected ? Appearance.colors.colPrimary : Appearance.colors.colOnLayer0
        }

        HoverHandler {
            cursorShape: Qt.PointingHandCursor
        }

        MouseArea {
            anchors.fill: parent
            onClicked: awakeChoice.activated()
        }
    }

    // One tile: icon, vertical slider and value on a single card of the panel colour.
    component CentreSlider: Rectangle {
        id: slider
        property real value: 0
        property string icon: ""
        signal moved(real value)

        readonly property real fraction: Math.max(0, Math.min(1, slider.value))
        readonly property bool dragging: sliderDrag.pressed

        radius: 16
        color: root.panelColor
        border.width: 1
        border.color: root.panelBorder
        clip: true

        readonly property real trackLength: Math.max(0, height - 74)

        // Slider track
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 37
            width: 4
            height: slider.trackLength
            radius: 2
            color: ColorUtils.applyAlpha(Appearance.colors.colOnLayer0, 0.10)
        }

        // Slider fill, from the bottom up
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 37
            width: 4
            height: slider.trackLength * slider.fraction
            radius: 2
            color: Appearance.colors.colPrimary

            Behavior on height {
                enabled: !slider.dragging
                animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
            }
        }

        // Handle
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            y: Math.max(0, slider.height - 39 - slider.trackLength * slider.fraction)
            width: 18
            height: 4
            radius: 2
            color: Appearance.colors.colPrimary

            Behavior on y {
                enabled: !slider.dragging
                animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
            }
        }

        StyledText {
            anchors {
                top: parent.top
                topMargin: 8
                horizontalCenter: parent.horizontalCenter
            }
            width: Math.max(0, parent.width - 12)
            horizontalAlignment: Text.AlignHCenter
            text: Math.round(slider.fraction * 100) + "%"
            font.pixelSize: Appearance.font.pixelSize.smallest
            font.family: Appearance.font.family.monospace
            font.weight: Font.Medium
            color: Appearance.colors.colOnLayer0
        }

        MaterialSymbol {
            anchors {
                bottom: parent.bottom
                bottomMargin: 10
                horizontalCenter: parent.horizontalCenter
            }
            text: slider.icon
            iconSize: 18
            color: Appearance.colors.colSubtext
        }

        MouseArea {
            id: sliderDrag
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton
            cursorShape: Qt.PointingHandCursor

            function emitAt(y) {
                const padding = 37;
                const usable = Math.max(1, slider.height - padding * 2);
                const next = 1 - Math.max(0, Math.min(1, (y - padding) / usable));
                slider.moved(next);
            }

            onPressed: mouse => emitAt(mouse.y)
            onPositionChanged: mouse => {
                if (pressed)
                    emitAt(mouse.y);
            }
        }
    }

    component QuickAction: Rectangle {
        id: quickAction
        property string icon: ""
        property string label: ""
        property bool active: false
        signal activated

        Layout.fillWidth: true
        implicitHeight: 34
        radius: 10
        color: quickAction.active
            ? ColorUtils.applyAlpha(Appearance.colors.colPrimary, 0.18)
            : root.panelColor
        border.width: 1
        border.color: quickAction.active
            ? ColorUtils.applyAlpha(Appearance.colors.colPrimary, 0.35)
            : root.panelBorder

        RowLayout {
            anchors.centerIn: parent
            spacing: 6

            MaterialSymbol {
                text: quickAction.icon
                iconSize: 16
                color: quickAction.active ? Appearance.colors.colPrimary : Appearance.colors.colSubtext
            }
            StyledText {
                text: quickAction.label
                font.pixelSize: Appearance.font.pixelSize.smallest
                color: quickAction.active ? Appearance.colors.colPrimary : Appearance.colors.colSubtext
                elide: Text.ElideRight
            }
        }

        HoverHandler {
            cursorShape: Qt.PointingHandCursor
        }

        MouseArea {
            anchors.fill: parent
            onClicked: quickAction.activated()
        }
    }
}
