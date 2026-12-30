pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

/**
 * Display arrangement: duplicate, extend right, extend left.
 *
 * scripts/displays.py reads the monitors and writes the matching monitor
 * rules to ~/.config/hypr/monitors.lua, then reloads Hyprland so they apply
 * at once and stay after the next login.
 */
Singleton {
    id: root

    readonly property string scriptPath: Quickshell.shellPath("scripts/displays.py")
    property string arrangement: ""
    property var monitorNames: []
    property bool busy: false
    property string error: ""

    readonly property bool canArrange: root.monitorNames.length >= 2

    function refresh() {
        if (!statusProc.running)
            statusProc.running = true;
    }

    function apply(mode) {
        if (root.busy)
            return;
        root.busy = true;
        root.error = "";
        applyProc.exec(["python3", root.scriptPath, "apply", mode]);
    }

    function readPayload(text) {
        try {
            const data = JSON.parse(text.trim());
            if (!data || !data.ok) {
                root.error = (data && data.error) ? data.error : "Could not change the display layout";
                return false;
            }
            root.arrangement = data.arrangement ?? "";
            root.monitorNames = data.monitors ?? [];
            root.error = "";
            return true;
        } catch (error) {
            return false;
        }
    }

    Component.onCompleted: root.refresh()

    Connections {
        target: Hyprland

        function onRawEvent(event) {
            if (["monitoradded", "monitorremoved", "monitoraddedv2", "monitorremovedv2",
                    "monitorlayoutchanged", "configreloaded"].includes(event.name))
                refreshTimer.restart();
        }
    }

    Timer {
        id: refreshTimer
        interval: 250
        onTriggered: root.refresh()
    }

    Timer { // Fallback when another program changes the layout without an event.
        interval: 5000
        running: true
        repeat: true
        onTriggered: root.refresh()
    }

    Process {
        id: statusProc
        command: ["python3", root.scriptPath, "status"]
        stdout: StdioCollector {
            id: statusCollector
            onStreamFinished: root.readPayload(statusCollector.text)
        }
    }

    Process {
        id: applyProc
        stdout: StdioCollector {
            id: applyCollector
        }
        stderr: StdioCollector {
            id: applyErrCollector
        }
        onExited: (code, status) => {
            root.busy = false;
            if (code === 0 && root.readPayload(applyCollector.text)) {
                refreshTimer.restart();
                return;
            }
            if (root.error === "") {
                const message = applyErrCollector.text.trim();
                root.error = message !== "" ? message : "Could not change the display layout";
            }
        }
    }
}
