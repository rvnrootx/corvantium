import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions
import QtQuick
import Quickshell.Io
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland

Scope { // Scope
    id: root
    property bool detach: false
    property bool pin: false
    property Component contentComponent: SidebarLeftContent {}
    property Item sidebarContent

    function toggleDetach() {
        root.detach = !root.detach;
    }

    Process { // Dodge cursor away, pin, move cursor back
        id: pinWithFunnyHyprlandWorkaroundProc
        property var hook: null
        property int cursorX;
        property int cursorY;
        function doIt() {
            command = ["hyprctl", "cursorpos"]
            hook = (output) => {
                cursorX = parseInt(output.split(",")[0]);
                cursorY = parseInt(output.split(",")[1]);
                doIt2();
            }
            running = true;
        }
        function doIt2(output) {
            command = ["bash", "-c", "hyprctl dispatch 'hl.dsp.cursor.move({x=9999,y=9999})'"];
            hook = () => {
                doIt3();
            }
            running = true;
        }
        function doIt3(output) {
            root.pin = !root.pin;
            command = ["bash", "-c", `sleep 0.01; hyprctl dispatch 'hl.dsp.cursor.move({x=${cursorX},y=${cursorY}})'`];
            hook = null
            running = true;
        }
        stdout: StdioCollector {
            onStreamFinished: {
                pinWithFunnyHyprlandWorkaroundProc.hook(text);
            }
        }
    }

    function togglePin() {
        if (!root.pin) pinWithFunnyHyprlandWorkaroundProc.doIt()
        else root.pin = !root.pin;
    }

    Component.onCompleted: {
        root.sidebarContent = contentComponent.createObject(null, {
            "scopeRoot": root,
        });
        sidebarLoader.item.contentParent.children = [root.sidebarContent];
    }

    onDetachChanged: {
        if (root.detach) {
            GlobalFocusGrab.removeDismissable(sidebarLoader.item) // Remove sidebar from the focus grab system
            sidebarContent.parent = null; // Detach content from sidebar
            sidebarLoader.active = false; // Unload sidebar
            detachedSidebarLoader.active = true; // Load detached window
            detachedSidebarLoader.item.contentParent.children = [sidebarContent];
        } else {
            sidebarContent.parent = null; // Detach content from window
            detachedSidebarLoader.active = false; // Unload detached window
            sidebarLoader.active = true; // Load sidebar
            sidebarLoader.item.contentParent.children = [sidebarContent];
        }
    }

    Loader {
        id: sidebarLoader
        active: true

        sourceComponent: PanelWindow { // Window
            id: panelWindow

            property bool extend: false
            property real sidebarWidth: Appearance.sizes.sidebarWidth
            property var contentParent: sidebarLeftBackground

            function hide() {
                LeftPanel.close()
            }

            // The surface stays mapped; the card inside slides. That way the
            // open and the close are one short animation, and a hidden panel
            // covers nothing and takes no clicks.
            exclusionMode: ExclusionMode.Normal
            exclusiveZone: root.pin ? sidebarWidth : 0
            visible: LeftPanel.notepadOpen
            implicitWidth: Appearance.sizes.sidebarWidth + Appearance.sizes.elevationMargin
            WlrLayershell.namespace: "quickshell:sidebarLeft"
            WlrLayershell.keyboardFocus: LeftPanel.notepadOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            color: "transparent"

            anchors {
                top: true
                left: true
                bottom: true
            }

            // The window is unmapped when closed (visible binding below), so a
            // closed panel takes no input at all. When open, the mask tracks the
            // card so only the card takes clicks.
            mask: Region {
                item: sidebarLeftBackground
            }

            Connections {
                target: LeftPanel
                function onModeChanged() {
                    // The grab needs a focused surface. Give the compositor a
                    // moment to hand the keyboard to this window first, or the
                    // grab clears at once and closes the panel again.
                    if (LeftPanel.notepadOpen)
                        grabTimer.restart();
                    else
                        GlobalFocusGrab.removeDismissable(panelWindow);
                }
            }
            Timer {
                id: grabTimer
                interval: 200
                onTriggered: {
                    if (LeftPanel.notepadOpen)
                        GlobalFocusGrab.addDismissable(panelWindow);
                }
            }
            Connections {
                target: GlobalFocusGrab
                function onDismissed() {
                    panelWindow.hide();
                }
            }

            // Content
            StyledRectangularShadow {
                target: sidebarLeftBackground
                radius: sidebarLeftBackground.radius
            }
            Rectangle {
                id: sidebarLeftBackground

                // Hidden position: fully left of the screen, plus the gap.
                readonly property real hiddenX: -(width + Appearance.sizes.hyprlandGapsOut * 2)

                x: LeftPanel.notepadOpen ? LeftPanel.panelX : hiddenX
                y: Appearance.sizes.hyprlandGapsOut
                width: panelWindow.sidebarWidth - Appearance.sizes.hyprlandGapsOut - Appearance.sizes.elevationMargin
                height: panelWindow.height - Appearance.sizes.hyprlandGapsOut * 2
                color: ColorUtils.mix(Appearance.colors.colLayer0, "#000000", Appearance.m3colors.darkmode ? 0.25 : 0.02)
                border.width: 1
                border.color: ColorUtils.applyAlpha(Appearance.colors.colOnLayer0, 0.10)
                radius: 10

                Behavior on x {
                    enabled: LeftPanel.slide
                    animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
                }

                Keys.onPressed: (event) => {
                    if (event.key === Qt.Key_Escape) {
                        panelWindow.hide();
                        event.accepted = true;
                    }
                    if (event.modifiers === Qt.ControlModifier) {
                        if (event.key === Qt.Key_D) {
                            root.toggleDetach();
                        } else if (event.key === Qt.Key_P) {
                            root.togglePin();
                        }
                        event.accepted = true;
                    }
                }
            }
        }
    }

    Loader {
        id: detachedSidebarLoader
        active: false

        sourceComponent: FloatingWindow {
            id: detachedSidebarRoot
            property var contentParent: detachedSidebarBackground
            color: "transparent"

            visible: LeftPanel.notepadOpen
            Rectangle {
                id: detachedSidebarBackground
                anchors.fill: parent
                color: Appearance.colors.colLayer0

                Keys.onPressed: (event) => {
                    if (event.modifiers === Qt.ControlModifier) {
                        if (event.key === Qt.Key_D) {
                            root.toggleDetach();
                        }
                        event.accepted = true;
                    }
                }
            }
        }
    }

    Connections {
        target: GlobalStates
        // Other parts of the shell (the bar button, the corner hotspots) still
        // flip this flag. Keep the panel in step with it.
        function onSidebarLeftOpenChanged() {
            if (GlobalStates.sidebarLeftOpen) {
                if (!LeftPanel.open || LeftPanel.mode === "ask" && !LeftPanel.askRunning)
                    LeftPanel.openNotepad();
            } else if (LeftPanel.open) {
                LeftPanel.close();
            }
        }
    }

    IpcHandler {
        target: "sidebarLeft"

        function toggle(): void {
            LeftPanel.toggle("notepad");
        }

        function close(): void {
            LeftPanel.close();
        }

        function open(): void {
            LeftPanel.openNotepad();
        }
    }

    GlobalShortcut {
        name: "sidebarLeftToggle"
        description: "Toggles the Notepad panel on press"

        onPressed: LeftPanel.toggle("notepad")
    }

    GlobalShortcut {
        name: "sidebarLeftOpen"
        description: "Opens the Notepad panel on press"

        onPressed: LeftPanel.openNotepad()
    }

    GlobalShortcut {
        name: "sidebarLeftClose"
        description: "Closes the left panel on press"

        onPressed: LeftPanel.close()
    }

    GlobalShortcut {
        name: "sidebarLeftToggleDetach"
        description: "Detach left sidebar into a window/Attach it back"

        onPressed: {
            root.detach = !root.detach;
        }
    }

}
