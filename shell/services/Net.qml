pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Networking
import Quickshell.Bluetooth
import "../Core"

// NetworkManager and BlueZ.
Scope {
    id: root

    // ── Wi-Fi ────────────────────────────────────────────────────────────────
    readonly property bool wifiAvailable: wifiDevice() !== null
    readonly property bool wifiEnabled: Networking.wifiEnabled
    readonly property var wifiNetworks: {
        const device = wifiDevice();
        if (!device)
            return [];
        const networks = device.networks.values.slice();
        networks.sort((a, b) => {
            if (a.connected !== b.connected)
                return b.connected ? 1 : -1;
            return (b.signalStrength || 0) - (a.signalStrength || 0);
        });
        return networks;
    }
    readonly property var connectedWifi: {
        const list = root.wifiNetworks;
        for (let i = 0; i < list.length; i++) {
            if (list[i].connected)
                return list[i];
        }
        return null;
    }
    readonly property string wifiLabel: connectedWifi
        ? (connectedWifi.name || "Connected")
        : (root.wifiEnabled ? "Not connected" : "Wi-Fi off")

    property string pendingNetworkName: ""
    property string lastError: ""

    function wifiDevice() {
        const devices = Networking.devices.values;
        for (let i = 0; i < devices.length; i++) {
            if (devices[i].type === DeviceType.Wifi)
                return devices[i];
        }
        return null;
    }

    function setWifiEnabled(enabled) {
        Networking.wifiEnabled = enabled;
    }

    function scan() {
        const device = root.wifiDevice();
        if (device && Networking.wifiEnabled)
            device.scannerEnabled = true;
    }

    function connectTo(network, password) {
        if (!network)
            return;
        root.pendingNetworkName = network.name || "";
        root.lastError = "";
        try {
            if (typeof network.connectWithPsk === "function")
                network.connectWithPsk(password || "");
            else
                network.connect();
        } catch (error) {
            root.lastError = "Could not start the connection.";
        }
    }

    function canConnect(network) {
        return network !== null && network.connected !== true;
    }

    // ── Bluetooth ────────────────────────────────────────────────────────────
    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool bluetoothAvailable: adapter !== null
    readonly property bool bluetoothEnabled: adapter ? adapter.enabled === true : false
    readonly property bool discovering: adapter ? adapter.discovering === true : false
    readonly property var bluetoothDevices: {
        if (!adapter)
            return [];
        const devices = adapter.devices.values.slice();
        devices.sort((a, b) => {
            if (a.connected !== b.connected)
                return b.connected ? 1 : -1;
            if (a.paired !== b.paired)
                return b.paired ? 1 : -1;
            return (a.name || "").localeCompare(b.name || "");
        });
        return devices;
    }
    readonly property var connectedDevices: root.bluetoothDevices.filter(device => device.connected === true)

    function setBluetoothEnabled(enabled) {
        if (adapter)
            adapter.enabled = enabled;
    }

    function toggleDiscovery() {
        if (adapter)
            adapter.discovering = !adapter.discovering;
    }

    function connectDevice(device) {
        if (!device)
            return;
        if (device.connected === true) {
            if (typeof device.disconnect === "function")
                device.disconnect();
        } else if (typeof device.connect === "function") {
            device.connect();
        }
    }

    function batteryOf(device) {
        if (!device)
            return -1;
        const value = device.battery;
        return typeof value === "number" && value >= 0 ? Math.round(value) : -1;
    }

    // ── Throughput ───────────────────────────────────────────────────────────
    property real receiveRate: 0
    property real transmitRate: 0
    property double lastSampleTime: 0
    property double lastReceiveBytes: -1
    property double lastTransmitBytes: -1

    readonly property string activeInterface: {
        const devices = Networking.devices.values;
        for (let i = 0; i < devices.length; i++) {
            if (devices[i].connected && devices[i].name !== "lo")
                return devices[i].name;
        }
        return "";
    }

    function consumeInterfaces(text) {
        const now = Date.now();
        let receive = 0;
        let transmit = 0;
        const lines = text.split("\n");
        for (let i = 2; i < lines.length; i++) {
            const parts = lines[i].trim().split(/[:\s]+/);
            if (parts.length < 10 || parts[0] === "lo" || parts[0] === "")
                continue;
            receive += Number(parts[1]) || 0;
            transmit += Number(parts[9]) || 0;
        }
        if (root.lastReceiveBytes >= 0 && root.lastSampleTime > 0) {
            const elapsed = Math.max(0.5, (now - root.lastSampleTime) / 1000);
            root.receiveRate = Math.max(0, (receive - root.lastReceiveBytes) / elapsed);
            root.transmitRate = Math.max(0, (transmit - root.lastTransmitBytes) / elapsed);
        }
        root.lastReceiveBytes = receive;
        root.lastTransmitBytes = transmit;
        root.lastSampleTime = now;
    }

    function refreshThroughput() {
        interfaceFile.reload();
    }

    FileView {
        id: interfaceFile
        path: "/proc/net/dev"
        onLoaded: root.consumeInterfaces(text())
        onLoadFailed: {
            root.receiveRate = 0;
            root.transmitRate = 0;
        }
    }

    Timer {
        interval: 2000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refreshThroughput()
    }

    Timer {
        interval: 15000
        running: Networking.wifiEnabled
        repeat: true
        onTriggered: root.scan()
    }
}
