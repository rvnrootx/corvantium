pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Hyprland client and monitor geometry.
//
// Read through hyprctl rather than guessed: the overview needs real positions,
// sizes and monitor bounds, and the dock needs to know which applications own
// windows.
Scope {
    id: root

    property var clients: []
    property var monitors: []
    property var workspaces: []
    property bool active: false
    property bool available: false
    property string lastError: ""

    readonly property var byWorkspace: {
        const map = {};
        for (let i = 0; i < root.clients.length; i++) {
            const client = root.clients[i];
            const id = client.workspace ? client.workspace.id : 0;
            if (map[id] === undefined)
                map[id] = [];
            map[id].push(client);
        }
        return map;
    }

    readonly property var focusedMonitor: {
        for (let i = 0; i < root.monitors.length; i++) {
            if (root.monitors[i].focused)
                return root.monitors[i];
        }
        return root.monitors.length > 0 ? root.monitors[0] : null;
    }

    function setActive(value) {
        root.active = value;
        if (value)
            root.refresh();
    }

    function refresh() {
        if (!root.active)
            return;
        clientsProcess.running = true;
        monitorsProcess.running = true;
        workspacesProcess.running = true;
    }

    function onClients(text) {
        try {
            const data = JSON.parse(text);
            if (Array.isArray(data)) {
                root.clients = data.filter(client => client.mapped !== false && client.hidden !== true);
                root.available = true;
                root.lastError = "";
            }
        } catch (error) {
            root.available = false;
            root.lastError = "Hyprland client state unavailable.";
        }
    }

    function onMonitors(text) {
        try {
            const data = JSON.parse(text);
            if (Array.isArray(data))
                root.monitors = data;
        } catch (error) {
            root.monitors = [];
        }
    }

    function onWorkspaces(text) {
        try {
            const data = JSON.parse(text);
            if (Array.isArray(data))
                root.workspaces = data;
        } catch (error) {
            root.workspaces = [];
        }
    }

    function monitorFor(client) {
        if (!client)
            return null;
        for (let i = 0; i < root.monitors.length; i++) {
            if (root.monitors[i].id === client.monitor)
                return root.monitors[i];
        }
        return root.focusedMonitor;
    }

    Process {
        id: clientsProcess
        command: ["hyprctl", "clients", "-j"]
        stdout: StdioCollector { onStreamFinished: root.onClients(text) }
    }

    Process {
        id: monitorsProcess
        command: ["hyprctl", "monitors", "-j"]
        stdout: StdioCollector { onStreamFinished: root.onMonitors(text) }
    }

    Process {
        id: workspacesProcess
        command: ["hyprctl", "workspaces", "-j"]
        stdout: StdioCollector { onStreamFinished: root.onWorkspaces(text) }
    }

    Timer {
        interval: 1400
        running: root.active
        repeat: true
        onTriggered: root.refresh()
    }
}
