import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import "../Core"
import "../services"
import "../components"

// Corvantium Settings.
//
// A focused sheet over a dimmed desktop for the compositor options people
// actually change plus the shell's own preferences. Hyprland values are
// persisted in hyprland/overrides.lua (merged by main.lua on every reload) and
// applied with `hyprctl reload`; shell values go straight into
// shell/settings.json, which Theme already watches.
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
    visible: Ui.settingsOpen && !Ui.overviewOpen
    color: "transparent"
    exclusiveZone: 0

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "corvantium:settings"
    WlrLayershell.keyboardFocus: Ui.settingsOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    readonly property string scriptsDir: Quickshell.shellDir + "/../scripts"
    readonly property string helper: win.scriptsDir + "/corvantium-settings"

    property var options: ({})
    property string section: "appearance"
    property string error: ""
    property string pendingKey: ""
    property var pendingValue: null

    function opt(key, fallback) {
        const value = win.options[key];
        return value === undefined || value === null ? fallback : value;
    }

    function queueHypr(key, value) {
        win.pendingKey = key;
        win.pendingValue = value;
        applyTimer.restart();
    }

    function setShell(key, value) {
        win.error = "";
        shellProcess.exec([win.helper, "set", "shell", key, String(value)]);
    }

    function readOptions() {
        readProcess.exec([win.helper, "read"]);
    }

    onVisibleChanged: {
        if (visible) {
            win.section = "appearance";
            win.error = "";
            readOptions();
        }
    }

    Timer {
        id: applyTimer
        interval: 180
        onTriggered: {
            if (win.pendingKey === "")
                return;
            win.error = "";
            setProcess.exec([win.helper, "set", "hypr", win.pendingKey, String(win.pendingValue)]);
            win.pendingKey = "";
        }
    }

    Process {
        id: readProcess
        command: [win.helper, "read"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    win.options = JSON.parse(text);
                } catch (error) {
                    win.error = "Could not read the current Hyprland configuration.";
                }
            }
        }
    }

    Process {
        id: setProcess
        onExited: (code, status) => {
            if (code !== 0)
                win.error = "The compositor rejected that value.";
            readOptions();
        }
    }

    Process {
        id: shellProcess
        onExited: (code, status) => {
            if (code !== 0)
                win.error = "Could not write the shell preference.";
        }
    }

    Process {
        id: actionProcess
    }

    // Scrim
    Rectangle {
        anchors.fill: parent
        color: Theme.alpha(Theme.void0, 0.55)
        opacity: Ui.settingsOpen ? 1 : 0

        Behavior on opacity {
            NumberAnimation { duration: Motion.base; easing.type: Motion.outCurve }
        }

    }

    Shortcut {
        sequence: "Escape"
        onActivated: Ui.closeSurface()
    }

    // ── Sheet ────────────────────────────────────────────────────────────────
    Surface {
        id: sheet

        anchors.centerIn: parent
        width: Math.min(840, win.width - 48)
        height: Math.min(624, win.height - 96)
        radius: Theme.r5
        topColor: Theme.glassFloatTop
        bottomColor: Theme.glassFloatBottom
        rimColor: Theme.alpha(Theme.ink, 0.13)
        shadowStrength: 0.6

        opacity: Ui.settingsOpen ? 1 : 0
        scale: Ui.settingsOpen ? 1 : 0.97
        Behavior on opacity { NumberAnimation { duration: Motion.base; easing.type: Motion.outCurve } }
        Behavior on scale { NumberAnimation { duration: Motion.base; easing.type: Motion.outQuint } }

        RowLayout {
            anchors.fill: parent
            anchors.margins: 22
            spacing: 22

            // ── Navigation ───────────────────────────────────────────────────
            ColumnLayout {
                Layout.preferredWidth: 186
                Layout.fillHeight: true
                spacing: 3

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2
                    Layout.bottomMargin: 14

                    Text {
                        text: "CORVANTIUM"
                        color: Theme.accent
                        font.family: Theme.mono
                        font.pixelSize: Theme.micro
                        font.letterSpacing: 1.8
                        font.bold: true
                    }
                    Text {
                        text: "Settings"
                        color: Theme.ink
                        font.family: Theme.sans
                        font.pixelSize: Theme.headline
                        font.weight: Font.DemiBold
                    }
                }

                Repeater {
                    model: [
                        { id: "appearance", label: "Appearance", glyph: "palette" },
                        { id: "input", label: "Input", glyph: "mouse" },
                        { id: "shell", label: "Shell", glyph: "grid" },
                        { id: "system", label: "System", glyph: "settings" }
                    ]

                    delegate: Interactive {
                        id: navItem
                        required property var modelData
                        Layout.fillWidth: true
                        implicitHeight: 38
                        height: 38

                        readonly property bool selected: win.section === navItem.modelData.id

                        Rectangle {
                            anchors.fill: parent
                            radius: Theme.r2
                            color: navItem.selected ? Theme.alpha(Theme.accent, 0.14)
                                : (navItem.active ? Theme.alpha(Theme.ink, 0.06) : "transparent")
                        }
                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            spacing: 10
                            Glyph {
                                name: navItem.modelData.glyph
                                size: 13
                                tint: navItem.selected ? Theme.accent : Theme.inkDim
                            }
                            Text {
                                Layout.fillWidth: true
                                text: navItem.modelData.label
                                color: navItem.selected ? Theme.ink : Theme.inkSoft
                                font.family: Theme.sans
                                font.pixelSize: Theme.body
                                font.weight: navItem.selected ? Font.DemiBold : Font.Normal
                            }
                        }
                        onClicked: win.section = navItem.modelData.id
                    }
                }

                Item { Layout.fillHeight: true }

                Text {
                    Layout.fillWidth: true
                    text: "Changes apply immediately."
                    color: Theme.inkFaint
                    font.family: Theme.sans
                    font.pixelSize: Theme.micro
                    wrapMode: Text.WordWrap
                }
            }

            Rectangle {
                Layout.fillHeight: true
                width: 1
                color: Theme.alpha(Theme.ink, 0.07)
            }

            // ── Content ──────────────────────────────────────────────────────
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 10

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Text {
                        Layout.fillWidth: true
                        text: win.section === "appearance" ? "Appearance"
                            : win.section === "input" ? "Input"
                            : win.section === "shell" ? "Shell"
                            : "System"
                        color: Theme.ink
                        font.family: Theme.sans
                        font.pixelSize: Theme.title
                        font.weight: Font.DemiBold
                    }

                    Interactive {
                        width: 26
                        height: 26
                        implicitWidth: 26
                        implicitHeight: 26
                        Accessible.name: "Close settings"
                        onClicked: Ui.closeSurface()

                        Rectangle {
                            anchors.fill: parent
                            radius: 13
                            color: parent.active ? Theme.alpha(Theme.ink, 0.1) : "transparent"
                        }
                        Glyph { anchors.centerIn: parent; name: "close"; size: 11; tint: Theme.inkDim }
                    }
                }

                Flickable {
                    id: scroller
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    contentWidth: width
                    contentHeight: content.implicitHeight
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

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
                        spacing: 6

                        // ── Appearance ───────────────────────────────────────
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            visible: win.section === "appearance"

                            Section { label: "Layout"; Layout.fillWidth: true }

                            SliderRow {
                                label: "Inner gaps"
                                hint: "Space between tiled windows"
                                value: win.opt("general:gaps_in", 6)
                                from: 0
                                to: 30
                                step: 1
                                onMoved: value => win.queueHypr("general:gaps_in", Math.round(value))
                            }
                            SliderRow {
                                label: "Outer gaps"
                                hint: "Space between windows and the screen edge"
                                value: win.opt("general:gaps_out", 10)
                                from: 0
                                to: 60
                                step: 1
                                onMoved: value => win.queueHypr("general:gaps_out", Math.round(value))
                            }
                            SliderRow {
                                label: "Border width"
                                hint: "Active window outline, in pixels"
                                value: win.opt("general:border_size", 2)
                                from: 0
                                to: 8
                                step: 1
                                onMoved: value => win.queueHypr("general:border_size", Math.round(value))
                            }
                            SliderRow {
                                label: "Corner rounding"
                                hint: "Window corner radius"
                                value: win.opt("decoration:rounding", 12)
                                from: 0
                                to: 30
                                step: 1
                                onMoved: value => win.queueHypr("decoration:rounding", Math.round(value))
                            }

                            Section { label: "Window colour"; Layout.fillWidth: true }

                            ColorRow {
                                label: "Active border"
                                hint: "Outline of the focused window"
                                value: win.opt("general:col.active_border", "#ff7a4d")
                                onChosen: colour => win.queueHypr("general:col.active_border",
                                    "rgba(" + String(colour).replace("#", "") + "dd)")
                            }
                            ColorRow {
                                label: "Inactive border"
                                hint: "Outline of unfocused windows"
                                value: win.opt("general:col.inactive_border", "#232d3a")
                                onChosen: colour => win.queueHypr("general:col.inactive_border",
                                    "rgba(" + String(colour).replace("#", "") + "aa)")
                            }

                            Section { label: "Glass"; Layout.fillWidth: true }

                            SliderRow {
                                label: "Active opacity"
                                hint: "Opacity of the focused window"
                                value: win.opt("decoration:active_opacity", 1.0)
                                from: 0.5
                                to: 1
                                step: 0.01
                                onMoved: value => win.queueHypr("decoration:active_opacity", Math.round(value * 100) / 100)
                            }
                            SliderRow {
                                label: "Inactive opacity"
                                hint: "Opacity of unfocused windows"
                                value: win.opt("decoration:inactive_opacity", 0.94)
                                from: 0.4
                                to: 1
                                step: 0.01
                                onMoved: value => win.queueHypr("decoration:inactive_opacity", Math.round(value * 100) / 100)
                            }
                            ToggleRow {
                                label: "Background blur"
                                hint: "Blur surfaces behind windows and the shell"
                                checked: win.opt("decoration:blur:enabled", true) === true
                                onToggled: value => win.queueHypr("decoration:blur:enabled", value)
                            }
                        }

                        // ── Input ────────────────────────────────────────────
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            visible: win.section === "input"

                            Section { label: "Pointer"; Layout.fillWidth: true }

                            SliderRow {
                                label: "Pointer speed"
                                hint: "−1 is slowest, 1 is fastest"
                                value: win.opt("input:sensitivity", 0)
                                from: -1
                                to: 1
                                step: 0.01
                                onMoved: value => win.queueHypr("input:sensitivity", Math.round(value * 100) / 100)
                            }
                            ToggleRow {
                                label: "Natural scrolling"
                                hint: "Move content with the gesture, like a touchscreen"
                                checked: win.opt("input:natural_scroll", false) === true
                                onToggled: value => win.queueHypr("input:natural_scroll", value)
                            }
                            ToggleRow {
                                label: "Follow mouse"
                                hint: "Focus follows the pointer between windows"
                                checked: win.opt("input:follow_mouse", 1) !== 0
                                onToggled: value => win.queueHypr("input:follow_mouse", value ? 1 : 0)
                            }

                            Section { label: "Keyboard"; Layout.fillWidth: true }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 12

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 1
                                    Text {
                                        text: "Layout"
                                        color: Theme.ink
                                        font.family: Theme.sans
                                        font.pixelSize: Theme.body
                                    }
                                    Text {
                                        text: "XKB layout, for example us or de"
                                        color: Theme.inkFaint
                                        font.family: Theme.sans
                                        font.pixelSize: Theme.micro
                                    }
                                }

                                TextField {
                                    id: layoutField
                                    Layout.preferredWidth: 110
                                    Layout.preferredHeight: 30
                                    text: win.opt("input:kb_layout", "us")
                                    color: Theme.ink
                                    font.family: Theme.mono
                                    font.pixelSize: Theme.body
                                    selectByMouse: true
                                    background: Rectangle {
                                        radius: Theme.r1
                                        color: Theme.alpha(Theme.ink, 0.06)
                                        border.width: 1
                                        border.color: layoutField.activeFocus ? Theme.alpha(Theme.accent, 0.5) : "transparent"
                                    }
                                    onAccepted: win.queueHypr("input:kb_layout", text.trim())
                                }
                            }
                        }

                        // ── Shell ────────────────────────────────────────────
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            visible: win.section === "shell"

                            Section { label: "Dock"; Layout.fillWidth: true }

                            ToggleRow {
                                label: "Auto-hide"
                                hint: "Park the dock until the pointer reaches the bottom edge"
                                checked: Theme.settings.dock_autohide !== false
                                onToggled: value => win.setShell("dock_autohide", value)
                            }
                            ToggleRow {
                                label: "Show dock"
                                hint: "Floating application dock above the bottom edge"
                                checked: Theme.settings.dock_enabled !== false
                                onToggled: value => win.setShell("dock_enabled", value)
                            }

                            Section { label: "Dynamic island"; Layout.fillWidth: true }

                            ToggleRow {
                                label: "Show island"
                                hint: "Playback and notification pill in the top band"
                                checked: Theme.settings.island_enabled !== false
                                onToggled: value => win.setShell("island_enabled", value)
                            }

                            Section { label: "Side panels"; Layout.fillWidth: true }

                            ToggleRow {
                                label: "Brave Ask panel"
                                hint: "SUPER + O opens search.brave.com/ask at the left edge"
                                checked: Theme.settings.ask_panel_enabled !== false
                                onToggled: value => win.setShell("ask_panel_enabled", value)
                            }

                            Section { label: "Motion and material"; Layout.fillWidth: true }

                            ToggleRow {
                                label: "Reduce motion"
                                hint: "Shorter animations across the shell"
                                checked: Theme.settings.reduced_motion === true
                                onToggled: value => win.setShell("reduced_motion", value)
                            }
                            ToggleRow {
                                label: "Solid surfaces"
                                hint: "Remove glass transparency from panels"
                                checked: Theme.settings.reduce_transparency === true
                                onToggled: value => win.setShell("reduce_transparency", value)
                            }

                            ChoiceRow {
                                label: "Clock"
                                hint: "Time format in the top band"
                                choices: ["24h", "12h"]
                                value: Theme.settings.time_format === "12h" ? "12h" : "24h"
                                onChosen: value => win.setShell("time_format", value)
                            }
                        }

                        // ── System ───────────────────────────────────────────
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            visible: win.section === "system"

                            Section { label: "Session"; Layout.fillWidth: true }

                            ActionRow {
                                label: "Keybindings"
                                hint: "Searchable list of every Corvantium shortcut"
                                onActivated: {
                                    Ui.closeSurface();
                                    actionProcess.exec([win.scriptsDir + "/corvantium-launch", "keybinds"]);
                                }
                            }
                            ActionRow {
                                label: "Wallpaper"
                                hint: "Pick an image with the configured launcher"
                                onActivated: {
                                    Ui.closeSurface();
                                    actionProcess.exec([win.scriptsDir + "/corvantium-launch", "wallpaper"]);
                                }
                            }
                            ActionRow {
                                label: "Bluetooth devices"
                                hint: "Open the system pairing tool, if installed"
                                onActivated: {
                                    Ui.closeSurface();
                                    actionProcess.exec([win.scriptsDir + "/corvantium-launch", "bluetooth-settings"]);
                                }
                            }

                            Section { label: "Compositor"; Layout.fillWidth: true }

                            ActionRow {
                                label: "Reload Hyprland"
                                hint: "Re-read the Corvantium profile without logging out"
                                onActivated: {
                                    win.error = "";
                                    setProcess.exec([win.helper, "reload"]);
                                }
                            }
                            ActionRow {
                                label: "Reset appearance"
                                hint: "Return gaps, borders, rounding, opacity and blur to defaults"
                                onActivated: {
                                    win.error = "";
                                    setProcess.exec([win.helper, "reset", "hypr"]);
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                Layout.topMargin: 8
                                visible: win.error !== ""
                                text: win.error
                                color: Theme.danger
                                font.family: Theme.sans
                                font.pixelSize: Theme.micro
                                wrapMode: Text.WordWrap
                            }

                            Text {
                                Layout.fillWidth: true
                                Layout.topMargin: 8
                                text: "Corvantium keeps these values in ~/.config/corvantium. Your other Hyprland and Quickshell configurations are never touched."
                                color: Theme.inkFaint
                                font.family: Theme.sans
                                font.pixelSize: Theme.micro
                                wrapMode: Text.WordWrap
                            }
                        }
                    }
                }
            }
        }
    }

    // ── Building blocks ──────────────────────────────────────────────────────
    component Section: RowLayout {
        id: section
        property string label: ""
        spacing: 10
        Layout.topMargin: 8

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

    component SliderRow: ColumnLayout {
        id: sliderRow

        property string label: ""
        property string hint: ""
        property real value: 0
        property real from: 0
        property real to: 1
        property real step: 1
        signal moved(real value)

        Layout.fillWidth: true
        Layout.topMargin: 4
        spacing: 0

        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0
                Text {
                    text: sliderRow.label
                    color: Theme.ink
                    font.family: Theme.sans
                    font.pixelSize: Theme.body
                }
                Text {
                    Layout.fillWidth: true
                    text: sliderRow.hint
                    color: Theme.inkFaint
                    font.family: Theme.sans
                    font.pixelSize: Theme.micro
                    elide: Text.ElideRight
                }
            }

            Text {
                text: sliderRow.step >= 1
                    ? String(Math.round(sliderRow.value))
                    : sliderRow.value.toFixed(2)
                color: Theme.inkSoft
                font.family: Theme.mono
                font.pixelSize: Theme.micro
                horizontalAlignment: Text.AlignRight
                Layout.preferredWidth: 38
                Layout.minimumWidth: 38
            }
        }

        Fader {
            Layout.fillWidth: true
            value: sliderRow.value
            from: sliderRow.from
            to: sliderRow.to
            trackHeight: 3
            knobSize: 11
            onMoved: value => {
                const rounded = sliderRow.step >= 1
                    ? Math.round(value)
                    : Math.round(value / sliderRow.step) * sliderRow.step;
                sliderRow.moved(rounded);
            }
        }
    }

    // Anchored rather than laid out: a RowLayout collapsed the switch to zero
    // width whenever the hint text filled the row.
    component ToggleRow: Item {
        id: toggleRow

        property string label: ""
        property string hint: ""
        property bool checked: false
        signal toggled(bool value)

        Layout.fillWidth: true
        Layout.topMargin: 6
        implicitHeight: 40
        height: 40

        Column {
            anchors.left: parent.left
            anchors.right: toggleSwitch.left
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            spacing: 1
            Text {
                width: parent.width
                text: toggleRow.label
                color: Theme.ink
                font.family: Theme.sans
                font.pixelSize: Theme.body
                elide: Text.ElideRight
            }
            Text {
                width: parent.width
                text: toggleRow.hint
                color: Theme.inkFaint
                font.family: Theme.sans
                font.pixelSize: Theme.micro
                elide: Text.ElideRight
            }
        }

        Switch {
            id: toggleSwitch
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: 38
            height: 22
            checked: toggleRow.checked
            onToggled: value => toggleRow.toggled(value)
        }
    }

    component ChoiceRow: ColumnLayout {
        id: choiceRow

        property string label: ""
        property string hint: ""
        property var choices: []
        property string value: ""
        signal chosen(string value)

        Layout.fillWidth: true
        Layout.topMargin: 6
        spacing: 4

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0
            Text {
                text: choiceRow.label
                color: Theme.ink
                font.family: Theme.sans
                font.pixelSize: Theme.body
            }
            Text {
                text: choiceRow.hint
                color: Theme.inkFaint
                font.family: Theme.sans
                font.pixelSize: Theme.micro
            }
        }

        Row {
            spacing: 6

            Repeater {
                model: choiceRow.choices

                delegate: Interactive {
                    id: choice
                    required property var modelData
                    readonly property bool selected: choiceRow.value === choice.modelData
                    width: 58
                    height: 28
                    implicitWidth: 58
                    implicitHeight: 28

                    Rectangle {
                        anchors.fill: parent
                        radius: Theme.r1
                        color: choice.selected ? Theme.alpha(Theme.accent, 0.18)
                            : (choice.active ? Theme.alpha(Theme.ink, 0.08) : Theme.alpha(Theme.ink, 0.04))
                        border.width: 1
                        border.color: choice.selected ? Theme.alpha(Theme.accent, 0.4) : "transparent"
                    }
                    Text {
                        anchors.centerIn: parent
                        text: choice.modelData
                        color: choice.selected ? Theme.accent : Theme.inkSoft
                        font.family: Theme.mono
                        font.pixelSize: Theme.label
                    }
                    onClicked: choiceRow.chosen(choice.modelData)
                }
            }
        }
    }

    component ColorRow: ColumnLayout {
        id: colourRow

        property string label: ""
        property string hint: ""
        property string value: ""
        property var palette: ["#ff7a4d", "#6fe7c4", "#8fb8ff", "#b08cff", "#f4f6fa", "#3a3f4b"]
        signal chosen(string value)

        Layout.fillWidth: true
        Layout.topMargin: 6
        spacing: 5

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0
            Text {
                text: colourRow.label
                color: Theme.ink
                font.family: Theme.sans
                font.pixelSize: Theme.body
            }
            Text {
                text: colourRow.hint
                color: Theme.inkFaint
                font.family: Theme.sans
                font.pixelSize: Theme.micro
            }
        }

        Row {
            spacing: 8

            Repeater {
                model: colourRow.palette

                delegate: Interactive {
                    id: swatch
                    required property var modelData
                    readonly property bool selected: (colourRow.value || "").toLowerCase() === modelData
                    width: 26
                    height: 26
                    implicitWidth: 26
                    implicitHeight: 26

                    Rectangle {
                        anchors.fill: parent
                        radius: 7
                        color: swatch.modelData
                        border.width: swatch.selected ? 2 : 1
                        border.color: swatch.selected ? Theme.ink : Theme.alpha(Theme.ink, 0.14)
                    }

                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                    onClicked: colourRow.chosen(swatch.modelData)
                }
            }
        }
    }

    component ActionRow: Interactive {
        id: actionRow

        property string label: ""
        property string hint: ""

        signal activated()

        Layout.fillWidth: true
        implicitHeight: 44
        height: 44

        Rectangle {
            anchors.fill: parent
            radius: Theme.r2
            color: actionRow.active ? Theme.alpha(Theme.ink, 0.06) : "transparent"
        }
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 2
            anchors.rightMargin: 2
            spacing: 10
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0
                Text {
                    text: actionRow.label
                    color: Theme.ink
                    font.family: Theme.sans
                    font.pixelSize: Theme.body
                }
                Text {
                    Layout.fillWidth: true
                    text: actionRow.hint
                    color: Theme.inkFaint
                    font.family: Theme.sans
                    font.pixelSize: Theme.micro
                    elide: Text.ElideRight
                }
            }
            Glyph { name: "chevronRight"; size: 11; tint: Theme.inkFaint }
        }
        onClicked: actionRow.activated()
    }
}
