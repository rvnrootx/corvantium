pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "../Core"

// CPU and memory load, sampled from /proc rather than a helper daemon.
Scope {
    id: root

    property real cpu: 0
    property real memory: 0
    property real memoryUsed: 0
    property real memoryTotal: 0
    property double previousIdle: 0
    property double previousTotal: 0

    readonly property string cpuLabel: Math.round(root.cpu * 100) + "%"
    readonly property string memoryLabel: Fmt.bytes(root.memoryUsed)

    function consumeStat(text) {
        const line = text.split("\n")[0];
        if (!line)
            return;
        const fields = line.trim().split(/\s+/).slice(1).map(Number);
        if (fields.length < 5)
            return;
        let total = 0;
        for (let i = 0; i < fields.length; i++)
            total += fields[i] || 0;
        const idle = (fields[3] || 0) + (fields[4] || 0);
        const totalDelta = total - root.previousTotal;
        const idleDelta = idle - root.previousIdle;
        if (root.previousTotal > 0 && totalDelta > 0)
            root.cpu = Math.max(0, Math.min(1, 1 - idleDelta / totalDelta));
        root.previousTotal = total;
        root.previousIdle = idle;
    }

    function consumeMemory(text) {
        let total = 0;
        let available = 0;
        const lines = text.split("\n");
        for (let i = 0; i < lines.length; i++) {
            if (lines[i].startsWith("MemTotal:"))
                total = Number(lines[i].replace(/[^0-9]/g, "")) * 1024;
            else if (lines[i].startsWith("MemAvailable:"))
                available = Number(lines[i].replace(/[^0-9]/g, "")) * 1024;
        }
        root.memoryTotal = total;
        root.memoryUsed = Math.max(0, total - available);
        root.memory = total > 0 ? root.memoryUsed / total : 0;
    }

    function sample() {
        statFile.reload();
        memoryFile.reload();
    }

    FileView {
        id: statFile
        path: "/proc/stat"
        onLoaded: root.consumeStat(text())
    }

    FileView {
        id: memoryFile
        path: "/proc/meminfo"
        onLoaded: root.consumeMemory(text())
    }

    Timer {
        interval: 2000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.sample()
    }
}
