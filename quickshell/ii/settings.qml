//@ pragma UseQApplication
//@ pragma Env QS_NO_RELOAD_POPUP=1
//@ pragma Env QT_QUICK_CONTROLS_STYLE=Basic
//@ pragma Env QT_QUICK_FLICKABLE_WHEEL_DECELERATION=10000

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Window
import Quickshell
import Quickshell.Io
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions
import qs.modules.common.widgets

ApplicationWindow {
    id: root
    visible: true
    title: "Corvantium Settings"
    width: 1180 // Only a hint: the window is tiled by the compositor
    height: 790
    minimumWidth: 900
    minimumHeight: 560
    color: Appearance.m3colors.m3background

    property int currentPage: 0
    readonly property var pages: [
        { name: "Appearance", icon: "palette", component: "modules/settings2/PageAppearance.qml" },
        { name: "Bar", icon: "toast", component: "modules/settings2/PageBar.qml" },
        { name: "Island", icon: "graphic_eq", component: "modules/settings2/PageIsland.qml" },
        { name: "Wallpaper", icon: "wallpaper", component: "modules/settings2/PageWallpaper.qml" },
        { name: "Clock", icon: "schedule", component: "modules/settings2/PageClock.qml" },
        { name: "Placement", icon: "open_with", component: "modules/settings2/PageLayout.qml" },
        { name: "Keybinds", icon: "keyboard", component: "modules/settings2/PageKeybinds.qml" },
        { name: "Privacy", icon: "shield", component: "modules/settings2/PagePrivacy.qml" },
        { name: "Hyprland", icon: "grid_view", component: "modules/settings2/PageHyprland.qml" },
        { name: "About", icon: "info", component: "modules/settings2/PageAbout.qml" }
    ]

    onClosing: Qt.quit()

    background: Rectangle { // Qt's default window background is white; keep the palette
        color: Appearance.m3colors.m3background
    }

    Component.onCompleted: {
        MaterialThemeLoader.reapplyTheme();
        Config.readWriteDelay = 0; // Settings write one value at a time
    }

    Shortcut {
        sequences: ["Ctrl+Tab", "Ctrl+PgDown"]
        onActivated: root.currentPage = (root.currentPage + 1) % root.pages.length
    }

    Shortcut {
        sequences: ["Ctrl+Shift+Tab", "Ctrl+PgUp"]
        onActivated: root.currentPage = (root.currentPage - 1 + root.pages.length) % root.pages.length
    }

    Shortcut {
        sequence: "Ctrl+W"
        onActivated: root.close()
    }

    RowLayout {
        anchors.fill: parent
        spacing: 0

        Rectangle { // Rail
            Layout.fillHeight: true
            Layout.preferredWidth: 232
            color: ColorUtils.mix(Appearance.m3colors.m3background, "#000000", Appearance.m3colors.darkmode ? 0.28 : 0.03)

            Rectangle { // Hairline divider
                anchors {
                    right: parent.right
                    top: parent.top
                    bottom: parent.bottom
                }
                width: 1
                color: ColorUtils.applyAlpha(Appearance.colors.colOnLayer0, 0.07)
            }

            ColumnLayout {
                anchors {
                    fill: parent
                    margins: 14
                }
                spacing: 4

                RowLayout { // Brand
                    Layout.fillWidth: true
                    Layout.bottomMargin: 20
                    spacing: 10

                    Rectangle { // Mark: two stacked bars, no letterform
                        implicitWidth: 30
                        implicitHeight: 30
                        radius: 6
                        color: ColorUtils.applyAlpha(Appearance.colors.colPrimary, 0.16)
                        border.width: 1
                        border.color: ColorUtils.applyAlpha(Appearance.colors.colPrimary, 0.5)

                        Column {
                            anchors.centerIn: parent
                            spacing: 3
                            Rectangle { implicitWidth: 14; implicitHeight: 3; radius: 1; color: Appearance.colors.colPrimary }
                            Rectangle { implicitWidth: 9; implicitHeight: 3; radius: 1; color: Appearance.colors.colPrimary }
                            Rectangle { implicitWidth: 5; implicitHeight: 3; radius: 1; color: Appearance.colors.colPrimary }
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0

                        StyledText {
                            text: "CORVANTIUM"
                            font.pixelSize: Appearance.font.pixelSize.small
                            font.weight: Font.Bold
                            font.letterSpacing: 2.0
                            color: Appearance.colors.colOnLayer0
                        }
                        StyledText {
                            text: "shell configuration"
                            font.pixelSize: Appearance.font.pixelSize.smallest
                            font.family: Appearance.font.family.monospace
                            color: Appearance.colors.colSubtext
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.leftMargin: 2
                    Layout.bottomMargin: 6
                    spacing: 6

                    StyledText {
                        text: "SECTIONS"
                        font.pixelSize: Appearance.font.pixelSize.smallest
                        font.family: Appearance.font.family.monospace
                        font.letterSpacing: 1.6
                        color: Appearance.colors.colSubtext
                    }
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 1
                        color: ColorUtils.applyAlpha(Appearance.colors.colOnLayer0, 0.08)
                    }
                }

                Repeater {
                    model: root.pages

                    delegate: Rectangle {
                        id: navItem
                        required property var modelData
                        required property int index
                        readonly property bool active: root.currentPage === navItem.index

                        Layout.fillWidth: true
                        implicitHeight: 36
                        radius: 4
                        color: navHover.hovered
                            ? ColorUtils.applyAlpha(Appearance.colors.colOnLayer0, navItem.active ? 0.07 : 0.04)
                            : (navItem.active ? ColorUtils.applyAlpha(Appearance.colors.colOnLayer0, 0.05) : "transparent")

                        Behavior on color {
                            animation: Appearance.animation.elementMoveFast.colorAnimation.createObject(this)
                        }

                        Rectangle { // Active marker: full-height accent line
                            anchors {
                                left: parent.left
                                top: parent.top
                                bottom: parent.bottom
                            }
                            width: 2
                            color: Appearance.colors.colPrimary
                            opacity: navItem.active ? 1 : 0

                            Behavior on opacity {
                                animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
                            }
                        }

                        RowLayout {
                            anchors {
                                fill: parent
                                leftMargin: 14
                                rightMargin: 10
                            }
                            spacing: 11

                            MaterialSymbol {
                                text: navItem.modelData.icon
                                iconSize: 17
                                fill: navItem.active ? 1 : 0
                                color: navItem.active ? Appearance.colors.colPrimary : Appearance.colors.colSubtext
                            }
                            StyledText {
                                Layout.fillWidth: true
                                text: navItem.modelData.name.toUpperCase()
                                font.pixelSize: Appearance.font.pixelSize.smaller
                                font.letterSpacing: navItem.active ? 1.2 : 0.6
                                font.weight: navItem.active ? Font.DemiBold : Font.Normal
                                color: navItem.active ? Appearance.colors.colOnLayer0 : Appearance.colors.colSubtext
                            }
                        }

                        HoverHandler {
                            id: navHover
                            cursorShape: Qt.PointingHandCursor
                        }

                        MouseArea {
                            anchors.fill: parent
                            onClicked: root.currentPage = navItem.index
                        }
                    }
                }

                Item {
                    Layout.fillHeight: true
                }

                SgButton {
                    Layout.fillWidth: true
                    icon: "description"
                    label: "Open config file"
                    onActivated: Qt.openUrlExternally(`file://${Directories.shellConfigPath}`)
                }

                StyledText {
                    Layout.fillWidth: true
                    Layout.topMargin: 6
                    text: "Win + I reopens this window"
                    wrapMode: Text.WordWrap
                    font.pixelSize: Appearance.font.pixelSize.smallest
                    color: Appearance.colors.colSubtext
                }
            }
        }

        ColumnLayout { // Main area
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 0

            Item { // Top bar
                Layout.fillWidth: true
                implicitHeight: 54

                RowLayout {
                    anchors {
                        fill: parent
                        leftMargin: 28
                        rightMargin: 16
                    }
                    spacing: 8

                    Item { Layout.fillWidth: true }

                    SgButton {
                        icon: Appearance.m3colors.darkmode ? "light_mode" : "dark_mode"
                        label: Appearance.m3colors.darkmode ? "Light mode" : "Dark mode"
                        onActivated: MaterialThemeLoader.toggleLightDark()
                    }

                    SgButton {
                        icon: "close"
                        onActivated: root.close()
                    }
                }
            }

            Loader {
                id: pageLoader
                Layout.fillWidth: true
                Layout.fillHeight: true
                active: Config.ready
                source: root.pages[root.currentPage].component
            }
        }
    }

    Connections {
        target: root
        function onCurrentPageChanged() {
            pageFade.restart();
        }
    }

    SequentialAnimation {
        id: pageFade

        ParallelAnimation {
            NumberAnimation {
                target: pageLoader
                property: "opacity"
                from: 1
                to: 0
                duration: 80
                easing.type: Easing.OutQuad
            }
            NumberAnimation {
                target: pageLoader
                property: "y"
                from: 0
                to: 8
                duration: 80
                easing.type: Easing.OutQuad
            }
        }
        ParallelAnimation {
            NumberAnimation {
                target: pageLoader
                property: "opacity"
                from: 0
                to: 1
                duration: 170
                easing.type: Easing.OutCubic
            }
            NumberAnimation {
                target: pageLoader
                property: "y"
                from: -8
                to: 0
                duration: 170
                easing.type: Easing.OutCubic
            }
        }
    }
}
