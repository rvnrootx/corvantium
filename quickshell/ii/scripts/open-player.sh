#!/bin/bash
# Focus the window of whatever is playing.
# Hyprland class matching here is case-sensitive, so we look the real class up in
# the client list instead of guessing from the MPRIS bus name.
key="$(printf '%s' "${1:-}" | tr '[:upper:]' '[:lower:]')"
[ -z "$key" ] && exit 1

addr=""
cls=""
if command -v hyprctl >/dev/null 2>&1 && command -v jq >/dev/null 2>&1; then
    while IFS=$'\t' read -r a c; do
        [ -z "$a" ] && continue
        lower="$(printf '%s' "$c" | tr '[:upper:]' '[:lower:]')"
        case "$lower" in
            *"$key"*) addr="$a"; cls="$c"; break ;;
        esac
    done < <(hyprctl clients -j | jq -r '.[] | [.address, (.class // "")] | @tsv')
fi

if [ -n "$cls" ]; then
    hyprctl dispatch "hl.dsp.focus({window=\"class:$cls\"})" >/dev/null 2>&1
    exit 0
fi

# Not running: start it through its desktop entry, then the bare command.
if gtk-launch "$key" >/dev/null 2>&1; then
    exit 0
fi

setsid "$key" >/dev/null 2>&1 &
