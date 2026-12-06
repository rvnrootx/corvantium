import importlib.util
import json
import os
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]


def load(name: str, relative: str):
    spec = importlib.util.spec_from_file_location(name, ROOT / relative)
    module = importlib.util.module_from_spec(spec)
    assert spec.loader is not None
    spec.loader.exec_module(module)
    return module


clipboard = load("corvantium_clipboard", "shell/services/clipboard.py")

PNG_1PX = bytes.fromhex(
    "89504e470d0a1a0a0000000d49484452000000010000000108060000001f15c489"
    "0000000a49444154789c6360000002000154a24f7a0000000049454e44ae426082"
)


class ParseListTests(unittest.TestCase):
    def test_text_and_image_rows_are_parsed_in_order(self):
        rows = clipboard.parse_list("12\thello world\n11\t[[ binary data 1 KiB png 320x180 ]]\n")

        self.assertEqual([row["key"] for row in rows], ["h:12", "h:11"])
        self.assertEqual(rows[0]["kind"], "text")
        self.assertEqual(rows[0]["preview"], "hello world")
        self.assertEqual(rows[0]["meta"], "TEXT")
        self.assertEqual(rows[1]["kind"], "image")
        self.assertEqual(rows[1]["meta"], "PNG · 320×180 · 1 KiB")

    def test_rows_without_numeric_ids_are_ignored(self):
        self.assertEqual(clipboard.parse_list("garbage\n\tno id\n7\tkept\n"), [
            {"key": "h:7", "id": 7, "pinId": None, "kind": "text", "preview": "kept",
             "meta": "TEXT", "pinned": False, "source": "history"},
        ])

    def test_empty_list_is_empty(self):
        self.assertEqual(clipboard.parse_list(""), [])


class ImageMetadataTests(unittest.TestCase):
    def test_preview_with_decimal_size(self):
        details = clipboard.describe_image("[[ binary data 1.2 MiB png 1000x480 ]]")

        self.assertEqual(details, {"label": "PNG", "dimensions": "1000×480", "size": "1.2 MiB"})

    def test_preview_without_dimensions(self):
        details = clipboard.describe_image("[[ binary data 12 KiB jpeg ]]")

        self.assertEqual(details["label"], "JPEG")
        self.assertEqual(details["dimensions"], "")
        self.assertEqual(clipboard.image_meta(**details), "JPEG · 12 KiB")


class MimeTests(unittest.TestCase):
    def test_png_is_detected(self):
        self.assertEqual(clipboard.detect_mime(PNG_1PX), "image/png")

    def test_other_image_signatures(self):
        self.assertEqual(clipboard.detect_mime(b"\xff\xd8\xff\xe0rest"), "image/jpeg")
        self.assertEqual(clipboard.detect_mime(b"GIF89a...."), "image/gif")
        self.assertEqual(clipboard.detect_mime(b"RIFF\x00\x00\x00\x00WEBPVP8 "), "image/webp")

    def test_plain_text_falls_back(self):
        self.assertEqual(clipboard.detect_mime(b"just some text"), "text/plain;charset=utf-8")

    def test_png_dimensions_come_from_the_ihdr_header(self):
        self.assertEqual(clipboard.png_dimensions(PNG_1PX), (1, 1))
        self.assertIsNone(clipboard.png_dimensions(b"not a png"))

    def test_human_size_is_readable(self):
        self.assertEqual(clipboard.human_size(900), "900 B")
        self.assertEqual(clipboard.human_size(1348), "1.3 KiB")
        self.assertEqual(clipboard.human_size(910336), "889 KiB")


class SecretFilterTests(unittest.TestCase):
    def test_private_keys_are_secrets(self):
        self.assertTrue(clipboard.looks_secret(b"-----BEGIN OPENSSH PRIVATE KEY-----\nabc"))
        self.assertTrue(clipboard.looks_secret(b"-----BEGIN PGP MESSAGE-----\nabc"))

    def test_everyday_text_is_not_a_secret(self):
        self.assertFalse(clipboard.looks_secret(b"git status\necho hello"))

    def test_invalid_targets_are_rejected(self):
        with self.assertRaises(ValueError):
            clipboard.resolve_bytes("../../etc/passwd")


class PasteTests(unittest.TestCase):
    def test_terminal_windows_paste_with_ctrl_shift_v(self):
        with patch.dict(os.environ, {"CORVANTIUM_CONFIG_HOME": "/nonexistent"}):
            self.assertEqual(clipboard.shortcut_for({"class": "kitty"}), "ctrl+shift+v")
            self.assertEqual(clipboard.shortcut_for({"class": "Alacritty"}), "ctrl+shift+v")
            self.assertEqual(clipboard.shortcut_for({"class": "firefox"}), "ctrl+v")

    def test_configured_shortcut_overrides_detection(self):
        with tempfile.TemporaryDirectory() as directory:
            config = Path(directory) / "shell" / "settings.json"
            config.parent.mkdir(parents=True)
            config.write_text(json.dumps({"clipboard": {"paste_shortcut": "shift+insert"}}), encoding="utf-8")
            with patch.dict(os.environ, {"CORVANTIUM_CONFIG_HOME": directory}):
                self.assertEqual(clipboard.shortcut_for({"class": "kitty"}), "shift+insert")

    def test_backend_prefers_ydotool(self):
        with patch.dict(os.environ, {"CORVANTIUM_CONFIG_HOME": "/nonexistent"}), \
                patch.object(clipboard, "have", return_value=True), \
                patch.object(clipboard, "ydotool_socket", return_value="/run/user/1000/.ydotool_socket"):
            self.assertEqual(clipboard.injection_backend(), "ydotool")

    def test_backend_falls_back_to_wtype_then_hyprland(self):
        with patch.dict(os.environ, {"CORVANTIUM_CONFIG_HOME": "/nonexistent"}), \
                patch.object(clipboard, "ydotool_socket", return_value=""):
            with patch.object(clipboard, "have", side_effect=lambda name: name == "wtype"):
                self.assertEqual(clipboard.injection_backend(), "wtype")
            with patch.object(clipboard, "have", side_effect=lambda name: name == "hyprctl"):
                self.assertEqual(clipboard.injection_backend(), "hyprland")
            with patch.object(clipboard, "have", return_value=False):
                self.assertEqual(clipboard.injection_backend(), "none")

    def test_unavailable_backend_reports_clearly(self):
        with patch.dict(os.environ, {"CORVANTIUM_CONFIG_HOME": "/nonexistent"}), \
                patch.object(clipboard, "have", return_value=False):
            ok, message = clipboard.inject_shortcut("ctrl+v")

        self.assertFalse(ok)
        self.assertIn("injection", message.lower())

    def test_ydotool_receives_evdev_keycodes(self):
        calls = []

        def fake_run(cmd, data=None, timeout=15):
            calls.append(cmd)
            return 0, b"", b""

        with patch.dict(os.environ, {"CORVANTIUM_CONFIG_HOME": "/nonexistent"}), \
                patch.object(clipboard, "have", return_value=True), \
                patch.object(clipboard, "ydotool_socket", return_value="/tmp/.ydotool_socket"), \
                patch.object(clipboard, "run", side_effect=fake_run):
            ok, message = clipboard.inject_shortcut("ctrl+shift+v")

        self.assertTrue(ok)
        self.assertEqual(message, "")
        self.assertEqual(calls[-1], ["ydotool", "key", "29:1", "42:1", "47:1", "47:0", "42:0", "29:0"])

    def test_paste_restores_focus_before_injecting(self):
        order = []

        def fake_run(cmd, data=None, timeout=15):
            order.append(cmd)
            return 0, b"", b""

        with patch.dict(os.environ, {"CORVANTIUM_CONFIG_HOME": "/nonexistent"}), \
                patch.object(clipboard, "have", return_value=True), \
                patch.object(clipboard, "ydotool_socket", return_value="/tmp/.ydotool_socket"), \
                patch.object(clipboard, "window_for_address", return_value={"class": "kitty"}), \
                patch.object(clipboard, "focused_window", return_value={"class": "kitty"}), \
                patch.object(clipboard, "run", side_effect=fake_run), \
                patch("time.sleep", return_value=None):
            ok, _ = clipboard.paste_into_window("0xabc")

        self.assertTrue(ok)
        self.assertTrue(any(cmd[:2] == ["hyprctl", "dispatch"] and "0xabc" in cmd[2] for cmd in order))
        self.assertEqual(order[-1][0], "ydotool")


class SettingsAndPinTests(unittest.TestCase):
    def test_defaults_apply_when_settings_are_missing(self):
        with tempfile.TemporaryDirectory() as directory, \
                patch.dict(os.environ, {"CORVANTIUM_CONFIG_HOME": directory}):
            settings = clipboard.clipboard_settings()

        self.assertTrue(settings["enabled"])
        self.assertEqual(settings["paste_shortcut"], "auto")
        self.assertEqual(settings["list_limit"], 300)

    def test_user_clipboard_settings_override_defaults(self):
        with tempfile.TemporaryDirectory() as directory:
            config = Path(directory) / "shell" / "settings.json"
            config.parent.mkdir(parents=True)
            config.write_text(json.dumps({"clipboard": {"capture_images": False, "list_limit": 25}}), encoding="utf-8")
            with patch.dict(os.environ, {"CORVANTIUM_CONFIG_HOME": directory}):
                settings = clipboard.clipboard_settings()

        self.assertFalse(settings["capture_images"])
        self.assertEqual(settings["list_limit"], 25)
        self.assertTrue(settings["filter_secrets"])

    def test_pins_roundtrip_and_lead_the_list(self):
        with tempfile.TemporaryDirectory() as directory, \
                patch.dict(os.environ, {"XDG_STATE_HOME": directory}):
            clipboard.write_pins([{
                "pinId": "abc123", "digest": "d", "kind": "text", "mime": "text/plain;charset=utf-8",
                "preview": "pinned line", "meta": "TEXT · 11 B", "bytes": 11, "sourceId": 4, "created": 0,
            }])
            pins = clipboard.read_pins()

            self.assertEqual([pin["pinId"] for pin in pins], ["abc123"])
            mode = oct((clipboard.pins_path().parent).stat().st_mode & 0o777)
            self.assertEqual(mode, "0o700")

        history = [{"key": "h:9", "id": 9, "pinId": None, "kind": "text",
                    "preview": "recent", "meta": "TEXT", "pinned": False, "source": "history"}]
        merged = clipboard.merge_items(history, pins, 10)

        self.assertEqual([item["key"] for item in merged], ["p:abc123", "h:9"])
        self.assertTrue(merged[0]["pinned"])
        self.assertFalse(merged[1]["pinned"])

    def test_watcher_shim_creates_script_in_runtime_dir(self):
        pass

    def test_limit_truncates_merged_items(self):
        pins = [{"pinId": "a", "kind": "text", "preview": "p", "meta": "TEXT"}]
        history = [{"key": f"h:{index}", "id": index, "pinId": None, "kind": "text",
                    "preview": "x", "meta": "TEXT", "pinned": False, "source": "history"}
                   for index in range(5)]

        self.assertEqual(len(clipboard.merge_items(history, pins, 3)), 3)


if __name__ == "__main__":
    unittest.main()
