# Corvantium implementation notes

## Session boundary

Corvantium uses the installed Hyprland executable with a dedicated Lua profile passed as `--config`. Its shell, settings, and helper scripts are installed under `~/.config/corvantium`; launcher symlinks are under `~/.local/bin`. No files are written to the standard Hyprland, Waybar, or Quickshell configuration roots. SDDM registration is a separate opt-in operation that writes `/usr/share/wayland-sessions/hyprland-corvantium.desktop` with the visible name **Hyprland Corvantium** and never changes the default session or touches Serpantinum's entry.

## Components

- `hyprland/main.lua`: compositor options, keybindings, and Corvantium shell startup.
- `shell/shell.qml`: the Quickshell `ShellRoot`. It hosts every surface, wires cross-surface state, and exposes the `corvantium` IPC target; surface logic lives in the modules below.
- `shell/Core/`: `Theme` (palette, type scale, spacing, glass recipes), `Motion` (durations, easing, reduced-motion switch), `Glyphs`, and `Fmt` tokens.
- `shell/bar/`: the top clusters (workspace constellation, island host, status cluster) as independent layer-shell surfaces.
- `shell/island/`: the expandable dynamic island, its expanded content, spectrum bars, and toast.
- `shell/panels/`: control centre, notification centre, application launcher, and the Settings sheet. Settings reads live compositor values, writes shell preferences to `settings.json`, and persists compositor changes to `hyprland/overrides.lua` through `scripts/corvantium-settings`; `hyprland/main.lua` merges that table over its defaults on every load, so `hyprctl reload` applies changes without logging out.
- `shell/overlay/`: spatial overview with live window cards, the auto-hiding dock, and the desktop background. `Desktop.qml` draws the wallpaper from `palette.json` and owns the right-click menu (wallpaper, settings, terminal); wallpapers are rendered by the shell, so `corvantium-system wallpaper-set` only records the image and refreshes the sampled accent.
- `shell/osd/`: volume and brightness HUD.
- `shell/components/`: shared primitives (`Surface`, `Interactive`, `Glyph`, `Fader`, `Switch`, `Meter`) plus the legacy clipboard chrome (`GlassCard`, `FluidPanel`, `SettingsSection`).
- `shell/services/weather.py`: opt-in city geocoding and Open-Meteo cache/fallback.
- `shell/services/lyrics.py`: LRCLIB exact metadata lookup, LRC parsing, local cache, and browser search URL.
- `shell/services/clipboard.py`: cliphist-backed history listing, secret/size filtering for capture, MIME-correct copy, pinned-copy storage, thumbnails, and paste via ydotool, wtype, or Hyprland's shortcut dispatcher. `scripts/corvantium-clipboard` is its CLI front end and `shell/ClipboardPanel.qml` (on `shell/components/GlassCard.qml`) is the Super+V panel. Capture runs as one supervisor plus two `wl-paste --watch` shims per session, started by `hyprland/main.lua`.
- `scripts/`: session/version guard, app detection, optional hardware controls, installer/uninstaller.

Quickshell's PipeWire API manages endpoints and streams. MPRIS player controls use the player capability flags. NetworkManager, BlueZ, and UPower status use Quickshell's built-in service modules where those daemons exist. Missing services leave explicit unavailable states.

## Validation

Run `python3 -m unittest discover -s tests -v`, `bash -n scripts/*.sh scripts/corvantium-*`, `python3 -m py_compile shell/services/*.py`, and `git diff --check`. Verify the compositor profile with `CORVANTIUM_CONFIG_CHECK=1 Hyprland --verify-config --config hyprland/main.lua`; the environment flag prevents shell autostart during verification. Run `bash scripts/verify-qmllint.sh` to lint every shell module and `shell.qml` against the installed Quickshell types. The installer is exercised only against a throwaway `XDG_CONFIG_HOME`; `scripts/install.sh --install` against the real configuration is not a development check.

Clipboard behaviour was exercised in the live session: text and PNG capture through the watcher, MIME-correct re-copy (byte-identical PNG), pin/discard, thumbnails, and panel open/close through the shell IPC. Keystroke injection into a real application could not be confirmed in the sandbox because synthesised keys do not reach application windows there; `ydotool` is the preferred backend and `wtype`/`hyprctl` are fallbacks.

In the current sandbox, the Hyprland config check passes. Python, shell syntax, and the service unit checks pass. The installed `qmllint` exits with status 255 without a diagnostic, and offscreen Quickshell parsing stops when it cannot load the `PanelWindow` backend. Starting a disposable Wayland compositor is blocked by the sandbox's socket restrictions, so full QML runtime behavior still needs validation in a separate test session. No install or active desktop session was started.

Hardware controls, playback behavior, external device selection, multiple physical monitors, and SDDM session switching require a real user session and are not mocked by the static checks. Weather is opt-in by city; the client uses [Open-Meteo](https://open-meteo.com/) and the shell provides an attribution link for its CC BY 4.0 data. Lyrics lookup uses [LRCLIB](https://lrclib.net/docs), observes a request gap and rate-limit responses, and caches results locally.
