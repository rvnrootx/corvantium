#!/usr/bin/env python3
"""Convert generated material_colors.scss into the colors.json the shell reads.

The color generator only emits scss. MaterialThemeLoader watches colors.json, so
without this step light/dark switching and wallpaper theming never reach the shell.
"""
import json
import os
import re
import sys

DEFAULT_SCSS = os.path.expanduser("~/.local/state/quickshell/user/generated/material_colors.scss")

# Keys that exist as `m3<CamelCase>` properties on Appearance.m3colors.
SKIP_SUFFIXES = ("_paletteKeyColor",)
# Set by the loader itself, not palette entries.
SKIP_KEYS = ("darkmode", "transparent")
# Terminal colours are stored as term0..term15 without the m3 prefix.
SKIP_PREFIXES = ("term",)


def main() -> int:
    src = sys.argv[1] if len(sys.argv) > 1 else DEFAULT_SCSS
    dst = sys.argv[2] if len(sys.argv) > 2 else os.path.join(os.path.dirname(src), "colors.json")

    try:
        with open(src, "r", encoding="utf-8") as f:
            lines = f.readlines()
    except OSError as error:
        print(f"scss_to_json: cannot read {src}: {error}", file=sys.stderr)
        return 1

    out = {}
    for line in lines:
        match = re.match(r"\s*\$([A-Za-z0-9_]+)\s*:\s*(.+?);\s*$", line)
        if not match:
            continue
        key, value = match.group(1), match.group(2).strip()
        if key in SKIP_KEYS:
            continue
        if any(key.startswith(prefix) for prefix in SKIP_PREFIXES):
            continue
        if any(key.endswith(suffix) for suffix in SKIP_SUFFIXES):
            continue
        if value.lower() in ("true", "false"):
            out[key] = value.lower() == "true"
        else:
            out[key] = value

    tmp = dst + ".tmp"
    with open(tmp, "w", encoding="utf-8") as f:
        json.dump(out, f, indent=2)
    os.replace(tmp, dst)
    return 0


if __name__ == "__main__":
    sys.exit(main())
