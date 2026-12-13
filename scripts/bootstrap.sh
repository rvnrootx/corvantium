#!/usr/bin/env bash
# One-command setup for a new Corvantium user: packages, then files, then the
# login entry. It detects the distribution, shows the package list, and asks
# once. It never copies work from scripts/install.sh; it calls that script.
set -euo pipefail

dry_run=false
for arg in "$@"; do
    case "$arg" in
        --dry-run) dry_run=true ;;
        -h|--help)
            cat <<'HELP'
Usage: scripts/bootstrap.sh [--dry-run]

Installs the packages Corvantium needs, then runs scripts/install.sh --install,
then offers to add the login session entry (that step uses sudo).

Required packages are needed for the desktop to start. Optional packages add
small extras; a missing one only prints a warning.

--dry-run   Print every step and change nothing.
HELP
            exit 0
            ;;
        *) printf 'Unknown option: %s\n' "$arg" >&2; exit 2 ;;
    esac
done

script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
session_dest=/usr/share/wayland-sessions/hyprland-corvantium.desktop
old_session_dest=/usr/share/wayland-sessions/hyprland-dots-corvantium.desktop

# Arch package names. Fonts and icons are in this list, so a second run adds
# nothing twice (pacman -S --needed).
required_packages=(
    hyprland
    quickshell
    python
    git
    networkmanager
    pipewire
    wireplumber
    bluez
    bluez-utils
    upower
    libnotify
    ttf-iosevka-nerd
    noto-fonts
    papirus-icon-theme
    cliphist
    wl-clipboard
)
optional_packages=(
    cava
    playerctl
    fuzzel
    grim
    slurp
    brightnessctl
    hyprsunset
    power-profiles-daemon
)

# Program each package must put on PATH. Some packages ship a service only, so
# those are checked with pacman -Q instead.
declare -A program_for=(
    [hyprland]=Hyprland
    [quickshell]=qs
    [python]=python3
    [git]=git
    [wireplumber]=wpctl
    [networkmanager]=nmcli
    [bluez-utils]=bluetoothctl
    [upower]=upower
    [libnotify]=notify-send
    [cliphist]=cliphist
    [wl-clipboard]=wl-copy
    [cava]=cava
    [playerctl]=playerctl
    [fuzzel]=fuzzel
    [grim]=grim
    [slurp]=slurp
    [brightnessctl]=brightnessctl
    [hyprsunset]=hyprsunset
    [power-profiles-daemon]=powerprofilesctl
)

say() { printf '%s\n' "$*"; }
step() { printf '\n==> %s\n' "$*"; }

ask() {
    local prompt="$1" answer
    [[ -t 0 ]] || { printf 'Refusing an interactive step without a terminal.\n' >&2; return 1; }
    read -r -p "$prompt [y/N] " answer
    [[ "$answer" == [yY] || "$answer" == [yY][eE][sS] ]]
}

# Run install.sh with our dry-run flag, so its own dry-run stays a dry run.
run_installer() {
    if [[ "$dry_run" == true ]]; then
        printf '  [dry-run] %s\n' "$*"
    else
        "$@"
    fi
}

# A package counts as installed when pacman knows it, under any name it takes,
# for example quickshell-git for quickshell.
installed() { pacman -Q "$1" >/dev/null 2>&1; }

# Compare the real installed names. pacman -Q also matches a package that only
# provides the name, so tlp-pd would pass as power-profiles-daemon.
real_package_installed() {
    local name
    while IFS= read -r name; do
        [[ "$name" == "$1" ]] && return 0
    done < <(pacman -Qq)
    return 1
}

# TLP and power-profiles-daemon fight over the same settings. If TLP is here,
# leave power-profiles-daemon out.
tlp_present() {
    command -v tlp >/dev/null 2>&1 || installed tlp
}


# One working power profile backend is enough. TLP may be present but stopped,
# so its package counts and a running service counts as well.
power_backend() {
    if command -v powerprofilesctl >/dev/null 2>&1; then
        printf 'power-profiles-daemon (powerprofilesctl)'
        return 0
    fi
    if command -v tlp >/dev/null 2>&1 || systemctl is-active --quiet tlp 2>/dev/null; then
        printf 'TLP'
        return 0
    fi
    if command -v cpupower >/dev/null 2>&1; then
        printf 'cpupower'
        return 0
    fi
    return 1
}

# Total download size of the given packages, from pacman's own metadata.
download_size() {
    local pkg
    for pkg in "$@"; do
        pacman -Si "$pkg" 2>/dev/null | awk -F': +' '/^Download Size/ {print $2; exit}'
    done | awk '
        NF < 2 { next }
        { value = $1; unit = $2 }
        unit == "B"   { bytes += value }
        unit == "KiB" { bytes += value * 1024 }
        unit == "MiB" { bytes += value * 1024 * 1024 }
        unit == "GiB" { bytes += value * 1024 * 1024 * 1024 }
        END {
            if (bytes == 0) { print "unknown"; exit }
            if (bytes >= 1024 * 1024 * 1024) printf "%.1f GiB", bytes / (1024 * 1024 * 1024)
            else if (bytes >= 1024 * 1024) printf "%.0f MiB", bytes / (1024 * 1024)
            else printf "%.0f KiB", bytes / 1024
        }'
}

# Required problems stop the script. Optional problems print one short warning.
optional_warnings=0
check_programs() {
    local failed=0 pkg program
    for pkg in "${required_packages[@]}"; do
        if ! installed "$pkg"; then
            printf 'Required package is missing: %s\n' "$pkg" >&2
            failed=1
            continue
        fi
        program="${program_for[$pkg]:-}"
        [[ -n "$program" ]] || continue
        if ! command -v "$program" >/dev/null 2>&1; then
            printf 'Required package %s is installed, but %s is not on PATH.\n' "$pkg" "$program" >&2
            failed=1
        fi
    done
    for pkg in "${optional_packages[@]}"; do
        # TLP does this job on some machines; a missing program there is normal.
        if [[ "$pkg" == power-profiles-daemon ]] && tlp_present; then
            continue
        fi
        if ! installed "$pkg"; then
            printf 'Warning: optional package %s is not installed.\n' "$pkg"
            optional_warnings=$((optional_warnings + 1))
            continue
        fi
        program="${program_for[$pkg]:-}"
        [[ -n "$program" ]] || continue
        if ! command -v "$program" >/dev/null 2>&1; then
            printf 'Warning: optional package %s is installed, but %s is not on PATH.\n' "$pkg" "$program"
            optional_warnings=$((optional_warnings + 1))
        fi
    done
    return "$failed"
}

# ---------------------------------------------------------------- distro check
step 'Checking the distribution'
distro_id=''; distro_like=''
if [[ -r /etc/os-release ]]; then
    # shellcheck disable=SC1091
    . /etc/os-release
    distro_id="${ID:-}"; distro_like="${ID_LIKE:-}"
fi
if [[ "$distro_id$distro_like" != *arch* ]] || ! command -v pacman >/dev/null 2>&1; then
    cat >&2 <<MSG
This script installs packages on Arch Linux only.
It detected: ${distro_id:-unknown}${distro_like:+ (like $distro_like)}

Nothing was installed. Install these packages with your own package manager:

  required: ${required_packages[*]}
  optional: ${optional_packages[*]}

Then install the files by hand:

  ./scripts/install.sh --install
MSG
    exit 1
fi
say "Distribution: ${distro_id:-arch} with pacman."

# ------------------------------------------------------------ already installed
step 'Checking for a previous run'
missing_required=()
for pkg in "${required_packages[@]}"; do
    installed "$pkg" || missing_required+=("$pkg")
done
missing_optional=()
for pkg in "${optional_packages[@]}"; do
    installed "$pkg" || missing_optional+=("$pkg")
done
skipped_for_tlp=false
if tlp_present; then
    if real_package_installed power-profiles-daemon; then
        say 'TLP is installed, so power-profiles-daemon is not used. They fight each other.'
    fi
    kept_optional=()
    for pkg in "${missing_optional[@]}"; do
        if [[ "$pkg" == power-profiles-daemon ]]; then
            skipped_for_tlp=true
            say 'TLP is installed, so power-profiles-daemon is left out. They fight each other.'
        else
            kept_optional+=("$pkg")
        fi
    done
    missing_optional=("${kept_optional[@]}")
fi

if (( ${#missing_required[@]} == 0 && ${#missing_optional[@]} == 0 )); then
    if [[ "$skipped_for_tlp" == true ]]; then
        say 'All other packages are installed already. Nothing to install.'
    else
        say 'All packages are installed already. Nothing to install.'
    fi
else
    if (( ${#missing_required[@]} > 0 )); then
        say "Required packages to install (${#missing_required[@]}):"
        printf '  %s\n' "${missing_required[*]}"
    fi
    if (( ${#missing_optional[@]} > 0 )); then
        say "Optional packages to install (${#missing_optional[@]}):"
        printf '  %s\n' "${missing_optional[*]}"
    fi
fi

to_install=("${missing_required[@]}" "${missing_optional[@]}")

# --------------------------------------------------------------- ask and install
step 'Installing packages'
if (( ${#to_install[@]} == 0 )); then
    say 'Skipping pacman; every package is present.'
elif [[ "$dry_run" == true ]]; then
    say "Download size: $(download_size "${to_install[@]}")"
    printf '  [dry-run] sudo pacman -S --needed --noconfirm %s\n' "${to_install[*]}"
else
    size="$(download_size "${to_install[@]}")"
    say "This needs your password for sudo. Pacman asks no second question."
    ask "Download ${size} and install these ${#to_install[@]} packages with pacman?" || {
        say 'Cancelled. Nothing was changed.'
        exit 0
    }
    sudo pacman -S --needed --noconfirm "${to_install[@]}"
fi

# --------------------------------------------------------------- tool check
step 'Checking the tools'
if check_programs; then
    if (( optional_warnings == 0 )); then
        say 'All required and optional tools are present.'
    else
        say 'All required tools are present. The optional warnings above do not block the setup.'
    fi
elif [[ "$dry_run" == true ]]; then
    say 'A real run would stop here. The dry run continues to the file step.'
else
    say 'Stop: a required package or program above is missing. Fix it, then run this script again.'
    exit 1
fi

# --------------------------------------------------------------- power profiles
step 'Checking the power profile backend'
if backend="$(power_backend)"; then
    say "Power profiles: $backend."
else
    say 'Warning: no power profile backend found (powerprofilesctl, TLP or cpupower). The desktop still starts; the power profile switch will not work.'
fi

# --------------------------------------------------------------- user files
step 'Installing the Corvantium files'
say 'The file installer asks one more question before it writes.'
run_installer "$script_dir/install.sh" --install

# --------------------------------------------------------------- session entry
step 'Adding the login session entry'
printf 'This is the system step. It writes %s.\nThe exact command is:\n  %s\n' \
    "$session_dest" "$script_dir/install.sh --install --register-session"
if [[ "$dry_run" == true ]]; then
    printf '  [dry-run] %s\n' "$script_dir/install.sh --install --register-session"
    printf '  [dry-run] sudo rm -f %s (only if that old file exists)\n' "$old_session_dest"
else
    if ask 'Run that command now? It uses sudo.'; then
        "$script_dir/install.sh" --install --register-session
    else
        printf 'Skipped. Run it later with:\n  %s\n' \
            "$script_dir/install.sh --install --register-session"
        printf 'If the old session file is still there, remove it with:\n  sudo rm -f %s\n' "$old_session_dest"
    fi
fi

say ''
say '1. Log out of this session.'
say '2. At the login screen, choose "Hyprland Corvantium" and log in.'
say '3. The bar starts with the Corvantium look. Weather and lyrics stay off until you set a city and turn them on.'
