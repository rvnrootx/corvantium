#!/usr/bin/env python3
"""Corvantium clipboard history.

cliphist owns the on-disk history; this module only reads it, copies entries
back with the right MIME type, pins entries into Corvantium state, and pastes
into the previously focused window. Capture is done by `wl-paste --watch`
shims started once per session by the `watch` command.
"""
from __future__ import annotations

import argparse
import fcntl
import hashlib
import json
import os
import re
import shutil
import signal
import subprocess
import sys
import time
from pathlib import Path

PREVIEW_PATTERN = re.compile(r"^\[\[ binary data (.*?) \]\]$")
DIMENSION_PATTERN = re.compile(r"(\d+)x(\d+)")
SECRET_PATTERNS = (
    re.compile(rb"-----BEGIN [A-Z ]*PRIVATE KEY-----"),
    re.compile(rb"-----BEGIN PGP MESSAGE-----"),
    re.compile(rb"ssh-ed25519\s+AAAA"),
)
SECRET_TYPES = ("x-kde-passwordmanagerhint", "secret", "x-keepass")
TERMINAL_CLASSES = {
    "kitty", "alacritty", "foot", "wezterm", "org.wezfurlong.wezterm",
    "konsole", "xterm", "urxvt", "kgx", "org.gnome.console",
}
SHORTCUTS = {
    "ctrl+v": ["-M", "ctrl", "-k", "v", "-m", "ctrl"],
    "ctrl+shift+v": ["-M", "ctrl", "-M", "shift", "-k", "v", "-m", "shift", "-m", "ctrl"],
    "shift+insert": ["-M", "shift", "-k", "Insert", "-m", "shift"],
}
# evdev keycodes: 29 = ctrl, 42 = shift, 47 = v, 110 = insert
YDOTOOL_KEYS = {
    "ctrl+v": "29:1 47:1 47:0 29:0",
    "ctrl+shift+v": "29:1 42:1 47:1 47:0 42:0 29:0",
    "shift+insert": "42:1 110:1 110:0 42:0",
}
HYPRLAND_SHORTCUTS = {
    "ctrl+v": ("CTRL", "v"),
    "ctrl+shift+v": ("CTRL SHIFT", "v"),
    "shift+insert": ("SHIFT", "Insert"),
}

CLIPBOARD_DEFAULTS = {
    "enabled": True,
    "capture_images": True,
    "max_text_kb": 512,
    "filter_secrets": True,
    "paste_shortcut": "auto",
    "paste_backend": "auto",
    "list_limit": 300,
}


def clipboard_settings() -> dict:
    settings = dict(CLIPBOARD_DEFAULTS)
    try:
        raw = json.loads(settings_path().read_text(encoding="utf-8"))
    except (OSError, ValueError, TypeError):
        return settings
    section = raw.get("clipboard") if isinstance(raw, dict) else None
    if isinstance(section, dict):
        for key in settings:
            if key in section:
                settings[key] = section[key]
    return settings


def config_root() -> Path:
    explicit = os.environ.get("CORVANTIUM_CONFIG_HOME")
    if explicit:
        return Path(explicit)
    base = os.environ.get("XDG_CONFIG_HOME") or str(Path.home() / ".config")
    return Path(base) / "corvantium"


def settings_path() -> Path:
    return config_root() / "shell" / "settings.json"


def state_root() -> Path:
    base = os.environ.get("XDG_STATE_HOME") or str(Path.home() / ".local" / "state")
    return Path(base) / "corvantium" / "clipboard"


def cache_root() -> Path:
    base = os.environ.get("XDG_CACHE_HOME") or str(Path.home() / ".cache")
    return Path(base) / "corvantium" / "clipboard"


def runtime_dir() -> Path:
    base = os.environ.get("XDG_RUNTIME_DIR")
    if base:
        return Path(base) / "corvantium"
    return Path("/tmp") / f"corvantium-{os.getuid()}"


def pins_path() -> Path:
    return state_root() / "pins" / "index.json"


def pins_data_dir() -> Path:
    return state_root() / "pins" / "data"


def have(binary: str) -> bool:
    return shutil.which(binary) is not None


def emit(payload: dict) -> None:
    print(json.dumps(payload, ensure_ascii=False, separators=(",", ":")), flush=True)


def fail(message: str, code: int = 1, **extra) -> int:
    payload = {"ok": False, "error": message, **extra}
    emit(payload)
    return code


def run(cmd: list[str], data: bytes | None = None, timeout: float = 15) -> tuple[int, bytes, bytes]:
    try:
        done = subprocess.run(
            cmd, input=data, capture_output=True, timeout=timeout, start_new_session=True,
        )
        return done.returncode, done.stdout, done.stderr
    except (OSError, subprocess.SubprocessError) as error:
        return 127, b"", str(error).encode()


def detect_mime(data: bytes) -> str:
    if data.startswith(b"\x89PNG\r\n\x1a\n"):
        return "image/png"
    if data.startswith(b"\xff\xd8\xff"):
        return "image/jpeg"
    if data.startswith((b"GIF87a", b"GIF89a")):
        return "image/gif"
    if data[:4] == b"RIFF" and data[8:12] == b"WEBP":
        return "image/webp"
    if data.startswith(b"BM") and len(data) > 14:
        return "image/bmp"
    if data.lstrip()[:5] in (b"<?xml", b"<svg ") or b"<svg" in data[:512].lower():
        return "image/svg+xml"
    return "text/plain;charset=utf-8"


def png_dimensions(data: bytes) -> tuple[int, int] | None:
    if len(data) >= 24 and data.startswith(b"\x89PNG\r\n\x1a\n") and data[12:16] == b"IHDR":
        return int.from_bytes(data[16:20], "big"), int.from_bytes(data[20:24], "big")
    return None


def looks_secret(data: bytes) -> bool:
    return any(pattern.search(data) for pattern in SECRET_PATTERNS)


def current_selection_types() -> list[str]:
    try:
        done = subprocess.run(
            ["wl-paste", "--list-types"], capture_output=True, text=True, timeout=1.5,
        )
    except (OSError, subprocess.SubprocessError):
        return []
    return [line.strip().lower() for line in done.stdout.splitlines() if line.strip()]


def human_size(size: int) -> str:
    value = float(size)
    for unit in ("B", "KiB", "MiB", "GiB"):
        if value < 1024 or unit == "GiB":
            if unit == "B":
                return f"{int(value)} B"
            return f"{value:.0f} {unit}" if value >= 10 else f"{value:.1f} {unit}"
        value /= 1024
    return f"{size} B"


def describe_image(preview: str) -> dict:
    """Turn cliphist's binary preview into its format label, size and dimensions."""
    match = PREVIEW_PATTERN.match(preview.strip())
    detail = (match.group(1) if match else preview.strip()).strip()
    tokens = detail.split()
    label = ""
    dimensions = ""
    size = ""
    for index, token in enumerate(tokens):
        dims = DIMENSION_PATTERN.fullmatch(token)
        if dims and not dimensions:
            dimensions = f"{dims.group(1)}×{dims.group(2)}"
            continue
        if token in {"B", "KiB", "MiB", "GiB", "KB", "MB", "GB"} and index > 0:
            size = f"{tokens[index - 1]} {token}"
            continue
        if re.fullmatch(r"\d+(\.\d+)?", token):
            continue
        if not label and token.lower() in {"png", "jpg", "jpeg", "gif", "webp", "bmp", "svg"}:
            label = token.upper()
    return {"label": label or "IMAGE", "dimensions": dimensions, "size": size}


def image_meta(label: str, dimensions: str, size: str) -> str:
    return " · ".join(part for part in (label or "IMAGE", dimensions, size) if part)


def parse_list(text: str) -> list[dict]:
    entries: list[dict] = []
    for line in text.splitlines():
        if not line.strip():
            continue
        identifier, _, preview = line.partition("\t")
        try:
            entry_id = int(identifier)
        except ValueError:
            continue
        is_image = PREVIEW_PATTERN.match(preview.strip()) is not None
        if is_image:
            details = describe_image(preview)
            meta = image_meta(details["label"], details["dimensions"], details["size"])
            entries.append({
                "key": f"h:{entry_id}", "id": entry_id, "pinId": None, "kind": "image",
                "preview": "Image", "meta": meta, "pinned": False, "source": "history",
            })
        else:
            entries.append({
                "key": f"h:{entry_id}", "id": entry_id, "pinId": None, "kind": "text",
                "preview": preview.strip() or "(empty)", "meta": "TEXT", "pinned": False,
                "source": "history",
            })
    return entries


def read_pins() -> list[dict]:
    try:
        parsed = json.loads(pins_path().read_text(encoding="utf-8"))
    except (OSError, ValueError, TypeError):
        return []
    return [pin for pin in parsed if isinstance(pin, dict) and pin.get("pinId")] if isinstance(parsed, list) else []


def write_pins(pins: list[dict]) -> None:
    directory = pins_path().parent
    directory.mkdir(parents=True, exist_ok=True)
    os.chmod(directory, 0o700)
    temporary = pins_path().with_suffix(".tmp")
    temporary.write_text(json.dumps(pins, ensure_ascii=False, indent=1), encoding="utf-8")
    os.chmod(temporary, 0o600)
    temporary.replace(pins_path())


def merge_items(history: list[dict], pins: list[dict], limit: int) -> list[dict]:
    """Pinned entries are stored by Corvantium, so they lead the list."""
    items: list[dict] = []
    for pin in pins:
        items.append({
            "key": f"p:{pin['pinId']}", "id": None, "pinId": pin["pinId"],
            "kind": pin.get("kind", "text"), "preview": pin.get("preview", "(empty)"),
            "meta": pin.get("meta", "PINNED"), "pinned": True, "source": "pin",
        })
    items.extend(history)
    return items[:limit]


def resolve_bytes(target: str) -> bytes:
    if target.startswith("p:"):
        pin_id = target[2:]
        if not re.fullmatch(r"[A-Za-z0-9._-]+", pin_id):
            raise ValueError("Invalid pinned entry")
        path = pins_data_dir() / pin_id
        return path.read_bytes()
    if target.startswith("h:"):
        target = target[2:]
    if not target.isdigit():
        raise ValueError("Invalid clipboard entry")
    code, output, error = run(["cliphist", "decode", target])
    if code != 0:
        raise RuntimeError(error.decode("utf-8", "replace").strip() or "Entry is no longer available")
    return output


def watcher_running() -> bool:
    lock_path = runtime_dir() / "clipboard-watch.lock"
    if not lock_path.is_file():
        return False
    try:
        handle = lock_path.open("a+")
    except OSError:
        return False
    try:
        fcntl.flock(handle.fileno(), fcntl.LOCK_EX | fcntl.LOCK_NB)
    except BlockingIOError:
        return True
    else:
        fcntl.flock(handle.fileno(), fcntl.LOCK_UN)
        return False
    finally:
        handle.close()


def focused_window() -> dict:
    code, output, _ = run(["hyprctl", "activewindow", "-j"], timeout=5)
    if code != 0:
        return {}
    try:
        data = json.loads(output.decode("utf-8", "replace"))
    except ValueError:
        return {}
    return data if isinstance(data, dict) else {}


def window_for_address(address: str) -> dict:
    if not address:
        return {}
    code, output, _ = run(["hyprctl", "clients", "-j"], timeout=5)
    if code == 0:
        try:
            clients = json.loads(output.decode("utf-8", "replace"))
        except ValueError:
            clients = []
        for client in clients if isinstance(clients, list) else []:
            if isinstance(client, dict) and str(client.get("address", "")).lower() == address.lower():
                return client
    return {}


def shortcut_for(window: dict) -> str:
    configured = str(clipboard_settings().get("paste_shortcut", "auto"))
    if configured in SHORTCUTS:
        return configured
    window_class = str(window.get("class", "")).lower()
    return "ctrl+shift+v" if window_class in TERMINAL_CLASSES else "ctrl+v"


def ydotool_socket() -> str:
    explicit = os.environ.get("YDOTOOL_SOCKET")
    candidates = [Path(explicit)] if explicit else [
        Path(f"/run/user/{os.getuid()}/.ydotool_socket"),
        Path("/tmp/.ydotool_socket"),
    ]
    return next((str(path) for path in candidates if path.exists()), "")


def injection_backend() -> str:
    """Pick the most reliable way to synthesise the paste shortcut."""
    configured = str(clipboard_settings().get("paste_backend", "auto"))
    if configured in {"ydotool", "wtype", "hyprland", "none"}:
        return configured
    if have("ydotool") and ydotool_socket():
        return "ydotool"
    if have("wtype"):
        return "wtype"
    if have("hyprctl"):
        return "hyprland"
    return "none"


def focus_window(address: str) -> None:
    if not address or not have("hyprctl"):
        return
    # Hyprland 0.55+ evaluates dispatches as Lua; older builds use plain syntax.
    run(["hyprctl", "dispatch", f'hl.dsp.focus({{ window = "address:{address}" }})'], timeout=5)
    active = focused_window()
    if str(active.get("address", "")).lower() != address.lower():
        run(["hyprctl", "dispatch", "focuswindow", f"address:{address}"], timeout=5)


def inject_shortcut(shortcut: str) -> tuple[bool, str]:
    backend = injection_backend()
    if backend == "ydotool":
        code, _, error = run(["ydotool", "key", *YDOTOOL_KEYS[shortcut].split()], timeout=10)
    elif backend == "wtype":
        code, _, error = run(["wtype", *SHORTCUTS[shortcut]], timeout=10)
    elif backend == "hyprland":
        mods, key = HYPRLAND_SHORTCUTS[shortcut]
        code, _, error = run([
            "hyprctl", "dispatch",
            f'hl.dsp.send_shortcut({{ mods = "{mods}", key = "{key}" }})',
        ], timeout=10)
    else:
        return False, "No keyboard injection tool is available (ydotool, wtype, or Hyprland)"
    if code != 0:
        message = error.decode("utf-8", "replace").strip()
        return False, message or f"{backend} could not send the paste shortcut"
    return True, ""


def copy_to_system(data: bytes) -> str:
    mime = detect_mime(data)
    try:
        subprocess.run(
            ["wl-copy", "--type", mime], input=data,
            stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
            timeout=10, start_new_session=True,
        )
    except (OSError, subprocess.SubprocessError) as error:
        raise RuntimeError(f"Could not copy to the clipboard: {error}") from error
    return mime


def paste_into_window(address: str = "") -> tuple[bool, str]:
    window = window_for_address(address) if address else focused_window()
    if address:
        focus_window(address)
        time.sleep(0.12)
    shortcut = shortcut_for(window)
    return inject_shortcut(shortcut)


def history_lines() -> list[tuple[int, str]]:
    code, output, _ = run(["cliphist", "list"], timeout=15)
    if code != 0:
        return []
    rows: list[tuple[int, str]] = []
    for line in output.decode("utf-8", "replace").splitlines():
        identifier, _, preview = line.partition("\t")
        if identifier.strip().isdigit():
            rows.append((int(identifier), preview))
    return rows


def command_list(args: argparse.Namespace) -> int:
    if not have("cliphist"):
        return fail("cliphist is not installed", code=3, available=False, items=[])
    code, output, error = run(["cliphist", "list"], timeout=15)
    if code != 0:
        return fail(
            error.decode("utf-8", "replace").strip() or "cliphist list failed",
            code=3, available=True, watcher=watcher_running(), items=[],
        )
    history = parse_list(output.decode("utf-8", "replace"))
    pins = read_pins()
    items = merge_items(history, pins, args.limit)
    backend = injection_backend()
    emit({
        "ok": True, "available": True, "watcher": watcher_running(),
        "paste": backend != "none", "backend": backend, "items": items,
        "total": len(history), "pinned": len(pins), "shown": len(items),
    })
    return 0


def command_status(_args: argparse.Namespace) -> int:
    pins = read_pins()
    emit({
        "ok": True,
        "available": have("cliphist") and have("wl-copy"),
        "cliphist": have("cliphist"),
        "wl_copy": have("wl-copy"),
        "wl_paste": have("wl-paste"),
        "wtype": have("wtype"),
        "ydotool": bool(ydotool_socket()),
        "paste_backend": injection_backend(),
        "watcher": watcher_running(),
        "pinned": len(pins),
        "total": len(history_lines()) if have("cliphist") else 0,
    })
    return 0


def command_copy(args: argparse.Namespace) -> int:
    if not have("wl-copy"):
        return fail("wl-copy is not installed", code=3)
    try:
        data = resolve_bytes(args.target)
    except (OSError, ValueError, RuntimeError) as error:
        return fail(str(error))
    try:
        mime = copy_to_system(data)
    except RuntimeError as error:
        return fail(str(error))
    emit({"ok": True, "mime": mime, "bytes": len(data), "pasted": False})
    return 0


def command_paste(args: argparse.Namespace) -> int:
    if not have("wl-copy"):
        return fail("wl-copy is not installed", code=3)
    try:
        data = resolve_bytes(args.target)
    except (OSError, ValueError, RuntimeError) as error:
        return fail(str(error))
    try:
        mime = copy_to_system(data)
    except RuntimeError as error:
        return fail(str(error))
    pasted, message = paste_into_window(args.focus)
    emit({
        "ok": True, "mime": mime, "bytes": len(data), "pasted": pasted,
        "paste_error": message, "backend": injection_backend(),
    })
    return 0


def command_pin(args: argparse.Namespace) -> int:
    if not have("cliphist"):
        return fail("cliphist is not installed", code=3)
    try:
        data = resolve_bytes(f"h:{args.id}")
    except (OSError, ValueError, RuntimeError) as error:
        return fail(str(error))
    digest = hashlib.sha1(data).hexdigest()
    pins = read_pins()
    for pin in pins:
        if pin.get("digest") == digest:
            emit({"ok": True, "pinId": pin["pinId"], "existing": True})
            return 0
    mime = detect_mime(data)
    kind = "image" if mime.startswith("image/") else "text"
    pin_id = digest[:12]
    data_dir = pins_data_dir()
    data_dir.mkdir(parents=True, exist_ok=True)
    os.chmod(data_dir, 0o700)
    data_file = data_dir / pin_id
    data_file.write_bytes(data)
    os.chmod(data_file, 0o600)
    if kind == "image":
        dims = png_dimensions(data)
        meta = image_meta(
            mime.split("/")[-1].upper(),
            f"{dims[0]}×{dims[1]}" if dims else "",
            human_size(len(data)),
        )
        preview = "Image"
    else:
        text = data.decode("utf-8", "replace")
        flattened = " ".join(text.split())
        preview = flattened[:200] + ("…" if len(flattened) > 200 else "")
        meta = f"TEXT · {human_size(len(data))}"
    pins.insert(0, {
        "pinId": pin_id, "digest": digest, "kind": kind, "mime": mime,
        "preview": preview or "(empty)", "meta": meta, "bytes": len(data),
        "sourceId": args.id, "created": int(time.time()),
    })
    write_pins(pins)
    # The pin owns a private copy, so drop the history row it came from. This
    # keeps the list free of duplicates even when cliphist renumbers entries.
    line = next((f"{entry_id}\t{entry_preview}" for entry_id, entry_preview in history_lines()
                 if entry_id == args.id), None)
    if line is not None:
        run(["cliphist", "delete"], data=(line + "\n").encode("utf-8"))
    emit({"ok": True, "pinId": pin_id, "existing": False})
    return 0


def command_discard(args: argparse.Namespace) -> int:
    """Delete a pinned entry without returning it to history."""
    pins = read_pins()
    if not any(pin.get("pinId") == args.pin_id for pin in pins):
        return fail("That pinned entry is no longer present")
    try:
        (pins_data_dir() / args.pin_id).unlink()
    except OSError:
        pass
    write_pins([pin for pin in pins if pin.get("pinId") != args.pin_id])
    emit({"ok": True, "removed": 1, "restored": False})
    return 0


def command_unpin(args: argparse.Namespace) -> int:
    pins = read_pins()
    target = next((pin for pin in pins if pin.get("pinId") == args.pin_id), None)
    if target is None:
        return fail("That pinned entry is no longer present")
    data = b""
    try:
        data = (pins_data_dir() / args.pin_id).read_bytes()
    except OSError:
        pass
    remaining = [pin for pin in pins if pin.get("pinId") != args.pin_id]
    try:
        (pins_data_dir() / args.pin_id).unlink()
    except OSError:
        pass
    write_pins(remaining)
    # Return the content to history so unpinning does not lose it.
    if data and have("cliphist"):
        run(["cliphist", "-preview-width", "200", "store"], data=data, timeout=20)
    emit({"ok": True, "removed": 1, "restored": bool(data)})
    return 0


def command_delete(args: argparse.Namespace) -> int:
    if not have("cliphist"):
        return fail("cliphist is not installed", code=3)
    line = next((f"{entry_id}\t{preview}" for entry_id, preview in history_lines() if entry_id == args.id), None)
    if line is None:
        return fail("That clipboard entry is no longer available")
    code, _, error = run(["cliphist", "delete"], data=(line + "\n").encode("utf-8"))
    if code != 0:
        return fail(error.decode("utf-8", "replace").strip() or "cliphist delete failed")
    emit({"ok": True, "deleted": args.id})
    return 0


def command_clear(_args: argparse.Namespace) -> int:
    if not have("cliphist"):
        return fail("cliphist is not installed", code=3)
    count = len(history_lines())
    code, _, error = run(["cliphist", "wipe"], timeout=30)
    if code != 0:
        return fail(error.decode("utf-8", "replace").strip() or "cliphist wipe failed")
    emit({"ok": True, "cleared": count, "pinned": len(read_pins())})
    return 0


def command_thumb(args: argparse.Namespace) -> int:
    directory = cache_root() / "thumbs"
    directory.mkdir(parents=True, exist_ok=True)
    os.chmod(directory, 0o700)
    stem = args.target.replace(":", "-").replace("/", "_")
    existing = sorted(directory.glob(f"{stem}.*"))
    if existing:
        emit({"ok": True, "path": str(existing[0]), "cached": True})
        return 0
    try:
        data = resolve_bytes(args.target)
    except (OSError, ValueError, RuntimeError) as error:
        return fail(str(error))
    mime = detect_mime(data)
    if not mime.startswith("image/"):
        emit({"ok": True, "path": "", "cached": False})
        return 0
    if len(data) > 32 * 1024 * 1024:
        return fail("Image is too large to preview")
    extension = {"image/png": "png", "image/jpeg": "jpg", "image/gif": "gif",
                 "image/webp": "webp", "image/bmp": "bmp", "image/svg+xml": "svg"}.get(mime, "img")
    path = directory / f"{stem}.{extension}"
    path.write_bytes(data)
    os.chmod(path, 0o600)
    for stale in sorted(directory.iterdir(), key=lambda item: item.stat().st_mtime, reverse=True)[120:]:
        try:
            stale.unlink()
        except OSError:
            pass
    emit({"ok": True, "path": str(path), "cached": False})
    return 0


def command_store(args: argparse.Namespace) -> int:
    settings = clipboard_settings()
    if not settings.get("enabled", True) or not have("cliphist"):
        return 0
    data = sys.stdin.buffer.read()
    if not data.strip():
        return 0
    if args.kind == "image":
        if not settings.get("capture_images", True):
            return 0
        if not detect_mime(data).startswith("image/") or len(data) > 32 * 1024 * 1024:
            return 0
    else:
        if len(data) > int(settings.get("max_text_kb", 512)) * 1024:
            return 0
        if settings.get("filter_secrets", True):
            if looks_secret(data):
                return 0
            types = current_selection_types()
            if any(secret_type in types for secret_type in SECRET_TYPES):
                return 0
    run(["cliphist", "-preview-width", "200", "store"], data=data, timeout=20)
    return 0


def watcher_shim(kind: str) -> Path:
    directory = runtime_dir()
    directory.mkdir(parents=True, exist_ok=True)
    os.chmod(directory, 0o700)
    path = directory / f"clipboard-store-{kind}.sh"
    script = Path(__file__).resolve()
    path.write_text(
        "#!/bin/sh\nexec \"%s\" store --kind %s\n"
        % (shlex_quote(str(script)), kind),
        encoding="utf-8",
    )
    os.chmod(path, 0o700)
    return path


def shlex_quote(value: str) -> str:
    return "'" + value.replace("'", "'\\''") + "'"


def stale_watchers() -> list[int]:
    """Find wl-paste watchers left behind by a previous shell or session."""
    marker = str(runtime_dir() / "clipboard-store-")
    found: list[int] = []
    for entry in Path("/proc").iterdir():
        if not entry.name.isdigit():
            continue
        pid = int(entry.name)
        if pid == os.getpid():
            continue
        try:
            cmdline = (entry / "cmdline").read_bytes().replace(b"\0", b" ").decode("utf-8", "replace")
        except OSError:
            continue
        if "wl-paste" in cmdline and marker in cmdline:
            found.append(pid)
    return found


def command_watch(_args: argparse.Namespace) -> int:
    if not (have("wl-paste") and have("cliphist")):
        return fail("Clipboard capture needs wl-clipboard and cliphist", code=3)
    lock_path = runtime_dir() / "clipboard-watch.lock"
    lock_path.parent.mkdir(parents=True, exist_ok=True)
    lock = lock_path.open("a+")
    try:
        fcntl.flock(lock.fileno(), fcntl.LOCK_EX | fcntl.LOCK_NB)
    except BlockingIOError:
        emit({"ok": True, "running": True, "started": False})
        return 0
    settings = clipboard_settings()
    if not settings.get("enabled", True):
        emit({"ok": True, "running": False, "started": False, "disabled": True})
        return 0
    for pid in stale_watchers():
        try:
            os.kill(pid, signal.SIGTERM)
        except OSError:
            pass
    time.sleep(0.2)
    lock.seek(0)
    lock.truncate()
    lock.write(str(os.getpid()))
    lock.flush()
    children: list[subprocess.Popen] = []
    try:
        children.append(subprocess.Popen(
            ["wl-paste", "--type", "text", "--watch", str(watcher_shim("text"))],
            stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, stdin=subprocess.DEVNULL,
            start_new_session=True,
        ))
        if settings.get("capture_images", True):
            children.append(subprocess.Popen(
                ["wl-paste", "--type", "image", "--watch", str(watcher_shim("image"))],
                stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, stdin=subprocess.DEVNULL,
                start_new_session=True,
            ))
    except OSError as error:
        return fail(f"Could not start clipboard capture: {error}", code=3)
    emit({"ok": True, "running": True, "started": True, "pid": os.getpid()})
    stopping = False

    def stop(_signum, _frame):
        nonlocal stopping
        stopping = True

    signal.signal(signal.SIGTERM, stop)
    signal.signal(signal.SIGINT, stop)
    try:
        while not stopping:
            if any(child.poll() is not None for child in children):
                break
            time.sleep(1.0)
    finally:
        for child in children:
            if child.poll() is None:
                child.terminate()
        lock.close()
    return 0


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(prog="corvantium-clipboard")
    sub = parser.add_subparsers(dest="command", required=True)

    listing = sub.add_parser("list")
    listing.add_argument("--limit", type=int, default=0)
    listing.set_defaults(handler=command_list)

    sub.add_parser("status").set_defaults(handler=command_status)

    copy = sub.add_parser("copy")
    copy.add_argument("target")
    copy.set_defaults(handler=command_copy)

    paste = sub.add_parser("paste")
    paste.add_argument("target")
    paste.add_argument("--focus", default="")
    paste.set_defaults(handler=command_paste)

    pin = sub.add_parser("pin")
    pin.add_argument("id", type=int)
    pin.set_defaults(handler=command_pin)

    unpin = sub.add_parser("unpin")
    unpin.add_argument("pin_id")
    unpin.set_defaults(handler=command_unpin)

    discard = sub.add_parser("discard")
    discard.add_argument("pin_id")
    discard.set_defaults(handler=command_discard)

    delete = sub.add_parser("delete")
    delete.add_argument("id", type=int)
    delete.set_defaults(handler=command_delete)

    sub.add_parser("clear").set_defaults(handler=command_clear)

    thumb = sub.add_parser("thumb")
    thumb.add_argument("target")
    thumb.set_defaults(handler=command_thumb)

    store = sub.add_parser("store")
    store.add_argument("--kind", choices=("text", "image"), default="text")
    store.set_defaults(handler=command_store)

    sub.add_parser("watch").set_defaults(handler=command_watch)
    return parser


def main(argv: list[str] | None = None) -> int:
    args = build_parser().parse_args(argv)
    if getattr(args, "limit", 0) <= 0:
        args.limit = int(clipboard_settings().get("list_limit", 300))
    return int(args.handler(args))


if __name__ == "__main__":
    raise SystemExit(main())
