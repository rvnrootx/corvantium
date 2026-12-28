pragma Singleton
import qs
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick
import qs.modules.common

/**
 * The left panel. One panel at a time, in one place:
 *   ""        closed
 *   "notepad" the notepad card (the default)
 *   "ask"     the Brave Ask page
 *
 * The notepad is a layer surface that slides in from the left edge. The Ask
 * page needs a web view, and this Quickshell build has none (the WebEngine QML
 * module crashes it), so Ask lives in its own frameless window (scripts/
 * ask-panel.py) that covers the same rectangle and slides its sheet in the same
 * way. Only one of the two is ever visible.
 *
 * Both keys toggle their own panel. When the other panel is open, the second
 * one takes its place: the first slides out, the second slides in.
 */
Singleton {
    id: root

    readonly property string scriptPath: Quickshell.shellDir + "/scripts/ask-panel.py"
    readonly property string url: "https://search.brave.com/ask"

    readonly property bool askEnabled: Config.options?.askPanel?.enable ?? true
    readonly property bool slide: Config.options?.askPanel?.animateSlide ?? true

    readonly property var screen: Quickshell.screens.length > 0 ? Quickshell.screens[0] : null
    readonly property int screenHeight: root.screen?.height ?? 1080

    // The rectangle of the panel. SidebarLeft.qml draws the notepad card here,
    // and the Hyprland window rule places the Ask window here.
    readonly property int panelX: Appearance.sizes.hyprlandGapsOut
    readonly property int panelY: Appearance.sizes.hyprlandGapsOut
    readonly property int panelWidth: Appearance.sizes.sidebarWidth
        - Appearance.sizes.hyprlandGapsOut - Appearance.sizes.elevationMargin
    readonly property int panelHeight: root.screenHeight - Appearance.sizes.hyprlandGapsOut * 2

    property string mode: ""      // "" | "notepad" | "ask"
    property bool askRunning: false   // the panel process is alive
    property bool askShown: false     // the panel window is on screen
    property bool askClosing: false   // close was asked, process is leaving
    property bool reopenAsk: false    // open again once the leaving process is gone

    readonly property bool open: root.mode !== ""
    readonly property bool notepadOpen: root.mode === "notepad"

    signal notepadShown()

    function setMode(next) {
        if (root.mode === next)
            return;
        root.mode = next;
        if (GlobalStates.sidebarLeftOpen !== (next !== ""))
            GlobalStates.sidebarLeftOpen = next !== "";
        if (next === "notepad")
            root.notepadShown();
    }

    function toggle(which) {
        if (which === "ask") {
            // The panel counts as open from the moment its process starts, so
            // the same key always toggles it, also before the window maps.
            if (root.askRunning && !root.askClosing)
                root.close();
            else
                root.openAsk();
            return;
        }
        if (root.mode === which) {
            root.close();
            return;
        }
        root.openNotepad();
    }

    function openNotepad() {
        root.reopenAsk = false;
        if (root.askRunning)
            root.stopAsk();
        root.setMode("notepad");
    }

    function openAsk() {
        if (!root.askEnabled) {
            Quickshell.execDetached([
                "notify-send", "--app-name", "Corvantium",
                Translation.tr("Brave Ask is off"),
                Translation.tr("Turn the Brave Ask panel on in Settings → Placement."),
            ]);
            return;
        }
        if (root.askRunning) {
            // The previous panel is still leaving. Open again when it is gone.
            root.reopenAsk = true;
            return;
        }
        root.startAsk();
    }

    function close() {
        root.reopenAsk = false;
        if (root.askRunning)
            root.stopAsk();
        root.setMode("");
    }

    // The Ask window is under the notepad card, so the notepad stays up until
    // the window is on screen. Then the two swap with no gap.
    function startAsk() {
        root.askRunning = true;
        root.askShown = false;
        root.askClosing = false;
        launcher.exec([
            "python3", root.scriptPath, root.url,
            String(root.panelWidth),
            root.slide ? "1" : "0",
            String(Appearance.sizes.hyprlandGapsOut),
        ]);
    }

    function stopAsk() {
        if (!root.askRunning)
            return;
        root.askClosing = true;
        stopper.exec(["pkill", "-USR1", "-f", root.scriptPath]);
        quitTimer.restart(); // If it does not leave by itself, end it.
    }

    function onAskShown() {
        if (!root.askRunning || root.askShown || root.askClosing)
            return;
        root.askShown = true;
        root.setMode("ask");
    }

    function onAskClosed() {
        // The panel window went away. Process exit clears askRunning below.
        root.askShown = false;
        if (root.mode === "ask")
            root.setMode("");
    }

    Process {
        id: launcher

        onExited: (code, status) => {
            root.askRunning = false;
            root.askShown = false;
            root.askClosing = false;
            if (root.mode === "ask")
                root.setMode("");
            if (root.reopenAsk) {
                root.reopenAsk = false;
                if (root.askEnabled)
                    root.startAsk();
            }
        }
    }

    Process {
        id: stopper
    }

    Process {
        id: killer
    }

    Timer {
        id: quitTimer
        interval: 900
        onTriggered: if (root.askRunning && root.askClosing) killer.exec(["pkill", "-9", "-f", root.scriptPath])
    }

    GlobalShortcut {
        name: "askToggle"
        description: Translation.tr("Toggle the Brave Ask panel")

        onPressed: root.toggle("ask")
    }

    GlobalShortcut {
        name: "askPanelClosed"
        description: Translation.tr("Brave Ask panel closed")

        onPressed: root.onAskClosed()
    }

    // Sent by scripts/ask-panel.py as soon as its window is on screen.
    GlobalShortcut {
        name: "askPanelShown"
        description: Translation.tr("Brave Ask panel is ready")

        onPressed: root.onAskShown()
    }
}
