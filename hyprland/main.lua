-- Corvantium session profile for Hyprland 0.55+. This file is always passed
-- explicitly; it never lives in or writes to ~/.config/hypr.
local home = os.getenv("HOME") or ""
local xdg = os.getenv("XDG_CONFIG_HOME") or (home .. "/.config")
local root = os.getenv("CORVANTIUM_CONFIG_HOME")
if not root then
    root = xdg .. "/corvantium"
end

local function quote(value)
    return "'" .. value:gsub("'", "'\\''") .. "'"
end

local function command(text)
    return hl.dsp.exec_cmd(text)
end

local qs_call = "qs --path " .. quote(root .. "/shell") .. " ipc call corvantium "

hl.env("XDG_SESSION_DESKTOP", "Corvantium")
hl.env("XDG_CURRENT_DESKTOP", "Hyprland")
hl.env("XDG_SESSION_TYPE", "wayland")

-- Runtime overrides written by the Corvantium settings app. The file is a
-- plain Lua chunk returning a table, so it stays dependency-free and survives
-- `hyprctl reload`. Missing or broken files simply fall back to the defaults.
local overrides = {}
do
    local chunk = loadfile(root .. "/hyprland/overrides.lua")
    if chunk then
        local ok, value = pcall(chunk)
        if ok and type(value) == "table" then
            overrides = value
        end
    end
end

local function merge(base, extra)
    if type(extra) ~= "table" then
        return base
    end
    for key, value in pairs(extra) do
        if type(value) == "table" and type(base[key]) == "table" then
            merge(base[key], value)
        else
            base[key] = value
        end
    end
    return base
end

local general = {
    gaps_in = 6,
    gaps_out = 10,
    border_size = 2,
    -- Dragging a window edge resizes it; the SUPER + right-drag bind below is
    -- the keyboard-free alternative.
    resize_on_border = true,
    extend_border_grab_area = 15,
    ["col.active_border"] = "rgba(ff7a4ddd)",
    ["col.inactive_border"] = "rgba(232d3aaa)",
    layout = "dwindle",
}
local decoration = {
    rounding = 12,
    active_opacity = 1.0,
    inactive_opacity = 0.94,
    shadow = { enabled = true, range = 22, render_power = 3, color = "rgba(04050acc)" },
    blur = {
        enabled = true,
        size = 6,
        passes = 3,
        vibrancy = 0.1,
        new_optimizations = true,
        ignore_opacity = true,
        xray = true,
    },
}
local input = {
    kb_layout = os.getenv("CORVANTIUM_KB_LAYOUT") or "us",
    follow_mouse = 1,
    sensitivity = 0,
}
local binds = { workspace_back_and_forth = true, allow_workspace_cycles = true }
local dwindle = { preserve_split = true }
local misc = {
    disable_hyprland_logo = true,
    disable_splash_rendering = true,
}

merge(general, overrides.general)
merge(decoration, overrides.decoration)
merge(input, overrides.input)
merge(binds, overrides.binds)
merge(dwindle, overrides.dwindle)
merge(misc, overrides.misc)

hl.config({
    general = general,
    decoration = decoration,
    -- Keep legacy XWayland surfaces crisp on this 1.5x display. This is scoped
    -- to Corvantium; the user's primary Hyprland profile is not modified.
    xwayland = { force_zero_scaling = true },
    animations = { enabled = true },
    dwindle = dwindle,
    misc = misc,
    input = input,
    binds = binds,
})

-- Motion language: decelerating, short, and identical to the shell's token set.
hl.curve("corvantiumOut", { type = "bezier", points = { { 0.16, 1 }, { 0.3, 1 } } })
hl.curve("corvantiumSnap", { type = "bezier", points = { { 0.32, 1 }, { 0.46, 1 } } })

hl.animation({ leaf = "windows", enabled = true, speed = 4.4, bezier = "corvantiumOut" })
hl.animation({ leaf = "windowsIn", enabled = true, speed = 3.6, bezier = "corvantiumOut", style = "popin 92%" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 2.4, bezier = "corvantiumSnap", style = "popin 92%" })
hl.animation({ leaf = "windowsMove", enabled = true, speed = 4.2, bezier = "corvantiumOut" })
hl.animation({ leaf = "fadeIn", enabled = true, speed = 2.8, bezier = "corvantiumOut" })
hl.animation({ leaf = "fadeOut", enabled = true, speed = 2.0, bezier = "corvantiumSnap" })
hl.animation({ leaf = "layers", enabled = true, speed = 3.4, bezier = "corvantiumOut" })
hl.animation({ leaf = "layersIn", enabled = true, speed = 3.0, bezier = "corvantiumOut", style = "fade" })
hl.animation({ leaf = "layersOut", enabled = true, speed = 2.0, bezier = "corvantiumSnap", style = "fade" })
hl.animation({ leaf = "fadeLayersIn", enabled = true, speed = 2.6, bezier = "corvantiumOut" })
hl.animation({ leaf = "fadeLayersOut", enabled = true, speed = 1.8, bezier = "corvantiumSnap" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 3.2, bezier = "corvantiumOut", style = "slidefade 18%" })
hl.animation({ leaf = "specialWorkspace", enabled = true, speed = 3.2, bezier = "corvantiumOut", style = "slidefadevert 14%" })
hl.animation({ leaf = "border", enabled = true, speed = 6, bezier = "corvantiumOut" })
hl.animation({ leaf = "borderangle", enabled = false })

-- The shell draws its own glass; Hyprland only blurs what is behind it. Layer
-- animations stay off because each surface animates itself in QML.
for _, namespace in ipairs({
    "corvantium:island",
    "corvantium:bar",
    "corvantium:bar-reserve",
    "corvantium:dock",
    "corvantium:control",
    "corvantium:notifications",
    "corvantium:launcher",
    "corvantium:toast",
    "corvantium:osd",
    "corvantium:clipboard",
    "corvantium:settings",
    "corvantium:notepad",
}) do
    hl.layer_rule({
        match = { namespace = namespace },
        blur = true,
        blur_popups = true,
        ignore_alpha = 0.32,
        no_anim = true,
    })
end

-- Full-screen surfaces own their own backdrop; blurring behind them costs frames
-- and adds nothing.
hl.layer_rule({
    match = { namespace = "corvantium:overview" },
    no_anim = true,
})

-- System settings apps and dialogs open as a centred floating sheet. Tiled at
-- full size they are unreadable on this display and fight the compositor's
-- gaps; a fixed size also makes them cheap to blur.
for _, class in ipairs({
    "gnome-control-center",
    "systemsettings",
    "blueman-manager",
    "pavucontrol",
    "nm-connection-editor",
    "kdeconnect-app",
}) do
    hl.window_rule({
        match = { class = class },
        float = true,
        size = { 980, 680 },
        center = true,
        persistent_size = true,
    })
end
hl.window_rule({ match = { modal = true }, float = true, center = true })

-- Brave Ask appears as a left side panel. The Qt window itself is frameless
-- and sets its own size against the left edge; Hyprland keeps it floating and
-- on every workspace so it reads as part of the shell rather than a browser.
hl.window_rule({
    match = { title = "Corvantium Ask" },
    float = true,
    pin = true,
    border_size = 0,
    no_shadow = true,
    no_blur = true,
})

-- Start the shell. Config verification skips autostart so the check does not
-- launch a UI.
if os.getenv("CORVANTIUM_CONFIG_CHECK") ~= "1" then
    hl.on("hyprland.start", function()
        hl.exec_cmd("qs --no-duplicate --path " .. quote(root .. "/shell"))
        -- Session-scoped clipboard capture: one supervisor, two wl-paste watchers.
        hl.exec_cmd(quote(root .. "/scripts/corvantium-clipboard")
            .. " watch >/dev/null 2>&1 &")
        -- Optional colour-temperature support for the Control Centre's night light.
        hl.exec_cmd("command -v hyprsunset >/dev/null 2>&1 && hyprsunset >/dev/null 2>&1 &")
    end)
end

-- Surface entry points
hl.bind("SUPER + SUPER_L", command(qs_call .. "toggleLauncher"), {
    release = true,
    description = "Corvantium: application launcher",
})
hl.bind("SUPER + SPACE", command(qs_call .. "toggleLauncher"), {
    description = "Corvantium: application launcher",
})
hl.bind("SUPER + TAB", command(qs_call .. "toggleOverview"), {
    description = "Corvantium: workspace overview",
})
hl.bind("SUPER + G", command(qs_call .. "toggleControl"), {
    description = "Corvantium: control centre",
})
hl.bind("SUPER + COMMA", command(qs_call .. "toggleSettings"), {
    description = "Corvantium: settings",
})
hl.bind("SUPER + N", command(qs_call .. "toggleNotifications"), {
    description = "Corvantium: notification centre",
})
hl.bind("SUPER + M", command(qs_call .. "toggleIsland"), {
    description = "Corvantium: expand the dynamic island",
})
hl.bind("SUPER + J", command(qs_call .. "toggleBar"), {
    description = "Corvantium: show or hide the top clusters",
})
hl.bind("SUPER + A", command(qs_call .. "toggleNotepad"), {
    description = "Corvantium: notepad sidebar",
})
hl.bind("SUPER + O", command(qs_call .. "toggleAsk"), {
    description = "Corvantium: Brave Ask panel",
})
hl.bind("SUPER + ESCAPE", command(qs_call .. "closeAll"), {
    description = "Corvantium: dismiss any open surface",
})
hl.bind("SUPER + V", command(qs_call .. "toggleClipboard"), {
    description = "Corvantium: clipboard history",
})
hl.bind("SUPER + SLASH", command(root .. "/scripts/corvantium-launch keybinds"), {
    description = "Corvantium: show keybindings",
})

-- Capture and utilities
hl.bind("SUPER + SHIFT + A", command(root .. "/scripts/corvantium-launch screen-search"), {
    description = "Corvantium: select a screen region and search it",
})
hl.bind("SUPER + SHIFT + X", command(root .. "/scripts/corvantium-launch screen-ocr"), {
    description = "Corvantium: copy text from a selected screen region",
})
hl.bind("SUPER + SHIFT + G", command(root .. "/scripts/corvantium-launch music-identify"), {
    description = "Corvantium: recognize music playing on this device",
})
hl.bind("SUPER + SHIFT + S", command(root .. "/scripts/corvantium-launch screen-screenshot"), {
    description = "Corvantium: capture a selected screen region",
})
hl.bind("SUPER + SHIFT + W", command(root .. "/scripts/corvantium-launch wallpaper"), {
    description = "Corvantium: choose a wallpaper",
})
hl.bind("Print", command(root .. "/scripts/corvantium-launch screenshot"), {
    description = "Corvantium: open the screenshot tool",
})

-- Workspaces
for n = 1, 9 do
    hl.bind("SUPER + " .. n, hl.dsp.focus({ workspace = tostring(n) }), {
        description = "Corvantium: switch to workspace " .. n,
    })
    hl.bind("SUPER + SHIFT + " .. n, hl.dsp.window.move({ workspace = tostring(n), follow = false }), {
        description = "Corvantium: move window to workspace " .. n,
    })
end
hl.bind("SUPER + 0", hl.dsp.focus({ workspace = "10" }), { description = "Corvantium: switch to workspace 10" })
hl.bind("SUPER + SHIFT + 0", hl.dsp.window.move({ workspace = "10", follow = false }), { description = "Corvantium: move window to workspace 10" })
for key, direction in pairs({ LEFT = "l", RIGHT = "r", UP = "u", DOWN = "d" }) do
    hl.bind("SUPER + " .. key, hl.dsp.focus({ direction = direction }), { description = "Corvantium: focus window " .. direction })
    hl.bind("SUPER + SHIFT + " .. key, hl.dsp.window.move({ direction = direction }), { description = "Corvantium: move window " .. direction })
end
hl.bind("SUPER + CTRL + LEFT", hl.dsp.focus({ workspace = "r-1" }), { description = "Corvantium: previous workspace" })
hl.bind("SUPER + CTRL + RIGHT", hl.dsp.focus({ workspace = "r+1" }), { description = "Corvantium: next workspace" })

-- Windows and applications
hl.bind("SUPER + E", command(root .. "/scripts/corvantium-launch files"), { description = "Corvantium: file manager" })
hl.bind("SUPER + Q", hl.dsp.window.close(), { description = "Corvantium: close focused window" })
-- Move and resize by dragging. Mouse binds behave like normal binds and need
-- the mouse flag; the resize grab area is widened in `general` above.
hl.bind("SUPER + mouse:272", hl.dsp.window.drag(), { mouse = true, description = "Corvantium: move window" })
hl.bind("SUPER + mouse:273", hl.dsp.window.resize(), { mouse = true, description = "Corvantium: resize window" })
hl.bind("SUPER + D", hl.dsp.window.fullscreen({ mode = "maximized", action = "toggle" }), { description = "Corvantium: toggle maximize" })
hl.bind("SUPER + ALT + SPACE", hl.dsp.window.float({ action = "toggle" }), { description = "Corvantium: toggle floating" })
hl.bind("SUPER + F", hl.dsp.window.fullscreen({ action = "toggle" }), { description = "Corvantium: toggle fullscreen" })
hl.bind("SUPER + P", hl.dsp.window.pin(), { description = "Corvantium: pin focused window" })
hl.bind("SUPER + S", hl.dsp.workspace.toggle_special(""), { description = "Corvantium: toggle scratch workspace" })
hl.bind("SUPER + RETURN", command(root .. "/scripts/corvantium-launch terminal"), { description = "Corvantium: terminal" })
hl.bind("SUPER + W", command(root .. "/scripts/corvantium-launch browser"), { description = "Corvantium: browser" })
hl.bind("SUPER + SHIFT + M", command("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"), { description = "Corvantium: toggle audio mute" })
hl.bind("SUPER + SHIFT + L", command("loginctl suspend"), { description = "Corvantium: suspend system" })
hl.bind("SUPER + L", command("loginctl lock-session"), { description = "Corvantium: lock session" })
hl.bind("SUPER + SHIFT + B", command("playerctl previous"), { description = "Corvantium: previous track" })
hl.bind("SUPER + SHIFT + N", command("playerctl next"), { description = "Corvantium: next track" })
hl.bind("SUPER + SHIFT + P", command("playerctl play-pause"), { description = "Corvantium: toggle playback" })
hl.bind("CTRL + ALT + DELETE", command(root .. "/scripts/corvantium-launch logout"), {
    description = "Corvantium: log out to the session selector",
})

-- Hardware keys
hl.bind("XF86AudioRaiseVolume", command("wpctl set-volume -l 1.5 @DEFAULT_AUDIO_SINK@ 5%+"), { repeating = true })
hl.bind("XF86AudioLowerVolume", command("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"), { repeating = true })
hl.bind("XF86AudioMute", command("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"))
hl.bind("XF86AudioMicMute", command("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"))
hl.bind("XF86AudioPlay", command("playerctl play-pause"))
hl.bind("XF86AudioNext", command("playerctl next"))
hl.bind("XF86AudioPrev", command("playerctl previous"))
hl.bind("XF86MonBrightnessUp", command(root .. "/scripts/corvantium-hardware brightness-up"), { repeating = true })
hl.bind("XF86MonBrightnessDown", command(root .. "/scripts/corvantium-hardware brightness-down"), { repeating = true })
hl.bind("SUPER + SHIFT + C", command(root .. "/scripts/corvantium-hardware camera-toggle"), {
    description = "Corvantium: toggle supported V4L2 privacy control",
})
