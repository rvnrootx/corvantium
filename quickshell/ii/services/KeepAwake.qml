pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.modules.common
import qs.modules.common.functions

/**
 * One systemd-inhibit lock for idle and sleep.
 *
 * The lock lives in a real child process (`systemd-inhibit ... sleep infinity`),
 * so logind sees it. The `idle:sleep` scope leaves the screen locker free: a
 * manual lock, logind lock and lid handling still work.
 *
 * State is kept in a small file so the tile tells the truth after a restart.
 * On start the old lock is swept: a crashed shell can leave an orphan behind.
 */
Singleton {
    id: root

    readonly property string why: "Corvantium keep awake"
    readonly property string stateDir: FileUtils.trimFileProtocol(`${Directories.state}/corvantium`)
    readonly property string statePath: root.stateDir + "/keep-awake.json"

    property int minutes: 15       // chosen length in minutes, -1 = always on
    property double until: 0       // unix time in ms, 0 = never ends
    property bool active: false
    property int remaining: 0      // seconds left, -1 = always on
    property bool ready: false
    property bool pendingStart: false

    readonly property string label: {
        if (!root.active) return Translation.tr("Off");
        if (root.minutes === -1) return Translation.tr("Awake · always on");
        const m = Math.max(1, Math.ceil(root.remaining / 60));
        return Translation.tr("Awake · %1 min left").arg(m);
    }

    function start(min) {
        root.minutes = min;
        root.active = true;
        root.until = min === -1 ? 0 : Date.now() + min * 60000;
        root.remaining = min === -1 ? -1 : min * 60;
        root.begin();
    }

    function begin() {
        root.pendingStart = true;
        root.sweep();               // never two locks
        root.writeState();
        tick.restart();
    }

    function stop() {
        root.active = false;
        root.remaining = 0;
        root.until = 0;
        tick.stop();
        inhibitProc.running = false;
        root.sweep();
        removeProc.running = true;
    }

    function setChoice(min) {
        if (root.active && root.minutes === min) root.stop();
        else root.start(min);
    }

    function sweep() {
        sweepProc.running = false;
        sweepProc.running = true;
    }
    function writeState() {
        stateWrite.command = ["bash", "-c",
            `mkdir -p '${root.stateDir}' && printf '%s' '{"minutes":${root.minutes},"until":${Math.round(root.until)}}' > '${root.statePath}'`];
        stateWrite.running = false;
        stateWrite.running = true;
    }

    Component.onCompleted: root.probe()

    function probe() {
        probeProc.command = ["bash", "-c",
            `if systemd-inhibit --list --no-pager 2>/dev/null | grep -qF '${root.why}'; then cat '${root.statePath}' 2>/dev/null || echo '{}'; else echo NONE; fi`];
        probeProc.running = true;
    }

    Process {
        id: inhibitProc
        command: ["systemd-inhibit",
            "--what=idle:sleep",
            `--why=${root.why}`,
            "--mode=block",
            "sleep", "infinity"]
    }

    Process {
        id: sweepProc
        command: ["bash", "-c", `pkill -f '[C]orvantium keep awake' ; true`]
        onExited: {
            if (root.pendingStart) {
                root.pendingStart = false;
                inhibitProc.running = true;
            }
        }
    }

    Process {
        id: removeProc
        command: ["rm", "-f", root.statePath]
    }

    Process {
        id: stateWrite
    }

    Process {
        id: probeProc
        property string out: ""
        stdout: StdioCollector {
            onStreamFinished: probeProc.out = text
        }
        onExited: {
            root.ready = true;
            const raw = (probeProc.out ?? "").trim();
            if (raw === "" || raw === "NONE") {
                root.active = false;
                root.remaining = 0;
                removeProc.running = true;
                return;
            }
            let data = {};
            try { data = JSON.parse(raw); } catch (e) { data = {}; }
            const mins = Number(data.minutes ?? 15);
            const untilMs = Number(data.until ?? 0);
            if (untilMs !== 0 && untilMs <= Date.now()) {
                root.active = false;          // stale, sweep it
                root.sweep();
                removeProc.running = true;
                return;
            }
            // Adopt the state and own a fresh lock for the rest of the time.
            let chosen = Number.isFinite(mins) ? mins : 15;
            if ([15, 30, 60, -1].indexOf(chosen) === -1) { // old or odd value: snap to a preset
                const left = untilMs === 0 ? -1 : Math.ceil((untilMs - Date.now()) / 60000);
                chosen = left === -1 ? -1 : (left <= 15 ? 15 : (left <= 30 ? 30 : 60));
            }
            root.minutes = chosen;
            root.until = untilMs;
            root.active = true;
            root.remaining = untilMs === 0 ? -1 : Math.max(1, Math.round((untilMs - Date.now()) / 1000));
            root.begin();
        }
    }

    Timer {
        id: tick
        interval: 1000
        repeat: true
        running: root.active

        onTriggered: {
            if (root.until === 0) {
                root.remaining = -1;
                return;
            }
            root.remaining = Math.max(0, Math.round((root.until - Date.now()) / 1000));
            if (root.remaining <= 0) root.stop();
        }
    }
}
