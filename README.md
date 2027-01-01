# Corvantium

**A signal-led restyle of end-4's Hyprland desktop.**

Corvantium is a full Hyprland session: the illogical-impulse Quickshell shell from
[end-4's dots-hyprland](https://github.com/end-4/dots-hyprland), restyled in dark
glass, plus a matching Hyprland config, a settings app and a one-command
installer.

The bar is a dark glass strip. A dynamic island sits in the middle, a live
CPU/RAM/FPS readout on the left, and workspaces, clock, battery, tray and status
icons around it. Panels open under the bar, the control centre collects Wi-Fi,
Bluetooth, sound, night light and power in one place, and the settings app moves
and resizes every bar element.

Night light uses Hyprland's own `hyprsunset` backend, so the warmth is a real
colour temperature and not an overlay.

## Preview

![Corvantium bar over a wallpaper](docs/images/corvantium-desktop.png)

The bar in motion: the island, the control centre, the recorder, the volume
mixer and the resource monitor.

![Bar and panels in motion](docs/images/corvantium-demo.gif)

Every part of the bar moves. The settings app sets the position and the size of
each element, and the right side has its own order.

![Placement page in the settings app](docs/images/corvantium-settings-placement.png)

## Built on end-4's dots-hyprland

Corvantium is a fork in spirit, not a rewrite. What comes from end-4:

- `quickshell/ii/` — the illogical-impulse shell. Every module (bar, island,
  sidebars, overview, lock screen, panels, services) started as end-4's code.
- `hypr/` — the Hyprland config in Lua, with the same file layout and the same
  `custom/` folder for your own changes.

What Corvantium changes:

- The look: dark glass instead of the light Material palette, Iosevka Nerd Font
  and Noto Sans, a tighter bar, the island, and the wallpaper tint.
- A settings app (`Super+I`) with an Appearance, Bar, Island, Wallpaper, Clock,
  Placement, Keybinds, Privacy, Hyprland and About page.
- A session launcher that starts Hyprland through `start-hyprland` when it is
  installed, so Hyprland 0.57 and later print no "strongly discouraged" warning.
- A Corvantium login entry, so this session sits next to the other desktops.
- A package bootstrap, a file installer with backups and an uninstall.
- Small fixes, such as the clipboard history guard that reads
  `~/.cache/cliphist/db` instead of the shell's own cache folder.

Upstream links: [end-4/dots-hyprland](https://github.com/end-4/dots-hyprland) and
[illogical-impulse](https://ii.clsty.link).

## What is in the repository

| Path | Installs to |
| --- | --- |
| `hypr/` | `~/.config/hypr` (the live Hyprland config, `hyprland.lua` is the entry) |
| `quickshell/` | `~/.config/quickshell` (the shell lives in `ii/`) |
| `scripts/corvantium-*`, `scripts/dots-corvantium-session` | `~/.config/corvantium/scripts` |
| `launcher/fuzzel.ini`, `launcher/clipboard.ini` | `~/.config/corvantium/launcher` |
| `hyprland/main.lua`, `hyprland/overrides.lua` | `~/.config/corvantium/hyprland` (first shell, not started) |
| `defaults/illogical-impulse-config.json` | `~/.config/illogical-impulse/config.json` (only when missing) |
| — | `~/.local/bin/{corvantium-session,dots-corvantium-session,corvantium-launch,corvantium-hardware,corvantium-clipboard,corvantium-logout}` (symlinks) |
| `session/corvantium.desktop` | only with `--register-session` |

`legacy/shell/` is the first Corvantium shell. Nothing installs or starts it.
`docs/` holds the pictures. `tests/` holds the service tests.

## Dependencies

Corvantium needs Hyprland 0.55 or newer (the config is Lua), Quickshell 0.3 or
newer, Python 3, PipeWire with WirePlumber, NetworkManager, BlueZ and UPower.
The Quickshell build must include the PipeWire, MPRIS, Bluetooth and UPower
modules.

The fonts and the icon theme are in the required list below: Iosevka Nerd Font,
Noto Sans and the Papirus icon theme. Without them the bar shows empty boxes.

On Arch, these packages are required (the desktop does not start without them):

    sudo pacman -S hyprland quickshell python git pipewire wireplumber \
        networkmanager bluez bluez-utils upower libnotify \
        ttf-iosevka-nerd noto-fonts papirus-icon-theme cliphist wl-clipboard

These are optional (a missing one only hides a feature):

    sudo pacman -S cava playerctl fuzzel grim slurp brightnessctl \
        hyprsunset power-profiles-daemon

Do not install `power-profiles-daemon` if TLP is installed: the two change the
same settings and fight each other. Any one power backend is enough:
`powerprofilesctl`, TLP or `cpupower`.

| Feature | Package |
| --- | --- |
| Night light | `hyprsunset` |
| Clipboard history (`Super+V`) | `cliphist`, `wl-clipboard` |
| Power profiles | `power-profiles-daemon` or `tlp` |
| Island waveform, media keys | `cava`, `playerctl` |
| Application search | `fuzzel` |
| Volume, brightness, notifications | `wireplumber` (`wpctl`), `brightnessctl`, `libnotify` |
| Screenshots, colour picker, OCR | `grim`, `slurp`, `hyprpicker`, `tesseract` |

Without `hyprsunset` the control-centre night-light tile hides itself. Without
`cliphist` or `wl-clipboard` the clipboard list stays empty. Without a power
backend the power profile switch does nothing.

`ttf-iosevka-nerd`, `hyprsunset`, `power-profiles-daemon` and `cliphist` are in
the Arch extra repository. If `pacman` cannot find one, it is in the AUR.
Package names differ on other distributions: use the project names in the
tables above. `scripts/install.sh` never runs a package manager;
`scripts/bootstrap.sh` is the only script that runs `pacman`.

## Install

On Arch Linux, this one line clones the repository to `~/corvantium` and runs
the installer:

    git clone https://github.com/rvnrootx/corvantium.git ~/corvantium && ~/corvantium/scripts/bootstrap.sh

The installer shows the package list, asks once for the packages and the
files, and offers the login step. The steps below do the same install in parts.

### 1. Get the files

    git clone https://github.com/rvnrootx/corvantium.git corvantium
    cd corvantium

### 2. Install the packages, fonts and files

    ./scripts/bootstrap.sh

On Arch Linux this command shows the package list and the download size, and
asks once. It installs the packages with `pacman -S --needed`, so a second run
adds nothing twice. Then it installs the Corvantium files. Last, it offers the
login step below.

A missing required tool stops the script and names it. A missing optional tool
only prints a warning. To see every step and change nothing:

    ./scripts/bootstrap.sh --dry-run

On Debian, Fedora or any other distribution it stops before it changes
anything, prints the package names, and tells you to use the manual steps.

### 3. Register the login session (one sudo command)

`bootstrap.sh` offers this step. If you said no, run it now:

    ./scripts/install.sh --install --register-session

This writes `/usr/share/wayland-sessions/hyprland-corvantium.desktop` with
`Exec=<your home>/.local/bin/dots-corvantium-session`. It keeps the path of the
clone out of the entry, so you can move the clone later. It never changes the
default session.

### 4. Log out and pick the session

Log out, then choose **Hyprland Corvantium** at the login screen. The bar starts
with the Corvantium look. If the entry is not there:

    ls /usr/share/wayland-sessions | grep corvantium

### 5. Set the weather city (optional)

Weather and lyrics ship off. Weather needs a city. Turn weather on with this
command, and put your own city in place of `Your City`:

```sh
python3 - <<'EOF'
import json, pathlib
p = pathlib.Path.home() / ".config/illogical-impulse/config.json"
d = json.loads(p.read_text())
d["bar"]["weather"]["city"] = "Your City"
d["bar"]["weather"]["enable"] = True
d["privacy"]["onlineWeather"] = True
p.write_text(json.dumps(d, indent=2))
EOF
```

Then restart the bar with `Ctrl+Super+R`. Lyrics are a separate switch: set
`privacy.onlineLyrics` to `true` in the same file. The settings app (`Super+I`)
sets the same options.

### Manual steps (other distributions)

Install the packages from the tables above with your own package manager, then
run the file installer. It is a dry run by default:

    git clone https://github.com/rvnrootx/corvantium.git corvantium
    cd corvantium
    ./scripts/install.sh              # dry run: lists every destination
    ./scripts/install.sh --install    # asks once, then writes the files

The installer checks Hyprland, Quickshell and Python, warns about missing fonts,
icons and optional programs, and then asks before it writes. It backs up files
it replaces under `~/.local/state/corvantium`. Add the login entry with the same
command as step 3.

Older installs used the name `hyprland-dots-corvantium.desktop`. Two entries
confuse the login screen, so the installer removes the old one in the same
step. If it cannot, it prints the command. Run that command by hand:

    sudo rm -f /usr/share/wayland-sessions/hyprland-dots-corvantium.desktop

Then check that one Corvantium entry remains:

    ls /usr/share/wayland-sessions | grep corvantium

Uninstall removes only the paths in the install manifest:

    ./scripts/install.sh --uninstall
    ./scripts/install.sh --remove-session

## First launch

Log out, then choose **Hyprland Corvantium** in your display manager. Without a
display manager entry, start the same session from a tty:

    ~/.local/bin/dots-corvantium-session

The launcher starts Hyprland with `~/.config/hypr/hyprland.lua`. When the
package ships `start-hyprland`, the launcher goes through it, so Hyprland 0.57
and later print no warning. Hyprland then starts the bar with `qs -c ii`. The
launcher stops `swaync` for this session so the bar can own notifications.

The bar writes `~/.config/illogical-impulse/config.json` on first start. The
installer writes a Corvantium default there first, so a new user gets the
Corvantium look (island, spacing, fonts, transparency) straight away. An
existing file is never overwritten.

Turn on online features in `~/.config/illogical-impulse/config.json` only if you
want them; they ship off:

- `bar.weather.enable` and `privacy.onlineWeather` — weather, needs
  `bar.weather.city`
- `privacy.onlineLyrics` — lyrics lookup for the island

## Log out

| Action | How |
| --- | --- |
| Log out | `Ctrl+Super+Delete`, or the power button in the control centre |
| Session menu | `Ctrl+Alt+Delete` |
| Lock | `Super+L` |
| Sleep | `Super+Shift+L` |
| Restart the bar | `Ctrl+Super+R` |

Logging out ends the session; the display manager returns.

## Keybindings

| Keys | Action |
| --- | --- |
| `Super` (tap) | Application search |
| `Super+Tab` | Workspace overview |
| `Super+V` | Clipboard history |
| `Super+Period` | Emoji picker |
| `Super+A` | Left sidebar |
| `Super+N` | Right sidebar (notifications, calendar) |
| `Super+G` | Widget overlay / control centre |
| `Super+M` | Media controls |
| `Super+O` | Ask panel |
| `Super+K` | On-screen keyboard |
| `Super+Slash` | Keybinding list |
| `Super+J` | Show or hide the bar |
| `Super+I` | Settings app |
| `Ctrl+Super+P` | Cycle panel family (`ii` or `waffle`) |
| `Ctrl+Super+N` | Night light on/off |
| `Ctrl+Super+T` | Wallpaper picker; `Ctrl+Super+Alt+T` random wallpaper |
| `Ctrl+Super+Shift+D` | Light / dark mode |
| `Super+1…0` | Switch workspace |
| `Super+Alt+1…0` | Send window to workspace |
| `Super+S` | Scratchpad |
| `Super+arrows` / `Ctrl+Super+arrows` | Focus window / workspace |
| `Super+Shift+arrows` | Move window |
| `Super+Return` | Terminal |
| `Super+E` / `Super+W` / `Super+C` | File manager / browser / code editor |
| `Super+Q` | Close window |
| `Super+Shift+Alt+Q` | Force-kill a window |
| `Super+D` / `Super+F` / `Super+Alt+Space` | Maximise / fullscreen / float |
| `Super+P` | Pin window |
| `Super+Minus` / `Super+Equal` | Zoom out / in |
| `Super+Shift+S` | Screen snip |
| `Super+Shift+X` | Text recognition (OCR) |
| `Super+Shift+A` | Search the snip (Google Lens) |
| `Super+Shift+T` | Translate the screen |
| `Super+Shift+C` | Colour picker |
| `Super+Shift+R` | Record region |
| `Super+Shift+Alt+R` | Record screen with sound |
| `Ctrl+Alt+R` | Record full screen |
| `Print` / `Ctrl+Print` | Screenshot to clipboard / to file |
| Media and volume keys | Play, pause, next, volume |

The full list is in `hypr/hyprland/keybinds.lua`.

## Configure

- Bar, island, colours, fonts and layout: the settings app (`Super+I`), or
  `~/.config/illogical-impulse/config.json`.
- Compositor: `~/.config/hypr/hyprland/` in this repository, then
  `./scripts/install.sh --install` again and `hyprctl reload`.
- Local changes that must survive an update belong in `~/.config/hypr/custom/`
  (the config reads `custom/variables.lua`, `custom/general.lua` and the other
  custom files when they exist).
- Apps that the keybindings open: `~/.config/hypr/custom/variables.lua`. Copy
  the block from `hyprland/variables.lua` and set your own terminal, browser and
  editor.

## Validation

    bash -n scripts/*.sh scripts/corvantium-* scripts/dots-corvantium-session
    python3 -m unittest discover -s tests -v
    bash scripts/verify-qmllint.sh
    git diff --check

These checks do not prove behaviour on every GPU, audio device, player or
display manager. Check the session on your own hardware.

## Troubleshooting

- **Two Corvantium sessions at login.** An old
  `hyprland-dots-corvantium.desktop` is still installed. Remove it:
  `sudo rm -f /usr/share/wayland-sessions/hyprland-dots-corvantium.desktop`
- **Session does not appear at login.** Run
  `./scripts/install.sh --install --register-session` and confirm your display
  manager reads `/usr/share/wayland-sessions`.
- **The bar does not start.** Run `qs -c ii` in a terminal and read the output.
  Check `qs --version` is 0.3 or newer.
- **Icons or text look wrong.** Install the Iosevka Nerd Font, Noto Sans and
  Papirus icon theme, then log out and back in.
- **Night light tile is missing.** Install `hyprsunset` and start it; the tile
  hides itself when the backend is absent.
- **Clipboard list is empty.** Install `cliphist` and `wl-clipboard`, then log
  out and back in so the watchers start.
- **No weather.** Set `bar.weather.city` and `privacy.onlineWeather = true`.
- **No tray icons.** The bar needs a StatusNotifier host it provides itself;
  check that the app exports a tray icon.

## Credits and license

Corvantium stands on end-4's work. The shell in `quickshell/ii/` is a restyled
copy of illogical-impulse, and the Hyprland config in `hypr/` follows the same
Lua layout. Thanks to end-4 and everyone who contributed to
[dots-hyprland](https://github.com/end-4/dots-hyprland).

end-4's code is licensed under GPL-3.0, and the parts that come from it stay
under GPL-3.0. The Corvantium scripts in `scripts/` are MIT, under the
repository's `LICENSE`.
