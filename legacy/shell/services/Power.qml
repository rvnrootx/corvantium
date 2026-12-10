pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import "../Core"

// Battery, brightness, night light and power profile.
//
// Hardware specifics live in scripts/corvantium-system so this service only
// consumes a small JSON contract and never assumes a device exists.
Scope {
    id: root

    // ── Battery (UPower) ─────────────────────────────────────────────────────
    readonly property var battery: UPower.displayDevice
    readonly property bool batteryReady: battery !== null && battery.ready === true
    readonly property real level: {
        if (!root.batteryReady)
            return 0;
        const raw = root.battery.percentage || 0;
        return Math.max(0, Math.min(1, raw > 1 ? raw / 100 : raw));
    }
    readonly property bool charging: root.batteryReady
        && (root.battery.state === UPowerDeviceState.Charging
            || root.battery.state === UPowerDeviceState.FullyCharged)
    readonly property bool onBattery: root.batteryReady ? root.battery.onBattery === true : false
    readonly property int secondsRemaining: {
        if (!root.batteryReady)
            return 0;
        const value = root.onBattery ? root.battery.timeToEmpty : root.battery.timeToFull;
        return typeof value === "number" && value > 0 ? value : 0;
    }
    readonly property string batteryLabel: root.batteryReady
        ? (root.charging ? "Charging" : (root.onBattery ? "On battery" : "Plugged in"))
        : "No battery"

    // ── Hardware contract from corvantium-system ─────────────────────────────
    property var status: ({ brightness: ({ supported: false }), nightlight: ({ supported: false, enabled: false, temperature: 3500 }), power: ({ supported: false, profile: "", profiles: [] }) })

    readonly property bool brightnessSupported: status.brightness ? status.brightness.supported === true : false
    readonly property int brightnessMax: brightnessSupported ? (status.brightness.max || 0) : 0
    readonly property int brightnessRaw: brightnessSupported ? (status.brightness.current || 0) : 0
    readonly property real brightness: root.brightnessMax > 0 ? root.brightnessRaw / root.brightnessMax : 0

    readonly property bool nightLightSupported: status.nightlight ? status.nightlight.supported === true : false
    readonly property bool nightLightEnabled: nightLightSupported && status.nightlight.enabled === true
    readonly property int nightLightTemperature: status.nightlight ? (status.nightlight.temperature || 3500) : 3500

    readonly property bool powerProfilesSupported: status.power ? status.power.supported === true : false
    readonly property string powerProfile: status.power ? (status.power.profile || "") : ""
    readonly property var powerProfiles: status.power && status.power.profiles ? status.power.profiles : []

    property real pendingBrightness: -1
    property bool pendingBrightnessActive: false

    function refresh() {
        statusProcess.running = true;
    }

    function setBrightness(fraction) {
        if (!root.brightnessSupported)
            return;
        const value = Math.max(0.01, Math.min(1, fraction));
        root.pendingBrightness = value;
        root.pendingBrightnessActive = true;
        Ui.osd("brightness", value, Math.round(value * 100) + "%");
        brightnessCommit.restart();
    }

    function nudgeBrightness(delta) {
        root.setBrightness(root.brightness + delta);
    }

    function toggleNightLight() {
        if (!root.nightLightSupported)
            return;
        actionProcess.exec([Quickshell.shellDir + "/../scripts/corvantium-system",
                            "nightlight", root.nightLightEnabled ? "off" : "on"]);
        status.nightlight.enabled = !root.nightLightEnabled;
        Ui.osd("night", root.nightLightEnabled ? 1 : 0,
                  root.nightLightEnabled ? "Night light on" : "Night light off");
    }

    function setNightLightTemperature(temp) {
        if (!root.nightLightSupported)
            return;
        const value = Math.max(2500, Math.min(6000, Math.round(temp)));
        actionProcess.exec([Quickshell.shellDir + "/../scripts/corvantium-system",
                            "nightlight", "temp", String(value)]);
        status.nightlight.temperature = value;
        status.nightlight.enabled = value < 6000;
        Ui.osd("night", value < 6000 ? 1 : 0,
                  value < 6000 ? "Night light " + value + " K" : "Night light off");
    }

    function setPowerProfile(profile) {
        if (!root.powerProfilesSupported || profile === "")
            return;
        actionProcess.exec([Quickshell.shellDir + "/../scripts/corvantium-system", "power-profile", profile]);
        status.power.profile = profile;
    }

    function sessionAction(action) {
        sessionProcess.exec([Quickshell.shellDir + "/../scripts/corvantium-system", action]);
    }

    Process {
        id: statusProcess
        command: [Quickshell.shellDir + "/../scripts/corvantium-system", "status"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const parsed = JSON.parse(text);
                    if (parsed && typeof parsed === "object")
                        root.status = parsed;
                } catch (error) {
                    // Keep the last known status rather than inventing one.
                }
            }
        }
    }

    Process {
        id: actionProcess
        onExited: statusRefresh.restart()
    }

    Process {
        id: sessionProcess
    }

    Timer {
        id: statusRefresh
        interval: 400
        onTriggered: root.refresh()
    }

    Timer {
        id: brightnessCommit
        interval: 90
        onTriggered: {
            if (!root.pendingBrightnessActive)
                return;
            root.pendingBrightnessActive = false;
            brightnessProcess.exec([
                Quickshell.shellDir + "/../scripts/corvantium-system",
                "brightness-set", String(Math.round(root.pendingBrightness * 100))
            ]);
        }
    }

    Process {
        id: brightnessProcess
        onExited: statusRefresh.restart()
    }

    Timer {
        interval: 20000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }
}
