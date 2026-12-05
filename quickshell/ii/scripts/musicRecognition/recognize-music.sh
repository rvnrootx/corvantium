#!/bin/bash
# Recognize what is playing: record a short clip from the sink monitor (or the
# default source) and let SongRec fingerprint the file. SongRec's streaming
# "listen" mode did not return matches on this machine, the file mode does.
# Prints one JSON line: {"track":{"title":..,"subtitle":..,"url":..}}

INTERVAL=8      # seconds recorded per attempt
TOTAL_DURATION=24
SOURCE_TYPE="monitor"

while getopts "i:t:s:" opt; do
  case $opt in
    i) INTERVAL=$OPTARG ;;
    t) TOTAL_DURATION=$OPTARG ;;
    s) SOURCE_TYPE=$OPTARG ;;
    *) exit 1 ;;
  esac
done

[ "$INTERVAL" -lt 4 ] && INTERVAL=4

if ! command -v songrec >/dev/null 2>&1; then
    echo "songrec is not installed" >&2
    exit 1
fi

if [ "$SOURCE_TYPE" = "input" ]; then
    AUDIO_DEVICE=$(pactl get-default-source 2>/dev/null)
else
    AUDIO_DEVICE="$(pactl get-default-sink 2>/dev/null).monitor"
fi

if [ -z "$AUDIO_DEVICE" ] || ! pactl list short sources 2>/dev/null | awk '{print $2}' | grep -qx "$AUDIO_DEVICE"; then
    echo "no usable audio source (${AUDIO_DEVICE:-none})" >&2
    exit 1
fi

CLIP=$(mktemp /tmp/songrec_clip_XXXXXX.wav)
trap 'rm -f "$CLIP"' EXIT

elapsed=0
while [ "$elapsed" -lt "$TOTAL_DURATION" ]; do
    timeout -s INT "$INTERVAL" parec --device="$AUDIO_DEVICE" \
        --format=s16le --rate=44100 --channels=2 --file-format=wav "$CLIP" >/dev/null 2>&1
    elapsed=$(( elapsed + INTERVAL ))

    if [ ! -s "$CLIP" ]; then
        continue
    fi

    json=$(timeout 60 songrec audio-file-to-recognized-song "$CLIP" 2>/dev/null)
    printf '%s' "$json" | python3 -c '
import json, sys
try:
    data = json.load(sys.stdin)
except Exception:
    sys.exit(1)
track = data.get("track")
if isinstance(track, str):
    try:
        track = json.loads(track)
    except Exception:
        track = None
if not isinstance(track, dict) or not track.get("title"):
    matches = data.get("matches") or []
    track = (matches[0].get("track") if matches and isinstance(matches[0], dict) else None)
if not isinstance(track, dict) or not track.get("title"):
    sys.exit(1)
print(json.dumps({"track": {
    "title": track.get("title", ""),
    "subtitle": track.get("subtitle", ""),
    "url": track.get("url", ""),
}}))
' && exit 0

    rm -f "$CLIP"
done

echo "no match within ${TOTAL_DURATION}s" >&2
exit 2
