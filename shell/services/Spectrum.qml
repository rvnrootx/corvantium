pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Audio spectrum from cava.
//
// cava is started only while something is playing and stopped when it pauses,
// so the shell does not keep a capture process alive for nothing.
Scope {
    id: root

    property bool available: true
    property var bars: []
    property int barCount: 30

    readonly property bool active: cavaProcess.running

    function setEnabled(enabled) {
        if (!root.available)
            return;
        if (enabled && !cavaProcess.running)
            cavaProcess.running = true;
        else if (!enabled && cavaProcess.running)
            cavaProcess.running = false;
    }

    function consume(line) {
        const raw = line.split(";");
        if (raw.length < 4)
            return;
        const values = [];
        const step = Math.max(1, Math.floor(raw.length / root.barCount));
        for (let i = 0; i < root.barCount; i++) {
            const value = Number(raw[Math.min(raw.length - 1, i * step)]);
            values.push(isNaN(value) ? 0 : Math.max(0, Math.min(1, value / 100)));
        }
        root.bars = values;
    }

    Process {
        id: cavaProcess
        command: ["cava", "-p", Quickshell.shellDir + "/assets/cava.conf"]
        onExited: (code, status) => {
            root.available = false;
            root.bars = [];
        }
        stdout: SplitParser {
            onRead: line => root.consume(line)
        }
    }
}
