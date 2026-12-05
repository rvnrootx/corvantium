import QtQuick
import QtQuick.Layouts
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions
import qs.services

// Key mapping, laid out like a game's bind screen: one line per action, a
// bracketed combination you click and then type over. Edits are staged, so a
// combination that is already taken can be seen and fixed before anything is
// written to the compositor.
SgPage {
    id: root
    title: "Keybinds"
    subtitle: "Click a combination, press the new keys, then apply. Anything already in use is refused until you pick something free."

    focus: true
    property var staged: ({}) // actionId -> combination, not applied yet
    property string selectedAction: ""
    property string capturing: ""
    property string message: ""
    property bool messageIsError: false

    readonly property var categories: {
        const seen = [];
        for (const action of KeybindActions.actions) {
            if (!seen.includes(action.category))
                seen.push(action.category);
        }
        return seen;
    }

    function actionsIn(category) {
        return KeybindActions.actions.filter(action => action.category === category);
    }

    function combinationFor(action) {
        const pending = root.staged[action.id];
        if (pending !== undefined)
            return pending;
        return KeybindActions.effectiveCombo(action);
    }

    function problemFor(action) {
        if (root.staged[action.id] === undefined)
            return "";
        return KeybindActions.findConflict(root.combinationFor(action), action.id, root.staged);
    }

    readonly property int pendingCount: Object.keys(root.staged).length
    readonly property int brokenCount: {
        let count = 0;
        for (const action of KeybindActions.actions) {
            if (root.problemFor(action) !== "")
                count += 1;
        }
        return count;
    }
    readonly property bool canApply: root.pendingCount > 0 && root.brokenCount === 0 && root.capturing === ""

    onVisibleChanged: {
        if (visible)
            KeybindActions.refreshBinds();
    }

    Component.onCompleted: KeybindActions.refreshBinds()

    function setMessage(text, isError) {
        root.message = text;
        root.messageIsError = isError === true;
    }

    function stage(action, combo) {
        const next = ({});
        for (const id in root.staged)
            next[id] = root.staged[id];
        if (combo === KeybindActions.effectiveCombo(action))
            delete next[action.id];
        else
            next[action.id] = combo;
        root.staged = next;
    }

    function beginCapture(actionId) {
        root.selectedAction = actionId;
        root.capturing = actionId;
        const action = KeybindActions.actionById(actionId);
        root.setMessage("Press the new combination for “" + (action ? action.label : actionId) + "”. Esc cancels, Backspace restores the default.", false);
        root.forceActiveFocus();
    }

    function applyChanges() {
        if (!root.canApply)
            return;
        const map = ({});
        for (const id in KeybindActions.overrides)
            map[id] = KeybindActions.overrides[id];
        for (const id in root.staged) {
            const action = KeybindActions.actionById(id);
            if (!action)
                continue;
            if (root.staged[id] === action.defaultCombo)
                delete map[id];
            else
                map[id] = root.staged[id];
        }
        KeybindActions.applyMap(map);
        root.staged = ({});
        root.setMessage("Applied. The new combinations work right away and come back after every login.", false);
    }

    function revertChanges() {
        root.staged = ({});
        root.capturing = "";
        root.setMessage("", false);
    }

    function resetAll() {
        root.staged = ({});
        root.capturing = "";
        KeybindActions.resetAll();
        root.setMessage("Every keybind is back to its Corvantium default.", false);
    }

    // --------------------------------------------------------------- key names

    function keyName(key) {
        if (key >= 0x41 && key <= 0x5a)
            return String.fromCharCode(key);
        if (key >= 0x30 && key <= 0x39)
            return String.fromCharCode(key);
        if (key >= 0x01000030 && key <= 0x01000052)
            return "F" + (key - 0x01000030 + 1);
        const names = ({
            0x20: "Space",
            0x01000004: "Return",
            0x01000005: "Return",
            0x01000000: "Escape",
            0x01000001: "Tab",
            0x01000003: "Backspace",
            0x01000007: "Delete",
            0x01000006: "Insert",
            0x01000010: "Home",
            0x01000011: "End",
            0x01000016: "Page_Up",
            0x01000017: "Page_Down",
            0x01000012: "Left",
            0x01000013: "Up",
            0x01000014: "Right",
            0x01000015: "Down",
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

    function isModifierKey(key) {
        return [Qt.Key_Shift, Qt.Key_Control, Qt.Key_Alt, Qt.Key_Meta, Qt.Key_CapsLock,
                Qt.Key_NumLock, Qt.Key_ScrollLock, 0x01000053, 0x01000054].includes(key);
    }

    function handleKey(event) {
        if (root.capturing === "")
            return;
        const action = KeybindActions.actionById(root.capturing);
        if (!action) {
            root.capturing = "";
            return;
        }

        if (event.key === Qt.Key_Escape) {
            root.capturing = "";
            root.setMessage("Cancelled.", false);
            return;
        }

        if (event.key === Qt.Key_Backspace || event.key === Qt.Key_Delete) {
            root.stage(action, action.defaultCombo);
            root.capturing = "";
            root.setMessage(action.label + " is back to “" + action.defaultCombo + "”.", false);
            return;
        }

        if (root.isModifierKey(event.key))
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
            root.setMessage("That key can't be bound. Try a letter, number, F-key or arrow.", true);
            return;
        }

        const combo = mods.concat([name]).join(" + ");
        const problem = KeybindActions.findConflict(combo, action.id, root.staged);
        if (problem !== "") {
            root.setMessage("“" + combo + "” can't be used: " + problem + ". Pick a different combination.", true);
            return;
        }

        root.stage(action, combo);
        root.capturing = "";
        root.setMessage(action.label + " → " + combo + ". Press Apply to enable it.", false);
    }

    Keys.onPressed: event => {
        if (root.capturing === "" || event.isAutoRepeat)
            return;
        root.handleKey(event);
        event.accepted = true;
    }

    // ------------------------------------------------------------------ header

    SgCard {
        title: "Changes"
        hint: root.pendingCount > 0 ? root.pendingCount + " pending" : "nothing staged"

        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: 4
            Layout.bottomMargin: 2
            spacing: 8

            SgButton {
                icon: "check"
                label: "Apply"
                opacity: root.canApply ? 1 : 0.4
                onActivated: root.applyChanges()
            }
            SgButton {
                icon: "undo"
                label: "Revert"
                opacity: root.pendingCount > 0 ? 1 : 0.4
                onActivated: root.revertChanges()
            }
            SgButton {
                icon: "restart_alt"
                label: "Reset all"
                onActivated: root.resetAll()
            }

            Item { Layout.fillWidth: true }

            StyledText {
                visible: root.brokenCount > 0
                text: root.brokenCount + " conflict" + (root.brokenCount === 1 ? "" : "s")
                font.pixelSize: Appearance.font.pixelSize.smallest
                font.family: Appearance.font.family.monospace
                color: Appearance.colors.colError
            }
        }

        Rectangle {
            Layout.fillWidth: true
            visible: root.message !== ""
            implicitHeight: messageRow.implicitHeight + 16
            radius: 6
            color: ColorUtils.applyAlpha(root.messageIsError ? Appearance.colors.colError : Appearance.colors.colPrimary, 0.12)
            border.width: 1
            border.color: ColorUtils.applyAlpha(root.messageIsError ? Appearance.colors.colError : Appearance.colors.colPrimary, 0.4)

            RowLayout {
                id: messageRow
                anchors {
                    left: parent.left
                    right: parent.right
                    top: parent.top
                    margins: 8
                }
                spacing: 8

                MaterialSymbol {
                    Layout.alignment: Qt.AlignVCenter
                    text: root.messageIsError ? "error" : "info"
                    iconSize: 16
                    color: root.messageIsError ? Appearance.colors.colError : Appearance.colors.colPrimary
                }
                StyledText {
                    Layout.fillWidth: true
                    text: root.message
                    wrapMode: Text.WordWrap
                    font.pixelSize: Appearance.font.pixelSize.smaller
                    color: root.messageIsError ? Appearance.colors.colError : Appearance.colors.colOnLayer0
                }
            }
        }
    }

    // ---------------------------------------------------------------- sections

    Repeater {
        model: root.categories

        SgCard {
            required property string modelData

            title: modelData
            hint: root.actionsIn(modelData).length + " actions"

            ColumnLayout {
                Layout.fillWidth: true
                Layout.topMargin: 2
                spacing: 2

                Repeater {
                    model: root.actionsIn(modelData)

                    MappingRow {
                        action: modelData
                        rowIndex: index
                    }
                }
            }
        }
    }

    StyledText {
        Layout.fillWidth: true
        Layout.topMargin: 4
        text: "Combinations are stored in the shell config and re-applied at login and after every Hyprland reload. Your ~/.config/hypr files are never rewritten."
        wrapMode: Text.WordWrap
        font.pixelSize: Appearance.font.pixelSize.smallest
        color: Appearance.colors.colSubtext
    }

    // -------------------------------------------------------------- components

    component MappingRow: Rectangle {
        id: row
        property var action
        property int rowIndex: 0

        readonly property bool active: root.selectedAction === row.action?.id
        readonly property bool capturing: root.capturing === row.action?.id
        readonly property bool modified: root.staged[row.action?.id] !== undefined
        readonly property string problem: root.problemFor(row.action)

        Layout.fillWidth: true
        implicitHeight: 34
        radius: 5
        color: row.problem !== ""
            ? ColorUtils.applyAlpha(Appearance.colors.colError, 0.10)
            : (row.active
                ? ColorUtils.applyAlpha(Appearance.colors.colPrimary, 0.13)
                : (row.rowIndex % 2 === 0 ? ColorUtils.applyAlpha(Appearance.colors.colOnLayer0, 0.035) : "transparent"))
        border.width: (row.problem !== "" || row.active) ? 1 : 0
        border.color: row.problem !== "" ? Appearance.colors.colError : Appearance.colors.colPrimary

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: root.selectedAction = row.action.id
        }

        RowLayout {
            anchors {
                fill: parent
                leftMargin: 9
                rightMargin: 5
            }
            spacing: 8

            MaterialSymbol {
                visible: row.active
                Layout.alignment: Qt.AlignVCenter
                text: "chevron_right"
                iconSize: 14
                color: Appearance.colors.colPrimary
            }

            StyledText {
                Layout.fillWidth: true
                Layout.leftMargin: row.active ? 0 : 14
                text: row.action?.label ?? ""
                font.pixelSize: Appearance.font.pixelSize.small
                color: Appearance.colors.colOnLayer0
                elide: Text.ElideRight
            }

            Rectangle { // The combination itself
                id: keyCell
                Layout.alignment: Qt.AlignVCenter
                implicitWidth: 168
                implicitHeight: 24
                radius: 4
                color: row.capturing
                    ? ColorUtils.applyAlpha(Appearance.colors.colPrimary, 0.18)
                    : ColorUtils.applyAlpha(Appearance.colors.colOnLayer0, 0.06)
                border.width: 1
                border.color: row.problem !== ""
                    ? Appearance.colors.colError
                    : (row.capturing || row.modified ? Appearance.colors.colPrimary : ColorUtils.applyAlpha(Appearance.colors.colOnLayer0, 0.12))

                StyledText {
                    anchors.centerIn: parent
                    text: row.capturing
                        ? "[ PRESS A KEY ]"
                        : "[ " + root.combinationFor(row.action) + " ]"
                    font.pixelSize: Appearance.font.pixelSize.smallest
                    font.family: Appearance.font.family.monospace
                    color: row.capturing ? Appearance.colors.colPrimary
                        : (row.modified ? Appearance.colors.colPrimary : Appearance.colors.colOnLayer0)
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.beginCapture(row.action.id)
                }
            }

            Item { // Put one action back to its default
                implicitWidth: 22
                implicitHeight: 22
                opacity: (row.modified || root.combinationFor(row.action) !== row.action?.defaultCombo) ? 1 : 0

                MaterialSymbol {
                    anchors.centerIn: parent
                    text: "restart_alt"
                    iconSize: 15
                    color: resetHover.hovered ? Appearance.colors.colPrimary : Appearance.colors.colSubtext
                }
                HoverHandler {
                    id: resetHover
                    cursorShape: Qt.PointingHandCursor
                }
                MouseArea {
                    anchors.fill: parent
                    enabled: parent.opacity > 0
                    onClicked: {
                        root.stage(row.action, row.action.defaultCombo);
                        root.setMessage(row.action.label + " is back to “" + row.action.defaultCombo + "”.", false);
                    }
                }
            }
        }
    }
}
