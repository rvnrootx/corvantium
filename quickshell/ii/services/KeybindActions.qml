pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.modules.common

/**
 * Editable keybinds.
 *
 * Hyprland 0.57 reads its configuration from Lua and `hyprctl eval` runs Lua
 * inside the compositor, so a rebind is `hl.unbind(old)` followed by
 * `hl.bind(new, <the original Lua dispatcher>)`. The action is never
 * reimplemented — only the combination that triggers it changes — which keeps
 * descriptions, submaps and options intact.
 *
 * Overrides live in the shell config, so ~/.config/hypr is never edited. They
 * are re-applied on shell start and after every Hyprland config reload.
 */
Singleton {
    id: root

    readonly property var modBits: ({
        "SHIFT": 1,
        "CAPS": 2,
        "CTRL": 4,
        "ALT": 8,
        "MOD2": 16,
        "MOD3": 32,
        "SUPER": 64,
        "MOD5": 128
    })

    readonly property var actions: root.buildActions()

    property var overrides: ({}) // actionId -> combination
    property var applied: ({}) // what this session already sent to Hyprland
    property var activeBinds: []
    property string lastError: ""

    // ---------------------------------------------------------------- registry

    function buildActions() {
        const list = [];
        const add = (id, category, label, defaultCombo, lua, description, locked) => {
            list.push({
                id: id,
                category: category,
                label: label,
                defaultCombo: defaultCombo,
                lua: lua,
                description: description,
                locked: locked === true
            });
        };

        // Shell
        add("sidebarLeft", "Shell", "Notepad panel", "SUPER + A",
            'hl.dsp.global("quickshell:sidebarLeftToggle")', "Shell: Toggle left sidebar");
        add("askPanel", "Shell", "Brave Ask panel", "SUPER + O",
            'hl.dsp.global("quickshell:askToggle")', "Shell: Toggle Brave Ask panel");
        add("sidebarRight", "Shell", "Right sidebar", "SUPER + N",
            'hl.dsp.global("quickshell:sidebarRightToggle")', "Shell: Toggle right sidebar");
        add("overview", "Shell", "Overview", "SUPER + Tab",
            'hl.dsp.global("quickshell:overviewWorkspacesToggle")', "Shell: Toggle overview");
        add("cheatsheet", "Shell", "Keybind cheatsheet", "SUPER + Slash",
            'hl.dsp.global("quickshell:cheatsheetToggle")', "Shell: Toggle cheatsheet");
        add("clipboard", "Shell", "Clipboard history", "SUPER + V",
            'hl.dsp.global("quickshell:overviewClipboardToggle")', "Shell: Clipboard history");
        add("emoji", "Shell", "Emoji picker", "SUPER + Period",
            'hl.dsp.global("quickshell:overviewEmojiToggle")', "Shell: Emoji picker");
        add("osk", "Shell", "On-screen keyboard", "SUPER + K",
            'hl.dsp.global("quickshell:oskToggle")', "Shell: Toggle on-screen keyboard");
        add("mediaControls", "Shell", "Media controls", "SUPER + M",
            'hl.dsp.global("quickshell:mediaControlsToggle")', "Shell: Toggle media controls");
        add("overlay", "Shell", "Widget overlay", "SUPER + G",
            'hl.dsp.global("quickshell:overlayToggle")', "Shell: Toggle widget overlay");
        add("bar", "Shell", "Toggle bar", "SUPER + J",
            'hl.dsp.global("quickshell:barToggle")', "Shell: Toggle bar");
        add("wallpaper", "Shell", "Wallpaper picker", "CTRL + SUPER + T",
            'hl.dsp.global("quickshell:wallpaperSelectorToggle")', "Shell: Change wallpaper");
        add("lightDark", "Shell", "Light / dark mode", "CTRL + SUPER + SHIFT + D",
            'hl.dsp.global("quickshell:toggleLightDark")', "Shell: Toggle light/dark mode");
        add("restartShell", "Shell", "Restart shell", "CTRL + SUPER + R",
            'hl.dsp.exec_cmd("killall ydotool qs quickshell; qs -c $qsConfig &")', "Shell: Restart widgets");

        // Utilities
        add("snip", "Utilities", "Screen snip", "SUPER + SHIFT + S",
            'hl.dsp.global("quickshell:regionScreenshot")', "Utilities: Screen snip");
        add("lens", "Utilities", "Google Lens", "SUPER + SHIFT + A",
            'hl.dsp.global("quickshell:regionSearch")', "Utilities: Google Lens");
        add("ocr", "Utilities", "Character recognition", "SUPER + SHIFT + X",
            'hl.dsp.global("quickshell:regionOcr")', "Utilities: Character recognition >> clipboard");
        add("translate", "Utilities", "Translate screen", "SUPER + SHIFT + T",
            'hl.dsp.global("quickshell:screenTranslate")', "Utilities: Translate screen content");
        add("record", "Utilities", "Record region", "SUPER + SHIFT + R",
            'hl.dsp.global("quickshell:regionRecord")', "Utilities: Record region (no sound)", true);
        add("colorPicker", "Utilities", "Colour picker", "SUPER + SHIFT + C",
            'hl.dsp.exec_cmd("hyprpicker -a")', "Utilities: Pick color #RRGGBB >> clipboard");

        // Media
        add("playPause", "Media", "Play / pause", "SUPER + SHIFT + P",
            'hl.dsp.exec_cmd("playerctl play-pause")', "Media: Play/pause media", true);
        add("nextTrack", "Media", "Next track", "SUPER + SHIFT + N",
            'hl.dsp.exec_cmd("playerctl next")', "Media: Next track", true);
        add("previousTrack", "Media", "Previous track", "SUPER + SHIFT + B",
            'hl.dsp.exec_cmd("playerctl previous")', "Media: Previous track", true);
        add("mute", "Media", "Mute speakers", "SUPER + SHIFT + M",
            'hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_SINK@ toggle")', "Media: Toggle mute", true);
        add("micMute", "Media", "Mute microphone", "SUPER + ALT + M",
            'hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_SOURCE@ toggle")', "Media: Toggle mic", true);

        // Windows
        add("closeWindow", "Windows", "Close window", "SUPER + Q",
            "hl.dsp.window.close()", "Window: Close");
        add("fullscreen", "Windows", "Fullscreen", "SUPER + F",
            'hl.dsp.window.fullscreen({ mode = "fullscreen", action = "toggle" })', "Window: Fullscreen");
        add("maximize", "Windows", "Maximize", "SUPER + D",
            'hl.dsp.window.fullscreen({ mode = "maximized", action = "toggle" })', "Window: Maximize");
        add("floating", "Windows", "Float / tile", "SUPER + ALT + Space",
            'hl.dsp.window.float({ action = "toggle" })', "Window: Float/Tile");
        add("pin", "Windows", "Pin window", "SUPER + P",
            "hl.dsp.window.pin()", "Window: Pin");
        add("killWindow", "Windows", "Zap window", "SUPER + SHIFT + ALT + Q",
            'hl.dsp.exec_cmd("hyprctl kill")', "Window: Forcefully zap a window");
        add("focusLeft", "Windows", "Focus left", "SUPER + Left",
            'hl.dsp.focus({ direction = "l" })', "Window: Focus Left");
        add("focusRight", "Windows", "Focus right", "SUPER + Right",
            'hl.dsp.focus({ direction = "r" })', "Window: Focus Right");
        add("focusUp", "Windows", "Focus up", "SUPER + Up",
            'hl.dsp.focus({ direction = "u" })', "Window: Focus Up");
        add("focusDown", "Windows", "Focus down", "SUPER + Down",
            'hl.dsp.focus({ direction = "d" })', "Window: Focus Down");
        add("moveLeft", "Windows", "Move window left", "SUPER + SHIFT + Left",
            'hl.dsp.window.move({ direction = "l" })', "Window: Move Left");
        add("moveRight", "Windows", "Move window right", "SUPER + SHIFT + Right",
            'hl.dsp.window.move({ direction = "r" })', "Window: Move Right");
        add("moveUp", "Windows", "Move window up", "SUPER + SHIFT + Up",
            'hl.dsp.window.move({ direction = "u" })', "Window: Move Up");
        add("moveDown", "Windows", "Move window down", "SUPER + SHIFT + Down",
            'hl.dsp.window.move({ direction = "d" })', "Window: Move Down");

        // Workspaces
        add("scratchpad", "Workspaces", "Scratchpad", "SUPER + S",
            'hl.dsp.workspace.toggle_special("special")', "Workspace: Toggle scratchpad");
        add("sendToScratchpad", "Workspaces", "Send to scratchpad", "SUPER + ALT + S",
            'hl.dsp.window.move({ workspace = "special:special", follow = false })', "Window: Send to scratchpad");
        add("workspacePrev", "Workspaces", "Previous workspace", "CTRL + SUPER + Left",
            'hl.dsp.focus({ workspace = "r-1" })', "Workspace: Focus left");
        add("workspaceNext", "Workspaces", "Next workspace", "CTRL + SUPER + Right",
            'hl.dsp.focus({ workspace = "r+1" })', "Workspace: Focus right");

        for (let i = 1; i <= 10; ++i) {
            const digit = i % 10;
            add("workspace" + i, "Workspaces", "Go to workspace " + i, "SUPER + " + digit,
                'function() hl.dispatch(hl.dsp.focus({ workspace = workspace_in_group(' + digit + ') })) end',
                "Workspace: Focus " + i);
        }
        for (let i = 1; i <= 10; ++i) {
            const digit = i % 10;
            add("sendWorkspace" + i, "Workspaces", "Send to workspace " + i, "SUPER + ALT + " + digit,
                'function() hl.dispatch(hl.dsp.window.move({ workspace = workspace_in_group(' + digit + '), follow = false })) end',
                "Window: Send to workspace " + i);
        }

        // Apps
        add("terminal", "Apps", "Terminal", "SUPER + Return",
            "hl.dsp.exec_cmd(terminal)", "App: Terminal");
        add("fileManager", "Apps", "File manager", "SUPER + E",
            "hl.dsp.exec_cmd(fileManager)", "App: File manager");
        add("browser", "Apps", "Browser", "SUPER + W",
            "hl.dsp.exec_cmd(browser)", "App: Browser");
        add("codeEditor", "Apps", "Code editor", "SUPER + C",
            "hl.dsp.exec_cmd(codeEditor)", "App: Code editor");
        add("textEditor", "Apps", "Text editor", "SUPER + X",
            "hl.dsp.exec_cmd(textEditor)", "App: Text editor");
        add("settingsApp", "Apps", "Settings app", "SUPER + I",
            "hl.dsp.exec_cmd(settingsApp)", "App: Settings app");
        add("taskManager", "Apps", "Task manager", "CTRL + SHIFT + Escape",
            "hl.dsp.exec_cmd(taskManager)", "App: Task manager");

        // Session
        add("lock", "Session", "Lock screen", "SUPER + L",
            'hl.dsp.exec_cmd("loginctl lock-session")', "Session: Lock");
        add("sleep", "Session", "Suspend", "SUPER + SHIFT + L",
            'hl.dsp.exec_cmd("systemctl suspend || loginctl suspend")', "Session: Sleep", true);
        add("sessionMenu", "Session", "Session menu", "CTRL + ALT + Delete",
            'hl.dsp.global("quickshell:sessionToggle")', "Session: Toggle session menu");

        return list;
    }

    function actionById(id) {
        for (const action of root.actions) {
            if (action.id === id)
                return action;
        }
        return null;
    }

    // ------------------------------------------------------------ combinations

    function parseCombo(combo) {
        if (!combo)
            return null;
        const parts = String(combo).split("+").map(part => part.trim()).filter(part => part !== "");
        if (parts.length === 0)
            return null;
        const key = parts[parts.length - 1];
        let modmask = 0;
        const mods = [];
        for (let i = 0; i < parts.length - 1; ++i) {
            let name = parts[i].toUpperCase();
            if (name === "CONTROL")
                name = "CTRL";
            if (name === "LOGO" || name === "WIN" || name === "META")
                name = "SUPER";
            if (root.modBits[name] === undefined)
                return null;
            modmask |= root.modBits[name];
            if (!mods.includes(name))
                mods.push(name);
        }
        return { modmask: modmask, key: key, mods: mods };
    }

    function normalize(combo) {
        const parsed = root.parseCombo(combo);
        if (!parsed)
            return "";
        return parsed.mods.join("+") + "|" + parsed.key.toUpperCase();
    }

    function comboFromBind(bind) {
        const mods = [];
        for (const name in root.modBits) {
            if (bind.modmask & root.modBits[name])
                mods.push(name);
        }
        return mods.length === 0 ? String(bind.key) : mods.join(" + ") + " + " + bind.key;
    }

    function effectiveCombo(action) {
        const combo = root.overrides[action.id];
        return (combo && combo !== "") ? combo : action.defaultCombo;
    }

    /**
     * Returns "" when the combination is free, otherwise a human readable reason.
     * `staged` maps action ids to not-yet-applied combinations.
     */
    function findConflict(combo, actionId, staged) {
        const parsed = root.parseCombo(combo);
        if (!parsed)
            return "that is not a key combination";
        if (parsed.mods.length === 0 && !/^(xf86|print|f[0-9]+)/i.test(parsed.key))
            return "it needs Super, Ctrl or Alt, otherwise normal typing would trigger it";

        const action = root.actionById(actionId);
        const own = ({});
        if (action) {
            own[root.normalize(action.defaultCombo)] = true;
            own[root.normalize(root.effectiveCombo(action))] = true;
        }

        const released = ({});
        if (staged) {
            for (const id in staged) {
                if (id === actionId)
                    continue;
                const other = root.actionById(id);
                if (other)
                    released[root.normalize(root.effectiveCombo(other))] = true;
                if (root.normalize(staged[id]) === root.normalize(combo))
                    return "“" + (other ? other.label : id) + "” already uses it";
            }
        }

        for (const bind of root.activeBinds) {
            if (bind.modmask !== parsed.modmask)
                continue;
            if (String(bind.key).toUpperCase() !== parsed.key.toUpperCase())
                continue;
            const normalized = root.normalize(root.comboFromBind(bind));
            if (own[normalized] || released[normalized])
                continue;
            const label = (bind.description && bind.description !== "")
                ? bind.description
                : (bind.submap && bind.submap !== "" ? bind.submap + " submap" : "another keybind");
            return "“" + label + "” uses it already";
        }
        return "";
    }

    // -------------------------------------------------------------- persistence

    function readOverrides() {
        const map = ({});
        const stored = Config.options?.keybinds?.overrides ?? [];
        for (const entry of stored) {
            const separator = String(entry).indexOf("=");
            if (separator <= 0)
                continue;
            const id = String(entry).slice(0, separator).trim();
            const combo = String(entry).slice(separator + 1).trim();
            if (id !== "" && combo !== "")
                map[id] = combo;
        }
        return map;
    }

    function persist(map) {
        const list = [];
        for (const action of root.actions) {
            const combo = map[action.id];
            if (combo && combo !== action.defaultCombo)
                list.push(action.id + "=" + combo);
        }
        Config.options.keybinds.overrides = list;
    }

    function applyMap(map) {
        root.overrides = map;
        root.persist(map);
        root.applyCurrent(false);
    }

    // ---------------------------------------------------------------- Hyprland

    function luaString(value) {
        return "\"" + String(value).replace(/\\/g, "\\\\").replace(/"/g, "\\\"") + "\"";
    }

    function optionsFor(action) {
        let code = "{ description = " + root.luaString(action.description);
        if (action.locked)
            code += ", locked = true";
        return code + " }";
    }

    function bindCode(combo, action) {
        return "hl.bind(" + root.luaString(combo) + ", " + action.lua + ", " + root.optionsFor(action) + ")";
    }

    function applyCurrent(force) {
        const ids = ({});
        for (const id in root.applied)
            ids[id] = true;
        for (const id in root.overrides)
            ids[id] = true;

        const chunks = [];
        for (const id in ids) {
            const action = root.actionById(id);
            if (!action)
                continue;
            const previous = root.applied[id] ?? "";
            const next = root.overrides[id] ?? "";
            if (!force && previous === next)
                continue;
            chunks.push("hl.unbind(" + root.luaString(action.defaultCombo) + ")");
            if (previous !== "")
                chunks.push("hl.unbind(" + root.luaString(previous) + ")");
            const target = (next !== "" && next !== action.defaultCombo) ? next : action.defaultCombo;
            // Unbind the target too, so re-applying never stacks duplicates.
            if (target !== previous)
                chunks.push("hl.unbind(" + root.luaString(target) + ")");
            chunks.push(root.bindCode(target, action));
        }

        root.applied = root.overrides;
        if (chunks.length === 0)
            return;
        root.runLua(chunks.join(" "));
    }

    function runLua(code) {
        luaProcess.command = ["hyprctl", "eval", code];
        luaProcess.running = true;
    }

    function refreshBinds() {
        bindsProcess.running = true;
    }

    function resetAll() {
        root.applyMap(({}));
    }

    Process {
        id: luaProcess
        running: false
        onExited: (code, status) => {
            if (code !== 0) {
                root.lastError = "hyprctl eval exited with " + code;
                console.log("[KeybindActions] eval failed:", code);
            }
            root.refreshBinds();
        }
    }

    Process {
        id: bindsProcess
        running: false
        command: ["hyprctl", "binds", "-j"]

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.activeBinds = JSON.parse(text);
                } catch (e) {
                    console.log("[KeybindActions] Could not parse binds:", e);
                }
            }
        }
    }

    Connections {
        target: Hyprland

        function onRawEvent(event) {
            if (event.name !== "configreloaded")
                return;
            // A reload rebuilds every bind from the config, so overrides must go back on.
            root.overrides = root.readOverrides();
            root.applied = ({});
            root.applyCurrent(true);
            root.refreshBinds();
        }
    }

    Timer { // Hyprland needs a moment after login before it accepts eval
        interval: 1500
        running: Config.ready
        repeat: false
        onTriggered: {
            root.overrides = root.readOverrides();
            root.applied = root.overrides;
            root.applyCurrent(true);
            root.refreshBinds();
        }
    }
}
