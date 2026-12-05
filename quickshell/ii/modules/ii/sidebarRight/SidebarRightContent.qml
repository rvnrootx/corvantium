import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions
import QtQuick
import QtQuick.Layouts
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

    readonly property var brightnessMonitor: Brightness.getMonitorForScreen(root.QsWindow.window?.screen)
    readonly property color panelColor: ColorUtils.applyAlpha(Appearance.colors.colOnLayer0, Appearance.m3colors.darkmode ? 0.055 : 0.04)
    readonly property color panelBorder: ColorUtils.applyAlpha(Appearance.colors.colOnLayer0, 0.08)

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

            RowLayout { // Connectivity cards beside the two sliders
                Layout.fillWidth: true
                Layout.preferredHeight: 158
                spacing: 10

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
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
                    Layout.preferredWidth: 150
                    Layout.fillHeight: true
                    spacing: 8

                    CentreSlider {
                        value: root.brightnessMonitor?.brightness ?? 0
                        icon: "brightness_6"
                        onMoved: value => {
                            root.brightnessMonitor?.setBrightness(value);
                            if (Hyprsunset.gamma !== 100)
                                Hyprsunset.setGamma(100);
                        }
                    }

                    CentreSlider {
                        value: Audio.sink?.audio?.volume ?? 0
                        icon: "volume_up"
                        onMoved: value => {
                            if (Audio.sink?.audio)
                                Audio.sink.audio.volume = value;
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

    component CentreSlider: Item {
        id: slider
        property real value: 0
        property string icon: ""
        signal moved(real value)

        Layout.fillWidth: true
        Layout.fillHeight: true
        implicitWidth: 62

        readonly property real fraction: Math.max(0, Math.min(1, slider.value))

        Rectangle {
            id: sliderTrack
            anchors.fill: parent
            radius: 18
            color: root.panelColor
            border.width: 1
            border.color: root.panelBorder
            clip: true

            Rectangle {
                anchors {
                    left: parent.left
                    right: parent.right
                    bottom: parent.bottom
                }
                height: parent.height * slider.fraction
                color: ColorUtils.applyAlpha(Appearance.colors.colOnLayer0, 0.92)

                Behavior on height {
                    enabled: !sliderDrag.pressed
                    animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
                }
            }
        }

        StyledText {
            anchors {
                top: parent.top
                topMargin: 10
                horizontalCenter: parent.horizontalCenter
            }
            z: 2
            text: Math.round(slider.fraction * 100) + "%"
            font.pixelSize: Appearance.font.pixelSize.smallest
            font.family: Appearance.font.family.monospace
            font.weight: Font.Medium
            color: slider.fraction > 0.82 ? Appearance.m3colors.m3background : Appearance.colors.colSubtext
        }

        MaterialSymbol {
            anchors {
                bottom: parent.bottom
                bottomMargin: 12
                horizontalCenter: parent.horizontalCenter
            }
            z: 2
            text: slider.icon
            iconSize: 18
            color: slider.fraction > 0.28 ? Appearance.m3colors.m3background : Appearance.colors.colSubtext
        }

        MouseArea {
            id: sliderDrag
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton
            cursorShape: Qt.PointingHandCursor

            function emitAt(y) {
                const next = 1 - Math.max(0, Math.min(1, y / Math.max(1, slider.height)));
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
