import QtQuick
import Quickshell
import Quickshell.Wayland
import "../Core"
import "../services"
import "../components"

// Floating dock: pinned applications plus whatever is running.
Variants {
    model: Quickshell.screens

    PanelWindow {
        id: win

        required property var modelData

        readonly property bool activeScreen: Ui.focusedScreen === ""
            ? modelData === Quickshell.screens[0]
            : modelData.name === Ui.focusedScreen

        readonly property var defaults: ["kitty", "org.kde.dolphin", "firefox", "code"]
        readonly property var pins: Array.isArray(Theme.settings.dock_pins)
            ? Theme.settings.dock_pins : win.defaults

        // Pinned entries resolved against real desktop files.
        readonly property var pinnedEntries: {
            const list = [];
            for (let i = 0; i < win.pins.length; i++) {
                const entry = DesktopEntries.byId(win.pins[i]);
                if (entry)
                    list.push(entry);
            }
            return list;
        }

        // Applications that currently own a window.
        readonly property var runningApps: {
            const map = {};
            const list = [];
            const toplevels = ToplevelManager.toplevels.values;
            for (let i = 0; i < toplevels.length; i++) {
                const id = (toplevels[i].appId || "").toLowerCase();
                if (id === "" || map[id] !== undefined)
                    continue;
                map[id] = list.length;
                list.push({ "appId": id, "toplevel": toplevels[i] });
            }
            return list;
        }

        screen: modelData
        visible: Theme.dockEnabled && Ui.barVisible && win.activeScreen && !Ui.overviewOpen
        color: "transparent"
        exclusiveZone: 0
        implicitHeight: 92

        anchors {
            bottom: true
            left: true
            right: true
        }

        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "corvantium:dock"

        // Auto-hide. The surface keeps its height and the sheet slides out of
        // the screen instead of resizing the layer, so the reveal is a smooth
        // transform. A 4px strip at the very bottom edge is the only input
        // region while parked.
        readonly property bool autoHide: Theme.settings.dock_autohide !== false
        property bool hoverRevealed: false
        readonly property bool revealed: !autoHide || win.hoverRevealed
        readonly property bool pointerInside: stripHandler.hovered || bodyHandler.hovered

        onPointerInsideChanged: {
            if (pointerInside) {
                hideTimer.stop();
                win.hoverRevealed = true;
            } else if (win.hoverRevealed) {
                hideTimer.restart();
            }
        }

        Timer {
            id: hideTimer
            interval: 700
            onTriggered: if (!win.pointerInside) win.hoverRevealed = false
        }

        mask: Region {
            Region { item: dockBody }
            Region { item: revealStrip }
        }

        function isRunning(appId) {
            const id = (appId || "").toLowerCase();
            for (let i = 0; i < win.runningApps.length; i++) {
                if (win.runningApps[i].appId === id || win.runningApps[i].appId.indexOf(id) !== -1)
                    return true;
            }
            return false;
        }

        function toplevelFor(appId) {
            const id = (appId || "").toLowerCase();
            const matches = ToplevelManager.toplevels.values.filter(toplevel =>
                (toplevel.appId || "").toLowerCase().indexOf(id) !== -1);
            return matches.length > 0 ? matches[matches.length - 1] : null;
        }

        function activateEntry(entry) {
            if (!entry)
                return;
            const toplevel = win.toplevelFor(entry.id || entry.name);
            if (toplevel && typeof toplevel.activate === "function") {
                toplevel.activate();
                return;
            }
            Apps.launch(entry);
        }

        function runningEntry(appId) {
            const entry = DesktopEntries.byId(appId);
            if (entry)
                return entry;
            return null;
        }

        Surface {
            id: dockBody

            property real lift: win.revealed ? 1 : 0

            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 8 - (1 - lift) * 76
            width: dockRow.width + 22
            height: 60
            radius: Theme.r4
            topColor: Theme.glassFloatTop
            bottomColor: Theme.glassFloatBottom
            rimColor: Theme.alpha(Theme.ink, 0.12)
            shadowStrength: 0.45
            opacity: lift

            Behavior on lift {
                NumberAnimation { duration: Motion.base; easing.type: Motion.outQuint }
            }

            HoverHandler { id: bodyHandler }

            Row {
                id: dockRow
                anchors.centerIn: parent
                spacing: 6

                // Launcher
                DockButton {
                    glyph: "grid"
                    onClicked: Ui.openSurface("launcher")
                }

                Rectangle {
                    width: 1
                    height: 26
                    anchors.verticalCenter: parent.verticalCenter
                    color: Theme.alpha(Theme.ink, 0.08)
                }

                Repeater {
                    model: win.pinnedEntries

                    delegate: DockAppIcon {
                        id: pinnedIcon
                        required property var modelData
                        entry: pinnedIcon.modelData
                        running: win.isRunning(pinnedIcon.modelData.id)
                        onActivated: win.activateEntry(pinnedIcon.modelData)
                    }
                }

                // Running applications that are not pinned.
                Repeater {
                    model: win.runningApps

                    delegate: DockAppIcon {
                        id: runningIcon
                        required property var modelData
                        entry: win.runningEntry(runningIcon.modelData.appId)
                        appId: runningIcon.modelData.appId
                        running: true
                        visible: entry !== null || runningIcon.modelData.appId !== ""
                        onActivated: {
                            const toplevel = win.toplevelFor(runningIcon.modelData.appId);
                            if (toplevel && typeof toplevel.activate === "function")
                                toplevel.activate();
                        }
                        onClosed: {
                            const toplevel = win.toplevelFor(runningIcon.modelData.appId);
                            if (toplevel && typeof toplevel.close === "function")
                                toplevel.close();
                        }
                    }
                }

                Rectangle {
                    width: 1
                    height: 26
                    anchors.verticalCenter: parent.verticalCenter
                    color: Theme.alpha(Theme.ink, 0.08)
                }

                DockButton {
                    glyph: "settings"
                    onClicked: Ui.openSurface("settings")
                }
            }
        }

        // Screen-edge trigger while the dock is parked.
        Item {
            id: revealStrip

            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            height: 4

            HoverHandler {
                id: stripHandler
                cursorShape: Qt.PointingHandCursor
            }
        }

        // Local building blocks.
        component DockButton: Interactive {
            id: button
            property string glyph: "grid"
            width: 42
            height: 42
            implicitWidth: 42
            implicitHeight: 42

            Rectangle {
                anchors.fill: parent
                radius: Theme.r2
                color: button.active ? Theme.alpha(Theme.ink, 0.1) : "transparent"
            }
            Glyph {
                anchors.centerIn: parent
                name: button.glyph
                size: 16
                tint: Theme.inkDim
            }
        }

        component DockAppIcon: Interactive {
            id: appIcon
            property var entry: null
            property string appId: ""
            property bool running: false

            signal activated()
            signal closed()

            width: 46
            height: 46
            implicitWidth: 46
            implicitHeight: 46

            Rectangle {
                anchors.fill: parent
                radius: Theme.r2
                color: appIcon.active ? Theme.alpha(Theme.ink, 0.1) : "transparent"
            }

            Image {
                id: appImage
                anchors.centerIn: parent
                width: 32
                height: 32
                sourceSize.width: 64
                sourceSize.height: 64
                fillMode: Image.PreserveAspectFit
                smooth: true
                source: appIcon.entry
                    ? Apps.iconOf(appIcon.entry, "")
                    : Quickshell.iconPath(appIcon.appId, true)
                visible: source !== ""
                y: appIcon.active ? -3 : 0

                Behavior on y {
                    NumberAnimation { duration: Motion.quick; easing.type: Motion.outQuint }
                }
            }

            // Running windows without a desktop entry have no icon path.
            Glyph {
                anchors.centerIn: parent
                name: "grid"
                size: 16
                tint: Theme.inkDim
                visible: appImage.source === ""
            }

            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 1
                width: 4
                height: 4
                radius: 2
                color: Theme.accent
                visible: appIcon.running
            }

            onRightClicked: appIcon.closed()
            onClicked: appIcon.activated()
        }
    }
}
