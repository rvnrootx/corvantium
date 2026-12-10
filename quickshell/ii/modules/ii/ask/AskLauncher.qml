pragma ComponentBehavior: Bound

import qs
import qs.modules.common
import qs.services
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

// Brave Ask side panel.
//
// This Quickshell build has no Web module, so the page lives in a separate
// frameless QtWebEngine window (scripts/ask-panel.py). Hyprland floats and pins
// that window against the left edge below the bar, which makes it read as part
// of the shell. This item only owns the window's lifetime and the setting that
// turns the panel on or off.
Item {
    id: root

    visible: false
    width: 0
    height: 0

    readonly property bool enabled: Config.options?.askPanel?.enable ?? true
    readonly property string scriptPath: Quickshell.shellDir + "/scripts/ask-panel.py"
    readonly property string url: "https://search.brave.com/ask"

    property bool running: false

    function toggle() {
        if (!root.enabled) {
            Quickshell.execDetached(["notify-send", "--app-name", "Corvantium",
                                     "Brave Ask panel is off",
                                     "Turn it on in Config: askPanel.enable"]);
            return;
        }
        if (root.running)
            root.stop();
        else
            root.start();
    }

    function start() {
        if (root.running)
            return;
        root.running = true;
        launcher.exec(["python3", root.scriptPath, root.url]);
        probe.running = true;
    }

    function stop() {
        root.running = false;
        stopper.exec(["pkill", "-9", "-f", root.scriptPath]);
        probe.running = true;
    }

    Process {
        id: launcher

        onExited: probe.running = true
    }

    Process {
        id: stopper

        onExited: probe.running = true
    }

    Process {
        id: probe

        command: ["pgrep", "-f", root.scriptPath]
        onExited: (exitCode, exitStatus) => {
            root.running = exitCode === 0;
        }
    }

    Timer {
        interval: 2000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: probe.running = true
    }

    GlobalShortcut {
        name: "askToggle"
        description: Translation.tr("Toggle the Brave Ask side panel")

        onPressed: root.toggle()
    }
}
