import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Wayland
import "../Core"
import "../services"
import "../components"

// Corvantium Control Centre.
//
// A single sheet of glass on the right edge, opened from the island, the status
// cluster or the keyboard. Every control drives a real service; anything the
// machine cannot do is rendered as unavailable rather than as a dead toggle.
PanelWindow {
    id: win

    readonly property var targetScreen: {
        const screens = Quickshell.screens;
        for (let i = 0; i < screens.length; i++) {
            if (screens[i].name === Ui.focusedScreen)
                return screens[i];
        }
        return screens.length > 0 ? screens[0] : null;
    }

    screen: win.targetScreen
    visible: Ui.controlCenterOpen && !Ui.overviewOpen
    color: "transparent"
    exclusiveZone: 0

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "corvantium:control"
    WlrLayershell.keyboardFocus: Ui.controlCenterOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    property var selectedNetwork: null
    property string password: ""
    property bool audioExpanded: false
    property bool bluetoothExpanded: false

    function close() {
        Ui.closeSurface();
    }

    function submitNetwork() {
        if (!win.selectedNetwork)
            return;
        Net.connectTo(win.selectedNetwork, win.password);
        win.password = "";
        win.selectedNetwork = null;
    }

    // Scrim: clicking the desktop closes the surface.
    Rectangle {
        anchors.fill: parent
        // A light wash, not a full-screen takeover: the bar stays visible and
        // the desktop remains readable behind the popover.
        color: Theme.alpha(Theme.void0, 0.12)
        opacity: Ui.controlCenterOpen ? 1 : 0

        Behavior on opacity {
            NumberAnimation { duration: Motion.base; easing.type: Motion.outCurve }
        }

        TapHandler {
            onTapped: win.close()
        }
    }

    // ── Panel ────────────────────────────────────────────────────────────────
    Surface {
        id: panel

        anchors.right: parent.right
        anchors.rightMargin: 14
        anchors.top: parent.top
        anchors.topMargin: 46
        width: Math.min(392, win.width - 28)
        height: Math.min(content.implicitHeight + 36, win.height - 58)
        radius: Theme.r5
        topColor: Theme.glassFloatTop
        bottomColor: Theme.glassFloatBottom
        rimColor: Theme.alpha(Theme.ink, 0.13)

        opacity: Ui.controlCenterOpen ? 1 : 0
        transform: Translate {
            y: Ui.controlCenterOpen ? 0 : -14
            Behavior on y {
                NumberAnimation { duration: Motion.base; easing.type: Motion.outQuint }
            }
        }
        Behavior on opacity {
            NumberAnimation { duration: Motion.base; easing.type: Motion.outCurve }
        }

        Flickable {
            id: scroller

            anchors.fill: parent
            anchors.margins: 18
            contentWidth: width
            contentHeight: content.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            // The panel can be shorter than its content on a small output;
            // scrolling keeps every control reachable instead of clipping the
            // session row.
            WheelHandler {
                onWheel: event => {
                    const limit = Math.max(0, scroller.contentHeight - scroller.height);
                    scroller.contentY = Math.max(0, Math.min(limit,
                        scroller.contentY - event.angleDelta.y / 2));
                }
            }

            ColumnLayout {
                id: content
                width: scroller.width
                spacing: 9

                // Header
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0
                        Text {
                            text: "CORVANTIUM"
                            color: Theme.accent
                            font.family: Theme.mono
                            font.pixelSize: Theme.micro
                            font.letterSpacing: 1.8
                            font.bold: true
                        }
                        Text {
                            text: "Control Centre"
                            color: Theme.ink
                            font.family: Theme.sans
                            font.pixelSize: Theme.headline
                            font.weight: Font.DemiBold
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                    }

                    Interactive {
                        width: 26
                        height: 26
                        implicitWidth: 26
                        implicitHeight: 26
                        onClicked: win.close()
                        Rectangle {
                            anchors.fill: parent
                            radius: 13
                            color: parent.active ? Theme.alpha(Theme.ink, 0.1) : "transparent"
                        }
                        Glyph { anchors.centerIn: parent; name: "close"; size: 11; tint: Theme.inkDim }
                    }
                }

                // ── Connectivity ─────────────────────────────────────────────
                component Section: ColumnLayout {
                    id: section
                    property string label: ""
                    Layout.fillWidth: true
                    spacing: 8

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        Text {
                            text: section.label.toUpperCase()
                            color: Theme.inkFaint
                            font.family: Theme.mono
                            font.pixelSize: Theme.micro
                            font.letterSpacing: 1.2
                        }
                        Rectangle {
                            Layout.fillWidth: true
                            height: 1
                            color: Theme.alpha(Theme.ink, 0.06)
                        }
                    }
                }

                Section {
                    label: "Network"

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10

                        Glyph {
                            name: Net.wifiEnabled ? "wifi" : "wifiOff"
                            size: 15
                            tint: Net.wifiEnabled ? Theme.ice : Theme.inkFaint
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 0
                            Text {
                                text: "Wi-Fi"
                                color: Theme.ink
                                font.family: Theme.sans
                                font.pixelSize: Theme.body
                            }
                            Text {
                                text: Net.wifiLabel
                                color: Theme.inkFaint
                                font.family: Theme.sans
                                font.pixelSize: Theme.micro
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                        }
                        Switch {
                            checked: Net.wifiEnabled
                            interactive: Net.wifiAvailable
                            opacity: Net.wifiAvailable ? 1 : 0.4
                            onToggled: value => Net.setWifiEnabled(value)
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2
                        visible: Net.wifiEnabled

                        Repeater {
                            model: Net.wifiNetworks.slice(0, 5)

                            delegate: Interactive {
                                id: networkRow

                                required property var modelData
                                Layout.fillWidth: true
                                implicitHeight: 30
                                height: 30

                                Rectangle {
                                    anchors.fill: parent
                                    radius: Theme.r1
                                    color: networkRow.active || (win.selectedNetwork === networkRow.modelData)
                                        ? Theme.alpha(Theme.ink, 0.07) : "transparent"
                                }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 8
                                    anchors.rightMargin: 8
                                    spacing: 8

                                    Glyph {
                                        name: "wifi"
                                        size: 11
                                        tint: networkRow.modelData.connected ? Theme.mint : Theme.inkFaint
                                        opacity: Math.max(0.35, (networkRow.modelData.signalStrength || 0) / 100)
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        text: networkRow.modelData.name || "Hidden network"
                                        color: networkRow.modelData.connected ? Theme.ink : Theme.inkSoft
                                        font.family: Theme.sans
                                        font.pixelSize: Theme.body
                                        elide: Text.ElideRight
                                    }
                                    Glyph {
                                        visible: networkRow.modelData.connected
                                        name: "check"
                                        size: 10
                                        tint: Theme.mint
                                    }
                                    Glyph {
                                        visible: !networkRow.modelData.connected
                                            && networkRow.modelData.security !== 0
                                        name: "lock"
                                        size: 9
                                        tint: Theme.inkFaint
                                    }
                                }

                                onClicked: {
                                    if (networkRow.modelData.connected)
                                        return;
                                    win.selectedNetwork = networkRow.modelData;
                                    win.password = "";
                                }
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        visible: win.selectedNetwork !== null
                        Text {
                            text: "Password"
                            color: Theme.inkFaint
                            font.family: Theme.mono
                            font.pixelSize: Theme.micro
                        }
                        TextField {
                            id: passwordField
                            Layout.fillWidth: true
                            Layout.preferredHeight: 28
                            placeholderText: win.selectedNetwork ? (win.selectedNetwork.name || "") : ""
                            echoMode: TextInput.Password
                            color: Theme.ink
                            font.family: Theme.sans
                            font.pixelSize: Theme.body
                            placeholderTextColor: Theme.inkFaint
                            selectByMouse: true
                            background: Rectangle {
                                radius: Theme.r1
                                color: Theme.alpha(Theme.ink, 0.06)
                                border.width: 1
                                border.color: parent.activeFocus ? Theme.alpha(Theme.accent, 0.5) : "transparent"
                            }
                            onTextChanged: win.password = text
                            onAccepted: win.submitNetwork()
                            Component.onCompleted: forceActiveFocus()
                        }
                        Interactive {
                            width: 30
                            height: 28
                            implicitWidth: 30
                            implicitHeight: 28
                            onClicked: win.submitNetwork()
                            Rectangle {
                                anchors.fill: parent
                                radius: Theme.r1
                                color: Theme.alpha(Theme.accent, 0.18)
                            }
                            Glyph { anchors.centerIn: parent; name: "chevronRight"; size: 12; tint: Theme.accent }
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        visible: Net.lastError !== ""
                        text: Net.lastError
                        color: Theme.danger
                        font.family: Theme.sans
                        font.pixelSize: Theme.micro
                        wrapMode: Text.WordWrap
                    }
                }

                Section {
                    label: "Bluetooth"

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10

                        Glyph {
                            name: "bluetooth"
                            size: 15
                            tint: Net.bluetoothEnabled ? Theme.plasma : Theme.inkFaint
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 0
                            Text {
                                text: "Bluetooth"
                                color: Theme.ink
                                font.family: Theme.sans
                                font.pixelSize: Theme.body
                            }
                            Text {
                                text: !Net.bluetoothAvailable
                                    ? "No adapter"
                                    : (Net.connectedDevices.length > 0
                                        ? Net.connectedDevices[0].name
                                        : (Net.discovering ? "Scanning…" : "Not connected"))
                                color: Theme.inkFaint
                                font.family: Theme.sans
                                font.pixelSize: Theme.micro
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                        }
                        Interactive {
                            width: 26
                            height: 26
                            implicitWidth: 26
                            implicitHeight: 26
                            visible: Net.bluetoothAvailable && Net.bluetoothEnabled
                            onClicked: Net.toggleDiscovery()
                            Rectangle {
                                anchors.fill: parent
                                radius: 13
                                color: Net.discovering ? Theme.alpha(Theme.plasma, 0.18)
                                                       : (parent.active ? Theme.alpha(Theme.ink, 0.1) : "transparent")
                            }
                            Glyph {
                                anchors.centerIn: parent
                                name: "search"
                                size: 11
                                tint: Net.discovering ? Theme.plasma : Theme.inkDim
                            }
                        }
                        Switch {
                            checked: Net.bluetoothEnabled
                            interactive: Net.bluetoothAvailable
                            accent: Theme.plasma
                            opacity: Net.bluetoothAvailable ? 1 : 0.4
                            onToggled: value => Net.setBluetoothEnabled(value)
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2
                        visible: Net.bluetoothEnabled

                        Repeater {
                            model: Net.bluetoothDevices.slice(0, 4)

                            delegate: Interactive {
                                id: deviceRow
                                required property var modelData
                                Layout.fillWidth: true
                                height: 30
                                implicitHeight: 30

                                Rectangle {
                                    anchors.fill: parent
                                    radius: Theme.r1
                                    color: deviceRow.active ? Theme.alpha(Theme.ink, 0.07) : "transparent"
                                }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 8
                                    anchors.rightMargin: 8
                                    spacing: 8

                                    Glyph {
                                        name: "bluetooth"
                                        size: 11
                                        tint: deviceRow.modelData.connected ? Theme.plasma : Theme.inkFaint
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        text: deviceRow.modelData.name || deviceRow.modelData.address || "Unknown device"
                                        color: Theme.inkSoft
                                        font.family: Theme.sans
                                        font.pixelSize: Theme.body
                                        elide: Text.ElideRight
                                    }
                                    Text {
                                        visible: Net.batteryOf(deviceRow.modelData) >= 0
                                        text: Net.batteryOf(deviceRow.modelData) + "%"
                                        color: Theme.inkFaint
                                        font.family: Theme.mono
                                        font.pixelSize: Theme.micro
                                    }
                                    Text {
                                        text: deviceRow.modelData.connected ? "Disconnect" : "Connect"
                                        color: deviceRow.modelData.connected ? Theme.inkDim : Theme.accent
                                        font.family: Theme.mono
                                        font.pixelSize: Theme.micro
                                    }
                                }

                                onClicked: Net.connectDevice(deviceRow.modelData)
                            }
                        }

                        Text {
                            visible: Net.bluetoothDevices.length === 0
                            text: Net.discovering ? "Listening for devices…" : "No paired devices"
                            color: Theme.inkFaint
                            font.family: Theme.sans
                            font.pixelSize: Theme.micro
                        }
                    }
                }

                // ── Sound ────────────────────────────────────────────────────
                Section {
                    label: "Sound"

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10

                        Interactive {
                            width: 30
                            height: 30
                            implicitWidth: 30
                            implicitHeight: 30
                            onClicked: Audio.toggleMute()

                            Rectangle {
                                anchors.fill: parent
                                radius: 9
                                color: Audio.muted ? Theme.alpha(Theme.warning, 0.16)
                                                   : Theme.alpha(Theme.ink, 0.06)
                            }
                            Glyph {
                                anchors.centerIn: parent
                                name: Audio.muted ? "volumeMute" : "volume"
                                size: 13
                                tint: Audio.muted ? Theme.warning : Theme.inkSoft
                            }
                        }

                        Fader {
                            Layout.fillWidth: true
                            value: Audio.volume
                            from: 0
                            to: 1.5
                            accent: Theme.accent
                            interactive: Audio.available
                            onMoved: value => Audio.setVolume(value)
                        }

                        Text {
                            text: Math.round(Audio.volume * 100) + "%"
                            color: Theme.inkSoft
                            font.family: Theme.mono
                            font.pixelSize: Theme.micro
                            horizontalAlignment: Text.AlignRight
                            Layout.preferredWidth: 30
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: Audio.sinkName !== "" ? Audio.sinkName : "No audio output"
                        color: Theme.inkFaint
                        font.family: Theme.sans
                        font.pixelSize: Theme.micro
                        elide: Text.ElideRight
                    }

                    Interactive {
                        Layout.fillWidth: true
                        height: 22
                        implicitHeight: 22
                        onClicked: win.audioExpanded = !win.audioExpanded

                        RowLayout {
                            anchors.fill: parent
                            spacing: 6
                            Text {
                                text: win.audioExpanded ? "Hide outputs" : "Choose output"
                                color: Theme.inkDim
                                font.family: Theme.mono
                                font.pixelSize: Theme.micro
                            }
                            Item { Layout.fillWidth: true }
                            Glyph {
                                name: "chevronDown"
                                size: 9
                                tint: Theme.inkFaint
                                rotation: win.audioExpanded ? 180 : 0
                            }
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2
                        visible: win.audioExpanded

                        Repeater {
                            model: Audio.sinks

                            delegate: Interactive {
                                id: sinkRow
                                required property var modelData
                                Layout.fillWidth: true
                                height: 28
                                implicitHeight: 28

                                readonly property bool isDefault: Audio.isDefaultSink(sinkRow.modelData)

                                Rectangle {
                                    anchors.fill: parent
                                    radius: Theme.r1
                                    color: sinkRow.active ? Theme.alpha(Theme.ink, 0.07) : "transparent"
                                }
                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 8
                                    anchors.rightMargin: 8
                                    spacing: 8
                                    Glyph {
                                        name: "speaker"
                                        size: 11
                                        tint: sinkRow.isDefault ? Theme.mint : Theme.inkFaint
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        text: sinkRow.modelData.description || sinkRow.modelData.name || "Output"
                                        color: sinkRow.isDefault ? Theme.ink : Theme.inkSoft
                                        font.family: Theme.sans
                                        font.pixelSize: Theme.body
                                        elide: Text.ElideRight
                                    }
                                    Glyph {
                                        visible: sinkRow.isDefault
                                        name: "check"
                                        size: 10
                                        tint: Theme.mint
                                    }
                                }
                                onClicked: Audio.makeDefault(sinkRow.modelData)
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10
                        Glyph {
                            name: Audio.micMuted ? "microphoneOff" : "microphone"
                            size: 13
                            tint: Audio.micMuted ? Theme.warning : Theme.inkDim
                        }
                        Text {
                            Layout.fillWidth: true
                            text: "Microphone"
                            color: Theme.inkSoft
                            font.family: Theme.sans
                            font.pixelSize: Theme.body
                        }
                        Switch {
                            checked: !Audio.micMuted
                            interactive: Audio.sourceAudio !== null
                            accent: Theme.mint
                            onToggled: value => {
                                if (value === Audio.micMuted)
                                    Audio.toggleMicMute();
                            }
                        }
                    }
                }

                // ── Display ──────────────────────────────────────────────────
                Section {
                    label: "Display"

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10
                        Glyph { name: "brightness"; size: 13; tint: Theme.inkDim }
                        Fader {
                            Layout.fillWidth: true
                            value: Power.brightness
                            from: 0.01
                            to: 1
                            accent: Theme.ink
                            interactive: Power.brightnessSupported
                            onMoved: value => Power.setBrightness(value)
                        }
                        Text {
                            text: Power.brightnessSupported ? Math.round(Power.brightness * 100) + "%" : "—"
                            color: Theme.inkFaint
                            font.family: Theme.mono
                            font.pixelSize: Theme.micro
                            horizontalAlignment: Text.AlignRight
                            Layout.preferredWidth: 34
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10
                        visible: Power.nightLightSupported

                        Glyph {
                            name: "moon"
                            size: 13
                            tint: Power.nightLightEnabled ? Theme.warning : Theme.inkDim
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 0
                            Text {
                                text: "Night light"
                                color: Theme.inkSoft
                                font.family: Theme.sans
                                font.pixelSize: Theme.body
                            }
                            Text {
                                text: Power.nightLightTemperature + " K"
                                color: Theme.inkFaint
                                font.family: Theme.sans
                                font.pixelSize: Theme.micro
                            }
                        }
                        Switch {
                            checked: Power.nightLightEnabled
                            interactive: Power.nightLightSupported
                            accent: Theme.warning
                            onToggled: Power.toggleNightLight()
                        }
                    }

                    Fader {
                        Layout.fillWidth: true
                        visible: Power.nightLightSupported
                        value: Power.nightLightTemperature
                        from: 2500
                        to: 6000
                        accent: Theme.warning
                        interactive: Power.nightLightSupported
                        onMoved: value => Power.setNightLightTemperature(value)
                    }
                }

                // ── Power ────────────────────────────────────────────────────
                Section {
                    label: "Power"

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1
                            Text {
                                text: Power.batteryReady ? Math.round(Power.level * 100) + "%" : "AC"
                                color: Theme.ink
                                font.family: Theme.mono
                                font.pixelSize: Theme.headline
                                font.bold: true
                            }
                            Text {
                                text: Power.batteryReady
                                    ? Power.batteryLabel
                                        + (Power.secondsRemaining > 0 ? " · " + Fmt.minutes(Power.secondsRemaining) : "")
                                    : "No battery reported"
                                color: Theme.inkFaint
                                font.family: Theme.sans
                                font.pixelSize: Theme.micro
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                        }

                        Glyph {
                            name: Power.charging ? "batteryCharging" : "battery"
                            size: 22
                            tint: Power.level < 0.15 && !Power.charging ? Theme.danger : Theme.mint
                        }
                    }

                    Meter {
                        Layout.fillWidth: true
                        value: Power.level
                        accent: Power.level < 0.15 && !Power.charging ? Theme.danger : Theme.mint
                        thickness: 4
                    }

                    Row {
                        Layout.fillWidth: true
                        spacing: 5
                        visible: Power.powerProfilesSupported

                        Repeater {
                            model: Power.powerProfiles

                            delegate: Interactive {
                                id: profileButton
                                required property var modelData
                                width: (content.width - 10) / Math.max(1, Power.powerProfiles.length)
                                height: 28
                                implicitHeight: 28

                                readonly property bool selected: Power.powerProfile === profileButton.modelData

                                Rectangle {
                                    anchors.fill: parent
                                    radius: Theme.r1
                                    color: profileButton.selected ? Theme.alpha(Theme.accent, 0.18)
                                                                  : (profileButton.active ? Theme.alpha(Theme.ink, 0.09)
                                                                                          : Theme.alpha(Theme.ink, 0.04))
                                    border.width: 1
                                    border.color: profileButton.selected ? Theme.alpha(Theme.accent, 0.4) : "transparent"
                                }
                                Text {
                                    anchors.centerIn: parent
                                    text: String(profileButton.modelData).replace("-", " ")
                                    color: profileButton.selected ? Theme.accent : Theme.inkDim
                                    font.family: Theme.mono
                                    font.pixelSize: Theme.micro
                                    font.capitalization: Font.AllUppercase
                                }
                                onClicked: Power.setPowerProfile(profileButton.modelData)
                            }
                        }
                    }
                }

                // ── Privacy and session ──────────────────────────────────────
                Section {
                    label: "Privacy and session"

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10
                        Glyph {
                            name: Notify.doNotDisturb ? "bellOff" : "bell"
                            size: 13
                            tint: Notify.doNotDisturb ? Theme.ember : Theme.inkDim
                        }
                        Text {
                            Layout.fillWidth: true
                            text: "Do not disturb"
                            color: Theme.inkSoft
                            font.family: Theme.sans
                            font.pixelSize: Theme.body
                        }
                        Switch {
                            checked: Notify.doNotDisturb
                            accent: Theme.ember
                            onToggled: Notify.toggleDoNotDisturb()
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        component SessionButton: Interactive {
                            id: session
                            property string glyph: "lock"
                            property string caption: ""
                            Layout.fillWidth: true
                            height: 46
                            implicitHeight: 46

                            Rectangle {
                                anchors.fill: parent
                                radius: Theme.r2
                                color: session.active ? Theme.alpha(Theme.ink, 0.1) : Theme.alpha(Theme.ink, 0.045)
                            }
                            Column {
                                anchors.centerIn: parent
                                spacing: 2
                                Glyph {
                                    name: session.glyph
                                    size: 13
                                    tint: Theme.inkSoft
                                    anchors.horizontalCenter: parent.horizontalCenter
                                }
                                Text {
                                    text: session.caption
                                    color: Theme.inkFaint
                                    font.family: Theme.mono
                                    font.pixelSize: 8
                                    anchors.horizontalCenter: parent.horizontalCenter
                                }
                            }
                        }

                        SessionButton { glyph: "lock"; caption: "LOCK"; onClicked: Power.sessionAction("lock") }
                        SessionButton { glyph: "suspend"; caption: "SLEEP"; onClicked: Power.sessionAction("suspend") }
                        SessionButton { glyph: "camera"; caption: "SHOT"; onClicked: {
                            Ui.closeSurface();
                            Power.sessionAction("screenshot");
                        } }
                        SessionButton { glyph: "logout"; caption: "EXIT"; onClicked: Power.sessionAction("logout") }
                    }
                }

                Item { Layout.fillHeight: true; Layout.preferredHeight: 2 }
            }
        }

        // Scroll position indicator, drawn outside the scrolled content so it
        // stays put. Visible only when the sheet is taller than the viewport.
        Rectangle {
            readonly property real overflow: Math.max(0, scroller.contentHeight - scroller.height)

            // A couple of clipped padding pixels are not worth a visible
            // indicator; show it only when a real control is out of view.
            visible: overflow > 24
            // Sit in the sheet's right margin so it never covers a control.
            x: scroller.x + scroller.width + 5
            y: scroller.y + (overflow > 0
                ? (scroller.height - height) * (scroller.contentY / overflow)
                : 0)
            width: 3
            height: Math.max(28, scroller.height * (scroller.height / Math.max(1, scroller.contentHeight)))
            radius: 1.5
            color: Theme.alpha(Theme.accent, 0.55)
        }
    }

    Shortcut {
        sequence: "Escape"
        enabled: Ui.controlCenterOpen
        onActivated: win.close()
    }
}
