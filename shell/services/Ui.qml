pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland

// Cross-surface UI coordination. One state machine owns every surface, so an
// IPC command and a UI interaction always produce the same result.
Scope {
    id: root

    // ── Surfaces (exactly one immersive surface can own the screen) ──────────
    property string surface: ""

    // Derived state so bindings stay one step away from the raw string.
    readonly property bool overlayOpen: surface !== ""
    readonly property bool controlCenterOpen: surface === "control"
    readonly property bool notificationCenterOpen: surface === "notifications"
    readonly property bool overviewOpen: surface === "overview"
    readonly property bool launcherOpen: surface === "launcher"
    readonly property bool clipboardOpen: surface === "clipboard"
    readonly property bool settingsOpen: surface === "settings"

    // The reserved top band.
    property bool barVisible: true

    // Notepad sidebar (SUPER + A). It is not an immersive surface: the bar
    // stays visible above it.
    property bool notepadOpen: false

    // Dynamic Island.
    property bool islandExpanded: false
    property bool islandPinned: false

    // Transient on-screen display driven by real value changes.
    property string osdKind: ""
    property real osdValue: 0
    property string osdLabel: ""
    property bool osdVisible: false
    property int osdToken: 0

    // ── Transitions ──────────────────────────────────────────────────────────
    function openSurface(name) {
        // Closing an immersive surface is a no-op; opening one overtakes.
        root.notepadOpen = false;
        root.islandExpanded = false;
        root.islandPinned = false;
        // Bar popovers keep the band visible; only the truly immersive
        // surfaces (launcher, overview, clipboard) take the whole screen.
        root.barVisible = name === "control" || name === "notifications" || name === "settings";
        root.surface = name;
    }

    function closeSurface() {
        // Clean state, not a window destroy. The PanelWindow is only
        // hidden, so layer-shell anchors, masks and focus bindings stay
        // intact and the next open restores them.
        root.surface = "";
        root.barVisible = true;
    }

    function toggleSurface(name) {
        if (root.surface === name) {
            root.closeSurface();
        } else {
            root.openSurface(name);
        }
        // An immersive surface clears the island so the expanded sheet can
        // never outlive the surface it belongs to.
        root.islandExpanded = false;
        root.islandPinned = false;
    }

    function toggleNotepad() {
        if (root.notepadOpen) {
            root.notepadOpen = false;
            return;
        }
        if (root.surface !== "")
            root.closeSurface();
        root.islandExpanded = false;
        root.islandPinned = false;
        root.notepadOpen = true;
    }

    function dismissAll() {
        if (root.notepadOpen) {
            root.notepadOpen = false;
            return true;
        }
        if (root.surface !== "") {
            root.closeSurface();
            return true;
        }
        if (root.islandExpanded) {
            root.islandExpanded = false;
            root.islandPinned = false;
            return true;
        }
        return false;
    }

    // ── Dynamic Island ──────────────────────────────────────────────────────
    function toggleIsland() {
        // The island is a surface of its own: opening it while another
        // surface is up closes that surface first, so the island always
        // gets the focused layer window.
        if (root.surface !== "")
            root.closeSurface();
        root.islandExpanded = !root.islandExpanded;
        root.islandPinned = root.islandExpanded;
    }

    function collapseIsland() {
        root.islandExpanded = false;
        root.islandPinned = false;
    }

    // ── Top bar ─────────────────────────────────────────────────────────────
    function toggleBar() {
        root.barVisible = !root.barVisible;
    }

    // ── OSD ─────────────────────────────────────────────────────────────────
    function osd(kind, value, label) {
        root.osdKind = kind;
        root.osdValue = value;
        root.osdLabel = label || "";
        root.osdToken = root.osdToken + 1;
        root.osdVisible = true;
    }

    // Focused Hyprland monitor name, used to place surfaces on the active output.
    readonly property string focusedScreen: Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : ""
}
