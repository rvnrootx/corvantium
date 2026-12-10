import QtQuick
import QtQuick.Layouts
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions
import qs.services

// Placement: one line per element, like a game's keybind screen.
// X/Y are pixels from the element's slot. W/H scale that element in percent,
// with no practical upper limit, so anything can be made any size and moved
// anywhere along the bar.
SgPage {
    id: root
    title: "Placement"
    subtitle: "Move and resize anything. Changes apply immediately."

    focus: true
    property string capturing: "" // action id waiting for a new combination
    property string keyMessage: ""
    property bool keyMessageIsError: false

    function beginCapture(actionId) {
        root.capturing = actionId;
        root.keyMessage = "Press the new combination. Escape cancels.";
        root.keyMessageIsError = false;
        root.forceActiveFocus();
    }

    function keyName(key) {
        if (key >= 0x41 && key <= 0x5a)
            return String.fromCharCode(key);
        if (key >= 0x30 && key <= 0x39)
            return String.fromCharCode(key);
        if (key >= 0x01000030 && key <= 0x01000052)
            return "F" + (key - 0x01000030 + 1);
        const names = ({
            0x20: "Space",
            0x01000001: "Tab",
            0x01000012: "Left",
            0x01000013: "Up",
            0x01000014: "Right",
            0x01000015: "Down",
            0x01000010: "Home",
            0x01000011: "End",
            0x01000009: "Print",
            0x2d: "Minus",
            0x3d: "Equal",
            0x5b: "BracketLeft",
            0x5d: "BracketRight",
            0x5c: "Backslash",
            0x3b: "Semicolon",
            0x27: "Apostrophe",
            0x2c: "Comma",
            0x2e: "Period",
            0x2f: "Slash",
            0x60: "Grave"
        });
        return names[key] ?? "";
    }

    function applyCombo(action, combo) {
        const problem = KeybindActions.findConflict(combo, action.id, ({}));
        if (problem !== "") {
            root.keyMessage = "“" + combo + "” cannot be used: " + problem + ". Pick another one.";
            root.keyMessageIsError = true;
            return;
        }
        const map = ({});
        for (const id in KeybindActions.overrides)
            map[id] = KeybindActions.overrides[id];
        if (combo === action.defaultCombo)
            delete map[action.id];
        else
            map[action.id] = combo;
        KeybindActions.applyMap(map);
        root.capturing = "";
        root.keyMessage = action.label + " is now " + combo + ". It works right away.";
        root.keyMessageIsError = false;
    }

    function handleKey(event) {
        const action = KeybindActions.actionById(root.capturing);
        if (!action) {
            root.capturing = "";
            return;
        }
        if (event.key === Qt.Key_Escape) {
            root.capturing = "";
            root.keyMessage = "Cancelled.";
            root.keyMessageIsError = false;
            return;
        }
        if (event.key === Qt.Key_Backspace || event.key === Qt.Key_Delete) {
            root.applyCombo(action, action.defaultCombo);
            return;
        }
        if ([Qt.Key_Shift, Qt.Key_Control, Qt.Key_Alt, Qt.Key_Meta, Qt.Key_CapsLock,
                Qt.Key_NumLock, Qt.Key_ScrollLock, 0x01000053, 0x01000054].includes(event.key))
            return;

        const mods = [];
        if (event.modifiers & Qt.ShiftModifier)
            mods.push("SHIFT");
        if (event.modifiers & Qt.ControlModifier)
            mods.push("CTRL");
        if (event.modifiers & Qt.AltModifier)
            mods.push("ALT");
        if (event.modifiers & Qt.MetaModifier)
            mods.push("SUPER");

        const name = root.keyName(event.key);
        if (name === "") {
            root.keyMessage = "That key cannot be used. Try a letter, a number, an F-key or an arrow.";
            root.keyMessageIsError = true;
            return;
        }
        root.applyCombo(action, mods.concat([name]).join(" + "));
    }

    Keys.onPressed: event => {
        if (root.capturing === "" || event.isAutoRepeat)
            return;
        root.handleKey(event);
        event.accepted = true;
    }

    readonly property var elements: [
        { key: "sidebar", label: "Notepad button" },
        { key: "workspaces", label: "Workspaces" },
        { key: "island", label: "Dynamic island" },
        { key: "hud", label: "Performance strip" },
        { key: "clock", label: "Clock" },
        { key: "battery", label: "Battery" },
        { key: "status", label: "Status icons" },
        { key: "network", label: "Wi-Fi icon" },
        { key: "bluetooth", label: "Bluetooth icon" },
        { key: "tray", label: "System tray" },
        { key: "weather", label: "Weather" }
    ]

    readonly property var order: Config.options.bar.rightOrder ?? []
    readonly property var orderNames: ({
        "clock": "Clock",
        "battery": "Battery",
        "status": "Status icons",
        "tray": "System tray",
        "spacer": "Gap",
        "weather": "Weather"
    })

    function entryFor(key) {
        return Config.options.bar.offsets[key];
    }

    function scalePercent(key, axis) {
        const value = root.entryFor(key)[axis];
        return Math.round((value === undefined ? 1 : value) * 100);
    }

    function move(index, delta) {
        const next = (root.order ?? []).slice();
        const target = index + delta;
        if (target < 0 || target >= next.length) return;
        const [item] = next.splice(index, 1);
        next.splice(target, 0, item);
        Config.options.bar.rightOrder = next;
    }

    function resetEntry(key) {
        const entry = root.entryFor(key);
        entry.x = 0;
        entry.y = 0;
        entry.scaleX = 1;
        entry.scaleY = 1;
    }

    component KeybindCell: Rectangle {
        id: cell
        property string actionId

        readonly property var action: KeybindActions.actionById(cell.actionId)
        readonly property bool capturing: root.capturing === cell.actionId

        Layout.alignment: Qt.AlignVCenter
        implicitWidth: 168
        implicitHeight: 24
        radius: 4
        color: cell.capturing
            ? ColorUtils.applyAlpha(Appearance.colors.colPrimary, 0.18)
            : ColorUtils.applyAlpha(Appearance.colors.colOnLayer0, 0.06)
        border.width: 1
        border.color: cell.capturing
            ? Appearance.colors.colPrimary
            : ColorUtils.applyAlpha(Appearance.colors.colOnLayer0, 0.12)

        StyledText {
            anchors.centerIn: parent
            text: cell.capturing
                ? "[ PRESS A KEY ]"
                : "[ " + (cell.action ? KeybindActions.effectiveCombo(cell.action) : "") + " ]"
            font.pixelSize: Appearance.font.pixelSize.smallest
            font.family: Appearance.font.family.monospace
            color: cell.capturing ? Appearance.colors.colPrimary : Appearance.colors.colOnLayer0
        }

        HoverHandler {
            cursorShape: Qt.PointingHandCursor
        }
        MouseArea {
            anchors.fill: parent
            onClicked: root.beginCapture(cell.actionId)
        }
    }

    component ColumnLabel: StyledText {
        Layout.preferredWidth: 94
        horizontalAlignment: Text.AlignHCenter
        font.pixelSize: Appearance.font.pixelSize.smallest
        font.family: Appearance.font.family.monospace
        font.letterSpacing: 1
        color: Appearance.colors.colSubtext
    }

    SgCard {
        title: "Bar elements"
        hint: "X / Y pixels · W / H percent"

        RowLayout { // Header
            Layout.fillWidth: true
            Layout.topMargin: 2
            Layout.bottomMargin: 2
            spacing: 6

            StyledText {
                Layout.fillWidth: true
                text: "ELEMENT"
                font.pixelSize: Appearance.font.pixelSize.smallest
                font.family: Appearance.font.family.monospace
                font.letterSpacing: 1
                color: Appearance.colors.colSubtext
            }
            ColumnLabel { text: "X" }
            ColumnLabel { text: "Y" }
            ColumnLabel { text: "W %" }
            ColumnLabel { text: "H %" }
            Item { implicitWidth: 26 }
        }

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 1
            color: ColorUtils.applyAlpha(Appearance.colors.colOnLayer0, 0.08)
        }

        Repeater {
            model: root.elements

            RowLayout {
                required property var modelData

                Layout.fillWidth: true
                Layout.topMargin: 1
                Layout.bottomMargin: 1
                spacing: 6

                StyledText {
                    Layout.fillWidth: true
                    text: modelData.label
                    font.pixelSize: Appearance.font.pixelSize.small
                    color: Appearance.colors.colOnLayer0
                }

                SgNumber {
                    value: root.entryFor(modelData.key).x
                    from: -10000
                    to: 10000
                    stepSize: 4
                    onChanged: value => root.entryFor(modelData.key).x = value
                }
                SgNumber {
                    value: root.entryFor(modelData.key).y
                    from: -10000
                    to: 10000
                    stepSize: 4
                    onChanged: value => root.entryFor(modelData.key).y = value
                }
                SgNumber {
                    value: root.scalePercent(modelData.key, "scaleX")
                    from: 10
                    to: 2000
                    stepSize: 5
                    onChanged: value => root.entryFor(modelData.key).scaleX = value / 100
                }
                SgNumber {
                    value: root.scalePercent(modelData.key, "scaleY")
                    from: 10
                    to: 2000
                    stepSize: 5
                    onChanged: value => root.entryFor(modelData.key).scaleY = value / 100
                }

                SgButton {
                    icon: "restart_alt"
                    onActivated: root.resetEntry(modelData.key)
                }
            }
        }
    }

    SgCard {
        title: "Right side order"
        hint: "top of the list sits at the right edge"

        Repeater {
            model: root.order

            RowLayout {
                required property string modelData
                required property int index

                Layout.fillWidth: true
                Layout.topMargin: 1
                Layout.bottomMargin: 1
                spacing: 6

                StyledText {
                    Layout.fillWidth: true
                    text: root.orderNames[modelData] ?? modelData
                    font.pixelSize: Appearance.font.pixelSize.small
                    color: Appearance.colors.colOnLayer0
                }

                SgButton {
                    icon: "arrow_upward"
                    onActivated: root.move(index, -1)
                }
                SgButton {
                    icon: "arrow_downward"
                    onActivated: root.move(index, 1)
                }
            }
        }

        SgRow {
            label: "Reset order"

            SgButton {
                label: "Default"
                onActivated: Config.options.bar.rightOrder = ["clock", "battery", "status", "tray", "spacer", "weather"]
            }
        }
    }

    SgCard {
        title: "Spacing"
        hint: "gap between modules"

        SgRow {
            label: "Gap between modules"

            SgSlider {
                from: 0
                to: 200
                stepSize: 1
                value: Config.options.bar.itemSpacing
                onMoved: value => Config.options.bar.itemSpacing = Math.round(value)
            }
        }

        SgRow {
            label: "Performance strip side"

            SgSegmented {
                implicitWidth: 190
                currentValue: Config.options.bar.hudSide
                options: [
                    { label: "Left", value: "left" },
                    { label: "Right", value: "right" }
                ]
                onSelected: value => Config.options.bar.hudSide = value
            }
        }
    }

    SgCard {
        title: "Left panel"
        hint: "one panel at a time"

        SgRow {
            label: "Notepad key"
            description: "Opens the Notepad panel, and closes it again"

            KeybindCell { actionId: "sidebarLeft" }
        }

        SgRow {
            label: "Brave Ask key"
            description: "Opens the Brave Ask panel, and closes it again"

            KeybindCell { actionId: "askPanel" }
        }

        SgRow {
            label: "Brave Ask panel"
            description: "Off: the Brave Ask key only shows a short message"

            SgToggle {
                checked: Config.options.askPanel.enable
                onToggled: Config.options.askPanel.enable = checked
            }
        }

        SgRow {
            label: "Slide animation"
            description: "Panels slide in from the left edge"

            SgToggle {
                checked: Config.options.askPanel.animateSlide
                onToggled: Config.options.askPanel.animateSlide = checked
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.topMargin: 6
            visible: root.keyMessage !== ""
            implicitHeight: keyMessageRow.implicitHeight + 16
            radius: 6
            color: ColorUtils.applyAlpha(root.keyMessageIsError ? Appearance.colors.colError : Appearance.colors.colPrimary, 0.12)
            border.width: 1
            border.color: ColorUtils.applyAlpha(root.keyMessageIsError ? Appearance.colors.colError : Appearance.colors.colPrimary, 0.4)

            RowLayout {
                id: keyMessageRow
                anchors {
                    left: parent.left
                    right: parent.right
                    top: parent.top
                    margins: 8
                }
                spacing: 8

                MaterialSymbol {
                    Layout.alignment: Qt.AlignVCenter
                    text: root.keyMessageIsError ? "error" : "info"
                    iconSize: 16
                    color: root.keyMessageIsError ? Appearance.colors.colError : Appearance.colors.colPrimary
                }
                StyledText {
                    Layout.fillWidth: true
                    text: root.keyMessage
                    wrapMode: Text.WordWrap
                    font.pixelSize: Appearance.font.pixelSize.smaller
                    color: root.keyMessageIsError ? Appearance.colors.colError : Appearance.colors.colOnLayer0
                }
            }
        }
    }

    SgRow {
        label: "Reset every element"

        SgButton {
            icon: "restart_alt"
            label: "Reset all"
            onActivated: {
                for (const element of root.elements)
                    root.resetEntry(element.key);
            }
        }
    }
}
