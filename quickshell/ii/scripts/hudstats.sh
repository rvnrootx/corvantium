#!/usr/bin/env bash
# Emits one JSON line per second with GPU load/temp/VRAM, CPU package temperature
# and the FPS written by MangoHud's CSV log, for the bar's performance strip.
# Usage: hudstats.sh [mangohud-log-dir]

LOG_DIR="${1:-/tmp/mangohud}"

have_gpu=0
command -v nvidia-smi >/dev/null 2>&1 && have_gpu=1

cpu_temp_file=""
for d in /sys/class/hwmon/hwmon*; do
    [ -r "$d/name" ] || continue
    case "$(cat "$d/name" 2>/dev/null)" in
        coretemp|k10temp|zenpower) cpu_temp_file="$d/temp1_input"; break ;;
    esac
done

# Newest MangoHud CSV still being appended to. Its first lines are metadata, so
# look for the "fps," column header among the first few lines.
find_fps_log() {
    newest=""
    for dir in "$LOG_DIR" "$HOME/.local/share/mangohud" "/tmp"; do
        [ -d "$dir" ] || continue
        for f in "$dir"/*.csv; do
            [ -f "$f" ] || continue
            age=$(( $(date +%s) - $(stat -c %Y "$f" 2>/dev/null || echo 0) ))
            [ "$age" -le 5 ] || continue
            head -n 3 "$f" 2>/dev/null | grep -q '^fps,' || continue
            if [ -z "$newest" ] || [ "$f" -nt "$newest" ]; then newest="$f"; fi
        done
    done
    echo "$newest"
}

while :; do
    gu=0; gt=0; gm=0; gmt=0
    if [ "$have_gpu" = 1 ]; then
        nv=$(nvidia-smi --query-gpu=utilization.gpu,temperature.gpu,memory.used,memory.total \
            --format=csv,noheader,nounits 2>/dev/null | head -n1 | tr -d ' ')
        IFS=',' read -r gu gt gm gmt <<<"$nv"
    fi

    ct=0
    if [ -n "$cpu_temp_file" ] && [ -r "$cpu_temp_file" ]; then
        ct=$(( $(cat "$cpu_temp_file" 2>/dev/null || echo 0) / 1000 ))
    fi

    fps=-1
    log="$(find_fps_log)"
    if [ -n "$log" ]; then
        v=$(tail -n 1 "$log" 2>/dev/null | cut -d, -f1)
        case "$v" in
            ''|*[!0-9.]*) ;;
            *) fps=$v ;;
        esac
    fi

    printf '{"gpu":%s,"gpuTemp":%s,"vramUsed":%s,"vramTotal":%s,"cpuTemp":%s,"fps":%s,"hasGpu":%s}\n' \
        "${gu:-0}" "${gt:-0}" "${gm:-0}" "${gmt:-0}" "${ct:-0}" "${fps:--1}" "$have_gpu"

    sleep 1
done
