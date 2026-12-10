pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

/**
 * One row for the three power profiles.
 *
 * Backend order: powerprofilesctl, the PowerProfiles D-Bus service, tlp,
 * cpupower. If none of them can change the profile, `available` stays false and
 * the control centre hides the row.
 */
Singleton {
    id: root

    readonly property var profiles: [
        { "id": "performance", "label": Translation.tr("Gaming") },
        { "id": "balanced", "label": Translation.tr("Balanced") },
        { "id": "power-saver", "label": Translation.tr("Eco") }
    ]

    property string backend: ""        // ppd | dbus | tlp | cpupower | ""
    property string current: ""        // performance | balanced | power-saver
    property bool available: false
    property bool busy: false

    function label(profile) {
        for (const p of root.profiles)
            if (p.id === profile) return p.label;
        return profile;
    }

    function setProfile(profile) {
        if (!root.available || root.busy || root.current === profile) return;
        root.busy = true;
        let cmd = "";
        if (root.backend === "ppd")
            cmd = `powerprofilesctl set '${profile}'`;
        else if (root.backend === "dbus")
            cmd = `busctl --system set-property net.hadess.PowerProfiles /net/hadess/PowerProfiles net.hadess.PowerProfiles ActiveProfile s '${profile}'`;
        else if (root.backend === "tlp")
            cmd = `tlp setmode '${profile}'`;
        else if (root.backend === "cpupower")
            cmd = `cpupower frequency-set -g '${profile === "performance" ? "performance" : (profile === "power-saver" ? "powersave" : "ondemand")}'`;
        root.current = profile;         // optimists: the poll corrects it
        setProc.command = ["bash", "-c", cmd];
        setProc.running = false;
        setProc.running = true;
    }

    Component.onCompleted: root.detect()

    function detect() {
        detectProc.command = ["bash", "-c",
            "if command -v powerprofilesctl >/dev/null 2>&1; then echo ppd;" +
            "elif busctl --system list 2>/dev/null | grep -q 'net.hadess.PowerProfiles'; then echo dbus;" +
            "elif command -v tlp >/dev/null 2>&1 && tlp setmode >/dev/null 2>&1; then echo tlp;" +
            "elif [ -w /sys/devices/system/cpu/cpu0/cpufreq/scaling_governor ] && command -v cpupower >/dev/null 2>&1; then echo cpupower;" +
            "else echo none; fi"];
        detectProc.running = true;
    }

    Process {
        id: detectProc
        property string out: ""
        stdout: StdioCollector {
            onStreamFinished: detectProc.out = text
        }
        onExited: {
            const b = (detectProc.out ?? "").trim().split("\n").pop();
            root.backend = (b === "ppd" || b === "dbus" || b === "tlp" || b === "cpupower") ? b : "";
            root.available = root.backend !== "";
            if (root.available) {
                root.read();
                poll.restart();
            }
        }
    }

    function read() {
        let cmd = "";
        if (root.backend === "ppd")
            cmd = "powerprofilesctl get";
        else if (root.backend === "dbus")
            cmd = "busctl --system get-property net.hadess.PowerProfiles /net/hadess/PowerProfiles net.hadess.PowerProfiles ActiveProfile";
        else if (root.backend === "tlp")
            cmd = "tlp-stat -s 2>/dev/null | grep -i 'mode' | tail -1";
        else if (root.backend === "cpupower")
            cmd = "cat /sys/devices/system/cpu/cpu0/cpufreq/scaling_governor";
        if (cmd === "") return;
        readProc.command = ["bash", "-c", cmd];
        readProc.running = false;
        readProc.running = true;
    }

    Process {
        id: readProc
        property string out: ""
        stdout: StdioCollector {
            onStreamFinished: readProc.out = text
        }
        onExited: {
            let t = (readProc.out ?? "").trim().toLowerCase();
            if (root.backend === "dbus") {
                const m = t.match(/"([a-z-]+)"/);
                if (m) t = m[1];
            } else if (root.backend === "cpupower") {
                t = t.indexOf("powersave") !== -1 ? "power-saver" : (t.indexOf("performance") !== -1 ? "performance" : "balanced");
            } else if (root.backend === "tlp") {
                t = t.indexOf("perf") !== -1 ? "performance" : (t.indexOf("power") !== -1 || t.indexOf("battery") !== -1 ? "power-saver" : "balanced");
            }
            if (["performance", "balanced", "power-saver"].indexOf(t) !== -1)
                root.current = t;
        }
    }

    Process {
        id: setProc
        onExited: {
            root.busy = false;
            root.read();
        }
    }

    Timer {
        id: poll
        interval: 4000
        repeat: true
        running: false
        onTriggered: if (root.available && !root.busy) root.read()
    }
}
