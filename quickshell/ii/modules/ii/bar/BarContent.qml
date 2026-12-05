import qs.modules.ii.bar.weather
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.UPower
import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions

Item { // Bar content region
    id: root

    property var screen: root.QsWindow.window?.screen
    property var brightnessMonitor: Brightness.getMonitorForScreen(screen)
    property real useShortenedForm: (Appearance.sizes.barHellaShortenScreenWidthThreshold >= screen?.width) ? 2 : (Appearance.sizes.barShortenScreenWidthThreshold >= screen?.width) ? 1 : 0

    // Exposed so the bar window can include the expanded island in its input region
    property alias islandMaskItem: mediaIsland.maskItem

    // User-defined module order. RowLayout follows child order, so re-parenting
    // in the requested sequence is enough to rearrange the bar.
    function applyBarLayout() {
        const order = Config.options.bar.rightOrder ?? [];
        const modules = {
            "clock": clockWidget,
            "battery": batteryIndicator,
            "status": statusButton,
            "tray": sysTray,
            "spacer": rightSpacer,
            "weather": weatherLoader
        };
        for (const id of order) {
            const item = modules[id];
            if (item)
                item.parent = null;
        }
        for (const id of order) {
            const item = modules[id];
            if (item)
                item.parent = rightSectionRowLayout;
        }
    }

    Component.onCompleted: applyBarLayout()

    function offsetX(key) { return Config.options.bar.offsets[key]?.x ?? 0; }
    function offsetY(key) { return Config.options.bar.offsets[key]?.y ?? 0; }
    function scaleX(key) {
        const value = Config.options.bar.offsets[key]?.scaleX;
        return (value === undefined || value === 0) ? 1 : value;
    }
    function scaleY(key) {
        const value = Config.options.bar.offsets[key]?.scaleY;
        return (value === undefined || value === 0) ? 1 : value;
    }

    Connections {
        target: Config
        function onReadyChanged() {
            root.applyBarLayout();
        }
    }

    Connections { // Reorder live when the settings app changes the list
        target: Config.options.bar
        function onRightOrderChanged() {
            Qt.callLater(root.applyBarLayout);
        }
    }
    property alias hudDetailMaskItem: hudStrip.detailMaskItem

    // Background shadow
    Loader {
        active: Config.options.bar.showBackground && Config.options.bar.cornerStyle === 1 && Config.options.bar.floatStyleShadow
        anchors.fill: barBackground
        sourceComponent: StyledRectangularShadow {
            anchors.fill: undefined // The loader's anchors act on this, and this should not have any anchor
            target: barBackground
        }
    }
    // Background
    Rectangle {
        id: barBackground
        anchors {
            fill: parent
            margins: Config.options.bar.cornerStyle === 1 ? (Appearance.sizes.hyprlandGapsOut) : 0 // idk why but +1 is needed
        }
        color: Config.options.bar.showBackground ? Appearance.colors.colLayer0 : "transparent"
        radius: Config.options.bar.cornerStyle === 1 ? Appearance.rounding.windowRounding : 0
        border.width: Config.options.bar.cornerStyle === 1 ? 1 : 0
        border.color: Appearance.colors.colLayer0Border
    }

    FocusedScrollMouseArea { // Left side | scroll to change brightness
        id: barLeftSideMouseArea

        anchors {
            top: parent.top
            bottom: parent.bottom
            left: parent.left
            right: middleSection.left
        }
        implicitWidth: leftSectionRowLayout.implicitWidth
        implicitHeight: Appearance.sizes.baseBarHeight

        onScrollDown: Brightness.decreaseBrightness()
        onScrollUp: Brightness.increaseBrightness()
        onMovedAway: GlobalStates.osdBrightnessOpen = false
        onPressed: event => {
            GlobalStates.mediaControlsOpen = false;
            if (event.button === Qt.LeftButton)
                GlobalStates.sidebarLeftOpen = !GlobalStates.sidebarLeftOpen;
        }

        // Visual content
        ScrollHint {
            reveal: barLeftSideMouseArea.hovered
            icon: Hyprsunset.gamma === 100 ? "light_mode" : "wb_twilight"
            tooltipText: Translation.tr("Scroll to change brightness")
            side: "left"
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
        }

        RowLayout {
            id: leftSectionRowLayout
            anchors.fill: parent
            spacing: 0

            LeftSidebarButton { // Left sidebar button
                id: leftSidebarButton
                transform: [
                Translate { x: root.offsetX("sidebar"); y: root.offsetY("sidebar") },
                Scale {
                    origin.x: leftSidebarButton.width / 2
                    origin.y: leftSidebarButton.height / 2
                    xScale: root.scaleX("sidebar")
                    yScale: root.scaleY("sidebar")
                }
            ]
                Layout.alignment: Qt.AlignVCenter
                Layout.leftMargin: Appearance.rounding.screenRounding
                colBackground: barLeftSideMouseArea.hovered ? Appearance.colors.colLayer1Hover : ColorUtils.transparentize(Appearance.colors.colLayer1Hover, 1)
            }

            Workspaces {
                id: workspacesWidget
                transform: [
                Translate { x: root.offsetX("workspaces"); y: root.offsetY("workspaces") },
                Scale {
                    origin.x: workspacesWidget.width / 2
                    origin.y: workspacesWidget.height / 2
                    xScale: root.scaleX("workspaces")
                    yScale: root.scaleY("workspaces")
                }
            ]
                Layout.fillHeight: true
                Layout.leftMargin: 6
                Layout.rightMargin: 4
                MouseArea {
                    // Right-click to toggle overview
                    anchors.fill: parent
                    acceptedButtons: Qt.RightButton

                    onPressed: event => {
                        if (event.button === Qt.RightButton) {
                            GlobalStates.overviewOpen = !GlobalStates.overviewOpen;
                        }
                    }
                }
            }

            Item { Layout.fillWidth: true }
        }
    }

    // Middle section: invisible placeholder, the island is drawn over the bar
    Item {
        id: middleSection
        anchors {
            top: parent.top
            bottom: parent.bottom
            horizontalCenter: parent.horizontalCenter
        }
        implicitWidth: mediaIsland.pillWidth
        width: implicitWidth
    }

    FocusedScrollMouseArea { // Right side | scroll to change volume
        id: barRightSideMouseArea

        anchors {
            top: parent.top
            bottom: parent.bottom
            left: middleSection.right
            right: parent.right
        }
        implicitWidth: rightSectionRowLayout.implicitWidth
        implicitHeight: Appearance.sizes.baseBarHeight

        onScrollDown: Audio.decrementVolume();
        onScrollUp: Audio.incrementVolume();
        onMovedAway: GlobalStates.osdVolumeOpen = false;
        onPressed: event => {
            GlobalStates.mediaControlsOpen = false;
            if (event.button === Qt.LeftButton) {
                GlobalStates.sidebarRightOpen = !GlobalStates.sidebarRightOpen;
            }
        }

        // Visual content
        ScrollHint {
            reveal: barRightSideMouseArea.hovered
            icon: "volume_up"
            tooltipText: Translation.tr("Scroll to change volume")
            side: "right"
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
        }

        RowLayout {
            id: rightSectionRowLayout
            anchors.fill: parent
            spacing: Config.options.bar.itemSpacing
            layoutDirection: Qt.RightToLeft

            ClockWidget { // Far right, like the macOS menu bar clock
                id: clockWidget
                transform: [
                Translate { x: root.offsetX("clock"); y: root.offsetY("clock") },
                Scale {
                    origin.x: clockWidget.width / 2
                    origin.y: clockWidget.height / 2
                    xScale: root.scaleX("clock")
                    yScale: root.scaleY("clock")
                }
            ]
                Layout.alignment: Qt.AlignVCenter
                Layout.rightMargin: Appearance.rounding.screenRounding
                showDate: root.useShortenedForm < 2
            }

            BatteryIndicator {
                id: batteryIndicator
                transform: [
                Translate { x: root.offsetX("battery"); y: root.offsetY("battery") },
                Scale {
                    origin.x: batteryIndicator.width / 2
                    origin.y: batteryIndicator.height / 2
                    xScale: root.scaleX("battery")
                    yScale: root.scaleY("battery")
                }
            ]
                visible: Battery.available && root.useShortenedForm < 2
                Layout.alignment: Qt.AlignVCenter
            }

            RippleButton { // Status icons
                id: statusButton
                transform: [
                Translate { x: root.offsetX("status"); y: root.offsetY("status") },
                Scale {
                    origin.x: statusButton.width / 2
                    origin.y: statusButton.height / 2
                    xScale: root.scaleX("status")
                    yScale: root.scaleY("status")
                }
            ]
                Layout.alignment: Qt.AlignVCenter
                Layout.fillWidth: false

                implicitWidth: statusRow.implicitWidth + 8 * 2
                implicitHeight: statusRow.implicitHeight + 4 * 2

                buttonRadius: Appearance.rounding.full
                colBackground: "transparent"
                colBackgroundHover: Appearance.colors.colLayer1Hover
                colRipple: Appearance.colors.colLayer1Active
                colBackgroundToggled: Appearance.colors.colSecondaryContainer
                colBackgroundToggledHover: Appearance.colors.colSecondaryContainerHover
                colRippleToggled: Appearance.colors.colSecondaryContainerActive
                toggled: GlobalStates.sidebarRightOpen
                property color colText: toggled ? Appearance.m3colors.m3onSecondaryContainer : Appearance.colors.colOnLayer0

                Behavior on colText {
                    animation: Appearance.animation.elementMoveFast.colorAnimation.createObject(this)
                }

                onPressed: {
                    GlobalStates.sidebarRightOpen = !GlobalStates.sidebarRightOpen;
                }

                RowLayout {
                    id: statusRow
                    anchors.centerIn: parent
                    property real realSpacing: 10
                    spacing: 0

                    Revealer {
                        reveal: Audio.sink?.audio?.muted ?? false
                        Layout.fillHeight: true
                        Layout.rightMargin: reveal ? statusRow.realSpacing : 0
                        Behavior on Layout.rightMargin {
                            animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
                        }
                        MaterialSymbol {
                            text: "volume_off"
                            iconSize: Appearance.font.pixelSize.larger
                            color: statusButton.colText
                        }
                    }
                    Revealer {
                        reveal: Audio.source?.audio?.muted ?? false
                        Layout.fillHeight: true
                        Layout.rightMargin: reveal ? statusRow.realSpacing : 0
                        Behavior on Layout.rightMargin {
                            animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
                        }
                        MaterialSymbol {
                            text: "mic_off"
                            iconSize: Appearance.font.pixelSize.larger
                            color: statusButton.colText
                        }
                    }
                    HyprlandXkbIndicator {
                        Layout.alignment: Qt.AlignVCenter
                        Layout.rightMargin: statusRow.realSpacing
                        color: statusButton.colText
                    }
                    Revealer {
                        reveal: Notifications.silent || Notifications.unread > 0
                        Layout.fillHeight: true
                        Layout.rightMargin: reveal ? statusRow.realSpacing : 0
                        implicitHeight: reveal ? notificationUnreadCount.implicitHeight : 0
                        implicitWidth: reveal ? notificationUnreadCount.implicitWidth : 0
                        Behavior on Layout.rightMargin {
                            animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
                        }
                        NotificationUnreadCount {
                            id: notificationUnreadCount
                            iconColor: statusButton.colText
                        }
                    }
                    MaterialSymbol {
                        id: networkIcon
                        transform: [
                            Translate { x: root.offsetX("network"); y: root.offsetY("network") },
                            Scale {
                                origin.x: networkIcon.width / 2
                                origin.y: networkIcon.height / 2
                                xScale: root.scaleX("network")
                                yScale: root.scaleY("network")
                            }
                        ]
                        text: Network.materialSymbol
                        iconSize: Appearance.font.pixelSize.larger
                        color: statusButton.colText
                    }
                    MaterialSymbol {
                        id: bluetoothIcon
                        transform: [
                            Translate { x: root.offsetX("bluetooth"); y: root.offsetY("bluetooth") },
                            Scale {
                                origin.x: bluetoothIcon.width / 2
                                origin.y: bluetoothIcon.height / 2
                                xScale: root.scaleX("bluetooth")
                                yScale: root.scaleY("bluetooth")
                            }
                        ]
                        Layout.leftMargin: statusRow.realSpacing
                        visible: BluetoothStatus.available
                        text: BluetoothStatus.connected ? "bluetooth_connected" : BluetoothStatus.enabled ? "bluetooth" : "bluetooth_disabled"
                        iconSize: Appearance.font.pixelSize.larger
                        color: statusButton.colText
                    }
                }
            }

            SysTray {
                id: sysTray
                transform: [
                Translate { x: root.offsetX("tray"); y: root.offsetY("tray") },
                Scale {
                    origin.x: sysTray.width / 2
                    origin.y: sysTray.height / 2
                    xScale: root.scaleX("tray")
                    yScale: root.scaleY("tray")
                }
            ]
                visible: root.useShortenedForm === 0
                Layout.fillWidth: false
                Layout.fillHeight: true
                invertSide: Config?.options.bar.bottom
            }

            Item { // Flexible gap, movable like any other module
                id: rightSpacer
                Layout.fillWidth: true
                Layout.fillHeight: true
            }

            // Weather
            Loader {
                id: weatherLoader
                transform: [
                Translate { x: root.offsetX("weather"); y: root.offsetY("weather") },
                Scale {
                    origin.x: weatherLoader.width / 2
                    origin.y: weatherLoader.height / 2
                    xScale: root.scaleX("weather")
                    yScale: root.scaleY("weather")
                }
            ]
                Layout.leftMargin: 4
                active: Config.options.bar.weather.enable && (Config.options.privacy.onlineWeather ?? false)
                visible: active

                sourceComponent: WeatherBar {}
            }
        }
    }

    HudStrip { // Live CPU / GPU / RAM / FPS readout, either side of the island
        id: hudStrip
        // A single x binding (rather than left/right anchors) so the side can be
        // switched back and forth at runtime.
        x: Config.options.bar.hudSide === "right"
            ? middleSection.x + middleSection.width + 16
            : middleSection.x - width - 16
        anchors.verticalCenter: parent.verticalCenter
        transform: [
                Translate { x: root.offsetX("hud"); y: root.offsetY("hud") },
                Scale {
                    origin.x: hudStrip.width / 2
                    origin.y: hudStrip.height / 2
                    xScale: root.scaleX("hud")
                    yScale: root.scaleY("hud")
                }
            ]
    }

    // Dynamic island (collapsed pill that grows into the player card)
    Media {
        id: mediaIsland
        anchors {
            top: parent.top
            horizontalCenter: parent.horizontalCenter
        }
        transform: [
                Translate { x: root.offsetX("island"); y: root.offsetY("island") },
                Scale {
                    origin.x: mediaIsland.width / 2
                    origin.y: mediaIsland.height / 2
                    xScale: root.scaleX("island")
                    yScale: root.scaleY("island")
                }
            ]
    }
}
