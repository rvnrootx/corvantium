import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland
import "Core"
import "services"
import "components"
import "island"
import "bar"
import "panels"
import "overlay"
import "osd"

// Corvantium shell root.
//
// Every surface is its own layer-shell window. This file only wires them
// together, exposes the IPC surface and keeps cross-surface services honest.
// State management lives in services/Ui.qml so IPC verbs, menu actions and
// keyboard shortcuts all mutate one machine.
ShellRoot {
    id: root

    // Compatibility palette for the existing clipboard surface, which expects a
    // shellState object with the original token names.
    readonly property var shellState: ({
        "ink": Theme.void0,
        "panel": Theme.sheet,
        "raised": Theme.sheetRaised,
        "edge": Theme.hairline,
        "text": Theme.ink,
        "muted": Theme.inkDim,
        "chartreuse": Theme.accent,
        "violet": Theme.accentAlt
    })

    property string focusAddress: ""

    // ── IPC ──────────────────────────────────────────────────────────────────
    // Every verb delegates to Ui. There is no per-surface copy of the
    // open/close logic here, so toggling through a keybinding, the launcher,
    // a notification action or the island all share the same code path.
    IpcHandler {
        target: "corvantium"

        // Surfaces
        function toggleControl(): void { Ui.toggleSurface("control"); }
        function toggleNotifications(): void { Ui.toggleSurface("notifications"); }
        function toggleOverview(): void { Ui.toggleSurface("overview"); }
        function toggleLauncher(): void { Ui.toggleSurface("launcher"); }
        function toggleClipboard(): void { Ui.toggleSurface("clipboard"); }
        function closeClipboard(): void { Ui.closeSurface(); }
        function toggleSettings(): void { Ui.toggleSurface("settings"); }
        function toggleNotepad(): void { Ui.toggleNotepad(); }
        function toggleAsk(): void { Ask.toggle(); }

        // Dynamic Island
        function toggleIsland(): void { Ui.toggleIsland(); }
        function collapseIsland(): void { Ui.collapseIsland(); }

        // Top bar
        function toggleBar(): void { Ui.toggleBar(); }

        // Global
        function closeAll(): void { Ui.dismissAll(); }

        // Legacy entry points kept so existing keybindings keep working.
        function toggleOverlay(): void { Ui.toggleSurface("overview"); }
        function closeOverlay(): void { Ui.closeSurface(); }
        function toggleMedia(): void { Ui.toggleIsland(); }

        function showPanel(panel: string): void {
            if (panel === "media")
                Ui.toggleIsland();
            else if (panel === "calendar" || panel === "notifications")
                Ui.toggleSurface("notifications");
            else
                Ui.toggleSurface("control");
        }
    }

    // ── Focused window address (used by clipboard paste) ─────────────────────
    Process {
        id: activeWindowProcess
        command: ["hyprctl", "activewindow", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const window = JSON.parse(text);
                    root.focusAddress = window.address || "";
                } catch (error) {
                    root.focusAddress = "";
                }
            }
        }
    }

    // ── Services lifecycle ───────────────────────────────────────────────────
    Connections {
        target: Media
        function onPlayingChanged() {
            Spectrum.setEnabled(Media.playing);
        }
    }

    Connections {
        target: Ui
        function onSurfaceChanged() {
            Windows.setActive(Ui.surface === "overview");
        }
    }

    Component.onCompleted: {
        // The shell can start while a player is already running; the playing
        // change signal never fires in that case.
        Spectrum.setEnabled(Media.playing);
        Wallpaper.refreshPalette();
    }

    // ── Desktop surfaces ─────────────────────────────────────────────────────
    Desktop {}
    TopBar {}
    Dock {}
    Toast {}
    Osd {}

    ControlCenter {}
    NotificationCenter {}
    Launcher {}
    SettingsApp {}
    Overview {}
    NotepadSidebar {}

    // ── Clipboard ────────────────────────────────────────────────────────────
    // Explicit state, wired through Ui.surface === "clipboard". The surface
    // is a PanelWindow; it is only hidden, never destroyed, so its
    // layer-shell anchors, mask and focus bindings are preserved across
    // open/close cycles.
    PanelWindow {
        id: clipboardWindow

        screen: Quickshell.screens.length > 0 ? Quickshell.screens[0] : null
        visible: Ui.clipboardOpen
        color: "transparent"
        exclusiveZone: 0

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "corvantium:clipboard"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        ClipboardPanel {
            id: clipboardPanel
            anchors.fill: parent
            shellState: root.shellState
            focusAddress: root.focusAddress
            onDismissed: Ui.closeSurface()
        }

        onVisibleChanged: {
            if (visible)
                clipboardPanel.activatePanel();
        }
    }
}
