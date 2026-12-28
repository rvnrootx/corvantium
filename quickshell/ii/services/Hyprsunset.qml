pragma Singleton

import QtQuick
import qs.modules.common
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

/**
 * Simple hyprsunset service with automatic mode.
 * In theory we don't need this because hyprsunset has a config file, but it somehow doesn't work.
 * It should also be possible to control it via hyprctl, but it doesn't work consistently either so we're just killing and launching.
 */
Singleton {
    id: root
    signal gammaChangeAttempt()

    readonly property real gammaLowerLimit: 25

    property string from: Config.options?.light?.night?.from ?? "19:00" 
    property string to: Config.options?.light?.night?.to ?? "06:30"
    property bool automatic: Config.options?.light?.night?.automatic && (Config?.ready ?? true)
    property int colorTemperature: Config.options?.light?.night?.colorTemperature ?? 5000
    property int defaultColorTemperature: 6000
    property int gamma: 100
    property bool shouldBeOn
    property bool firstEvaluation: true
    property bool temperatureActive: false
    // True when the state could be read from the running hyprsunset.
    // False means the backend is missing or unreachable in this session.
    property bool available: false
    // Only the shell process that called load() drives the state. Other
    // processes (the Settings app) only read it and send toggles.
    property bool started: false
    // The start-up state has been applied once the backend answered.
    property bool restored: true

    property int fromHour: Number(from.split(":")[0])
    property int fromMinute: Number(from.split(":")[1])
    property int toHour: Number(to.split(":")[0])
    property int toMinute: Number(to.split(":")[1])

    property int clockHour: DateTime.clock.hours
    property int clockMinute: DateTime.clock.minutes

    property var manualActive
    property int manualActiveHour
    property int manualActiveMinute

    onClockMinuteChanged: reEvaluate()
    onAutomaticChanged: {
        root.manualActive = undefined;
        root.firstEvaluation = true;
        reEvaluate();
    }

    function inBetween(t, from, to) {
        if (from < to) {
            return (t >= from && t <= to);
        } else {
            // Wrapped around midnight
            return (t >= from || t <= to);
        }
    }

    function reEvaluate() {
        const t = clockHour * 60 + clockMinute;
        const from = fromHour * 60 + fromMinute;
        const to = toHour * 60 + toMinute;
        const manualActive = manualActiveHour * 60 + manualActiveMinute;

        if (root.manualActive !== undefined && (inBetween(from, manualActive, t) || inBetween(to, manualActive, t))) {
            root.manualActive = undefined;
        }
        root.shouldBeOn = inBetween(t, from, to);
        if (firstEvaluation) {
            firstEvaluation = false;
            root.ensureState();
        }
    }

    // Epoch seconds of the last schedule boundary (from/to) at or before now.
    function lastBoundaryTime(nowSec) {
        const now = new Date(nowSec * 1000);
        const at = (h, m) => {
            const d = new Date(now);
            d.setHours(h, m, 0, 0);
            return Math.floor(d.getTime() / 1000);
        };
        let last = Math.max(at(root.fromHour, root.fromMinute), at(root.toHour, root.toMinute));
        if (last > nowSec)
            last -= 86400;
        return last;
    }

    onShouldBeOnChanged: ensureState()
    function ensureState() {
        // Wait for a real state read: hyprctl does nothing until hyprsunset is up.
        if (!root.started || !root.available || root.manualActive !== undefined)
            return;
        let wanted;
        if (root.automatic) {
            const choiceAt = Config.options?.light?.night?.enabledAt ?? 0;
            const manualPending = choiceAt > 0 && choiceAt >= root.lastBoundaryTime(Math.floor(Date.now() / 1000));
            wanted = manualPending
                ? Config.options?.light?.night?.enabled === true
                : root.inBetween(root.clockHour * 60 + root.clockMinute, root.fromHour * 60 + root.fromMinute, root.toHour * 60 + root.toMinute);
        } else {
            wanted = Config.options?.light?.night?.enabled === true;
        }
        if (wanted === root.temperatureActive)
            return;
        if (wanted) {
            root.enableTemperature();
        } else {
            root.disableTemperature();
        }
    }

    function startHyprsunset() {
        Quickshell.execDetached(["bash", "-c", `pidof hyprsunset || hyprsunset`]);
    }

    function load() {
        root.started = true;
        root.restored = false;
        root.startHyprsunset();
        root.fetchState();
    }

    Timer {
        id: updateHyprsunset
        interval: 100
        repeat: false
        onTriggered: {
            root.ensureState();
            root.setGamma(root.gamma);
        }
    }

    function enableTemperature() {
        if (!root.available)
            return;
        root.temperatureActive = true;
        root.startHyprsunset();
        Quickshell.execDetached(["bash", "-c", `hyprctl hyprsunset temperature ${root.colorTemperature}`]);
        confirmTimer.restart();
    }

    function disableTemperature() {
        if (!root.available)
            return;
        root.temperatureActive = false;
        Quickshell.execDetached(["bash", "-c", `hyprctl hyprsunset temperature ${root.defaultColorTemperature}`]);
        confirmTimer.restart();
    }

    function setGamma(gamma) {
        root.gamma = Math.max(root.gammaLowerLimit, Math.min(100, gamma));

        root.gammaChangeAttempt();

        root.startHyprsunset();
        Quickshell.execDetached(["bash", "-c", `hyprctl hyprsunset gamma ${root.gamma}`]);
    }

    function fetchState() {
        if (fetchProc.running)
            return;
        fetchProc.running = true;
    }

    Timer {
        id: confirmTimer
        interval: 150
        repeat: false
        onTriggered: root.fetchState()
    }

    // Keep the state equal to the real hyprsunset state, also when another
    // process (Settings app or the night light keybind) changed it.
    Timer {
        interval: 1500
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.fetchState()
    }

    Process {
        id: fetchProc
        // hyprsunset is the one source of truth. If hyprctl is missing, or
        // hyprsunset is not running, or the session has no gamma protocol
        // (e.g. COSMIC), the output is not a number and the state is unavailable.
        command: ["bash", "-c", `
            out="$(hyprctl hyprsunset temperature 2>/dev/null)"
            case "$out" in
                ''|*[!0-9]*) echo unavailable ;;
                *) echo "$out" ;;
            esac
        `]
        stdout: StdioCollector {
            id: stateCollector
            onStreamFinished: {
                const output = stateCollector.text.trim();
                if (/^[0-9]+$/.test(output)) {
                    root.available = true;
                    root.temperatureActive = (Number(output) !== root.defaultColorTemperature); // 6000 is the default when off
                    if (!root.restored) {
                        root.restored = true;
                        root.ensureState();
                    }
                } else {
                    root.available = false;
                }
            }
        }
    }

    function toggleTemperature(active = undefined) {
        if (!root.available)
            return;
        if (root.manualActive === undefined) {
            root.manualActive = root.temperatureActive;
            root.manualActiveHour = root.clockHour;
            root.manualActiveMinute = root.clockMinute;
        }

        root.manualActive = active !== undefined ? active : !root.temperatureActive;
        // Save the user's choice so the next start restores it.
        if (Config.options?.light?.night) {
            Config.options.light.night.enabled = root.manualActive;
            Config.options.light.night.enabledAt = Math.floor(Date.now() / 1000);
        }
        if (root.manualActive) {
            root.enableTemperature();
        } else {
            root.disableTemperature();
        }
    }

    // Change temp
    Connections {
        target: Config.options.light.night
        function onColorTemperatureChanged() {
            if (!root.temperatureActive) return;
            Quickshell.execDetached(["hyprctl", "hyprsunset", "temperature", `${Config.options.light.night.colorTemperature}`]);
        }
    }
}
