pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "../Core"

// Brave Ask side panel.
//
// Quickshell 0.3.2 in this build has no Web module, so the page renders in a
// separate frameless QtWebEngine window (scripts/corvantium-ask) that Hyprland
// floats, pins and places against the left edge below the bar. This service
// only owns its lifetime and the shell setting that turns it on or off.
Scope {
    id: root

    readonly property bool enabled: Theme.settings.ask_panel_enabled !== false
    readonly property string script: Quickshell.shellDir + "/../scripts/corvantium-ask"
    readonly property string url: "https://search.brave.com/ask"

    property bool running: false

    function toggle() {
        if (!root.enabled) {
            Ui.osd("ask", 0, "Brave Ask panel is off");
            return;
        }
        if (root.running)
            root.kill();
        else
            root.open();
    }

    function open() {
        if (!root.enabled || root.running)
            return;
        root.running = true;
        launchProcess.exec([root.script, root.url]);
    }

    function kill() {
        root.running = false;
        killer.exec(["pkill", "-f", root.script]);
    }

    Process {
        id: launchProcess
        onExited: root.probe.running = true
    }

    Process {
        id: killer
        onExited: root.probe.running = true
    }

    Process {
        id: probe
        command: ["pgrep", "-f", root.script]
        onExited: (exitCode, exitStatus) => {
            root.running = exitCode === 0;
        }
    }

    Timer {
        interval: 2000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.probe.running = true
    }
}
