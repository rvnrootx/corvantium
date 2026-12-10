pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "../Core"

// One countdown for the island's timer page.
//
// The remaining time is derived from a wall-clock deadline, so a suspended
// compositor or a slow render tick cannot make the timer drift.
Scope {
    id: root

    property int total: 0          // seconds the current run started with
    property real deadline: 0      // Date.now() + remaining, in ms
    property real remaining: 0     // seconds left
    property bool running: false
    property bool finished: false

    readonly property real fraction: root.total > 0
        ? Math.max(0, Math.min(1, root.remaining / root.total))
        : 0
    readonly property string label: Fmt.duration(Math.ceil(root.remaining))
    readonly property bool idle: !root.running && root.remaining <= 0 && !root.finished

    function start(seconds) {
        const length = seconds !== undefined ? seconds : (root.remaining > 0 ? root.remaining : 300);
        root.total = Math.max(1, Math.round(length));
        root.remaining = root.total;
        root.deadline = Date.now() + root.remaining * 1000;
        root.running = true;
        root.finished = false;
    }

    function startMinutes(minutes) {
        root.start(minutes * 60);
    }

    function pause() {
        if (!root.running)
            return;
        root.remaining = Math.max(0, (root.deadline - Date.now()) / 1000);
        root.running = false;
    }

    function resume() {
        if (root.running || root.remaining <= 0)
            return;
        root.deadline = Date.now() + root.remaining * 1000;
        root.running = true;
        root.finished = false;
    }

    function toggle() {
        if (root.running)
            root.pause();
        else if (root.remaining > 0)
            root.resume();
        else
            root.startMinutes(5);
    }

    function reset() {
        root.running = false;
        root.finished = false;
        root.remaining = 0;
        root.total = 0;
    }

    function addMinutes(minutes) {
        const delta = minutes * 60;
        if (root.running) {
            root.remaining = Math.max(0, (root.deadline - Date.now()) / 1000) + delta;
            root.total = Math.max(root.total, root.remaining);
            root.deadline = Date.now() + root.remaining * 1000;
        } else {
            root.remaining = Math.max(0, root.remaining + delta);
            root.total = Math.max(root.total, root.remaining);
        }
        if (root.remaining > 0)
            root.finished = false;
    }

    function finish() {
        root.running = false;
        root.remaining = 0;
        root.finished = true;
        Ui.osd("timer", 1, "Timer finished");
        notifier.exec(["notify-send", "--app-name", "Corvantium",
                       "--urgency", "critical", "Timer finished",
                       "Your " + Fmt.minutes(root.total) + " timer is done."]);
    }

    Timer {
        interval: 250
        running: root.running
        repeat: true
        onTriggered: {
            const left = (root.deadline - Date.now()) / 1000;
            root.remaining = Math.max(0, left);
            if (left <= 0)
                root.finish();
        }
    }

    Process {
        id: notifier
    }
}
