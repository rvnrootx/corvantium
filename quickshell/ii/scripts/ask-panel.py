#!/usr/bin/env python3
"""Corvantium Brave Ask panel.

Quickshell 0.3.2 as packaged here has no web view, so the page lives in its own
frameless, see-through QtWebEngine window. It covers exactly the rectangle of
the notepad card, and its sheet slides in from the left edge in the same way.

Usage:
    ask-panel.py URL WIDTH SLIDE GAP

WIDTH is the width of the panel. GAP is the screen gap the shell uses. The place
on screen comes from the notepad layer surface (quickshell:sidebarLeft), so the
two panels always sit in the same spot.

Close with Escape, the close button, SUPER + O, or SUPER + A. When the shell
asks it to close (SIGUSR1) the sheet slides out first, then the window goes away.
"""

import json
import os
import signal
import socket
import subprocess
import sys

from PySide6.QtCore import (
    QEasingCurve,
    QPoint,
    QPropertyAnimation,
    QRect,
    QSocketNotifier,
    Qt,
    QTimer,
    QUrl,
)
from PySide6.QtGui import QGuiApplication, QPainterPath, QRegion, QShortcut, QKeySequence
from PySide6.QtWebEngineCore import QWebEnginePage, QWebEngineProfile, QWebEngineSettings
from PySide6.QtWebEngineWidgets import QWebEngineView
from PySide6.QtWidgets import QApplication, QFrame, QHBoxLayout, QLabel, QPushButton, QVBoxLayout, QWidget

DEFAULT_URL = "https://search.brave.com/ask"
HEADER_HEIGHT = 34
SLIDE_MS = 190
CORNER = 10


def dispatch(what: str) -> None:
    subprocess.Popen(["hyprctl", "dispatch", what],
                     stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def state_dir() -> str:
    base = os.environ.get("XDG_STATE_HOME") or os.path.expanduser("~/.local/state")
    path = os.path.join(base, "corvantium", "ask")
    os.makedirs(path, exist_ok=True)
    return path


def notepad_rect(gap: int, width: int):
    """Screen rectangle of the notepad card, from the layer surface itself."""
    try:
        out = subprocess.check_output(["hyprctl", "layers", "-j"], text=True)
        data = json.loads(out)
    except Exception:
        return None
    for monitor in data.values():
        for level in (monitor.get("levels") or {}).values():
            for layer in level or []:
                if layer.get("namespace") == "quickshell:sidebarLeft":
                    return (
                        gap,
                        int(layer["y"]) + gap,
                        width,
                        max(200, int(layer["h"]) - gap * 2),
                    )
    return None


class Sheet(QFrame):
    """The sheet that slides in. Rounded mask so it matches the notepad card."""

    def __init__(self, parent: QWidget) -> None:
        super().__init__(parent)
        self.setObjectName("sheet")
        self.setAttribute(Qt.WA_StyledBackground, True)
        self.setStyleSheet("""
            QFrame#sheet {
                background-color: #1e1e1e;
                border: 1px solid rgba(255, 255, 255, 0.10);
                border-radius: 10px;
            }
            QPushButton {
                background-color: rgba(255, 255, 255, 0.06);
                border: 1px solid rgba(255, 255, 255, 0.10);
                border-radius: 8px;
                padding: 2px 9px;
                color: #cfcfcf;
            }
            QPushButton:hover { background-color: rgba(255, 255, 255, 0.12); }
            QLabel#title { color: #9a9a9a; font-size: 11px; letter-spacing: 1px; }
        """)

    def resizeEvent(self, event) -> None:  # noqa: N802 (Qt naming)
        super().resizeEvent(event)
        path = QPainterPath()
        path.addRoundedRect(0, 0, self.width(), self.height(), CORNER, CORNER)
        self.setMask(QRegion(path.toFillPolygon().toPolygon()))


class AskPanel(QWidget):
    def __init__(self, url: str, x: int, y: int, width: int, height: int, animate: bool) -> None:
        super().__init__()
        self.animate = animate
        self.place = (x, y, width, height)
        self.setWindowTitle("Corvantium Ask")
        self.setWindowFlags(Qt.FramelessWindowHint | Qt.Window)
        self.setAttribute(Qt.WA_TranslucentBackground, True)

        self.sheet = Sheet(self)

        profile = QWebEngineProfile("corvantium-ask", self)
        profile.setPersistentStoragePath(state_dir())
        profile.setCachePath(os.path.join(state_dir(), "cache"))
        profile.setPersistentCookiesPolicy(QWebEngineProfile.ForcePersistentCookies)

        self.view = QWebEngineView(self.sheet)
        self.view.setFocusPolicy(Qt.StrongFocus)
        self.view.setPage(QWebEnginePage(profile, self.view))
        self.view.setContextMenuPolicy(Qt.NoContextMenu)
        self.view.settings().setAttribute(QWebEngineSettings.PlaybackRequiresUserGesture, False)
        self.view.setUrl(QUrl(url))

        header = QWidget(self.sheet)
        header.setFixedHeight(HEADER_HEIGHT)
        layout = QHBoxLayout(header)
        layout.setContentsMargins(12, 4, 10, 4)
        layout.setSpacing(8)

        title = QLabel("BRAVE ASK", header)
        title.setObjectName("title")
        layout.addWidget(title)
        layout.addStretch(1)

        close_button = QPushButton("✕", header)
        close_button.setToolTip("Close the panel")
        close_button.clicked.connect(self.closePanel)
        layout.addWidget(close_button)

        root = QVBoxLayout(self.sheet)
        root.setContentsMargins(0, 0, 0, 0)
        root.setSpacing(0)
        root.addWidget(header)
        root.addWidget(self.view, 1)

        self.slide = QPropertyAnimation(self.sheet, b"pos", self)
        self.slide.setDuration(SLIDE_MS if animate else 0)
        self.slide.setEasingCurve(QEasingCurve.OutCubic)

        QShortcut(QKeySequence("Escape"), self, activated=self.closePanel)
        self.view.loadFinished.connect(self.focusSearchField)
        self.setFixedSize(width, height)

    def focusSearchField(self, ok: bool) -> None:
        if not ok:
            return
        self.view.page().runJavaScript(
            "(() => { const f = document.querySelector('input, textarea, [contenteditable=\"true\"]');"
            " if (f) { f.focus(); return true; } return false; })()"
        )

    def slideIn(self) -> None:
        self.sheet.setGeometry(QRect(-self.width(), 0, self.width(), self.height()))
        self.slide.stop()
        self.slide.setStartValue(QPoint(-self.width(), 0))
        self.slide.setEndValue(QPoint(0, 0))
        self.slide.start()

    def closePanel(self) -> None:
        """Leave the screen, then the shell reports the panel closed."""
        if self.animate:
            self.slide.stop()
            self.slide.setStartValue(self.sheet.pos())
            self.slide.setEndValue(QPoint(-self.width(), 0))
            self.slide.finished.connect(self.close)
            self.slide.start()
            QTimer.singleShot(SLIDE_MS + 120, self.close)
        else:
            self.close()

    def closeEvent(self, event) -> None:  # noqa: N802 (Qt naming)
        dispatch('hl.dsp.global("quickshell:askPanelClosed")')
        super().closeEvent(event)

    def showEvent(self, event) -> None:  # noqa: N802 (Qt naming)
        super().showEvent(event)
        # Wayland clients cannot place themselves; ask Hyprland for the exact spot
        # of the notepad card before the sheet starts to move.
        x, y = self.place[0], self.place[1]
        dispatch('hl.dsp.window.move({ window = "class:^(corvantium-ask)$", x = %d, y = %d })'
                 % (x, y))
        self.sheet.setGeometry(QRect(0, 0, self.width(), self.height()))
        self.slideIn()
        self.view.setFocus(Qt.OtherFocusReason)
        QTimer.singleShot(1200, lambda: self.view.setFocus(Qt.OtherFocusReason))
        # The shell puts the notepad away only once this window is up.
        QTimer.singleShot(60, lambda: dispatch(
            'hl.dsp.global("quickshell:askPanelShown")'))


def main() -> int:
    url = sys.argv[1] if len(sys.argv) > 1 else DEFAULT_URL
    width = int(sys.argv[2]) if len(sys.argv) > 2 else 445
    animate = (sys.argv[3] if len(sys.argv) > 3 else "1") != "0"
    gap = int(sys.argv[4]) if len(sys.argv) > 4 else 5

    QGuiApplication.setApplicationName("Corvantium Ask")
    QApplication.setApplicationDisplayName("Corvantium Ask")
    app = QApplication(sys.argv[:1])
    app.setApplicationName("Corvantium Ask")
    # Sets the Wayland app_id so the Hyprland rule can float and place the panel.
    app.setDesktopFileName("corvantium-ask")

    screen = QGuiApplication.primaryScreen().size()
    rect = notepad_rect(gap, width) or (gap, gap, width, max(200, screen.height() - gap * 2))

    # Python signal handlers only run when the interpreter gets control, and
    # the idle Qt event loop never gives it control. A socketpair wakes the
    # interpreter so SIGUSR1 and SIGTERM run their handlers instead of being
    # ignored until the shell has to SIGKILL the panel.
    wakeup_in, wakeup_out = socket.socketpair()
    wakeup_in.setblocking(False)
    wakeup_out.setblocking(False)
    signal.set_wakeup_fd(wakeup_out.fileno())
    wakeup_notifier = QSocketNotifier(wakeup_in.fileno(), QSocketNotifier.Type.Read)

    def drain_wakeup(*_args):
        try:
            wakeup_in.recv(64)
        except BlockingIOError:
            pass

    wakeup_notifier.activated.connect(drain_wakeup)

    panel = AskPanel(url, *rect, animate)
    panel.show()

    def slide_out(*_args):
        panel.closePanel()

    def stop(*_args):
        dispatch('hl.dsp.global("quickshell:askPanelClosed")')
        os._exit(0)

    signal.signal(signal.SIGUSR1, slide_out)
    signal.signal(signal.SIGTERM, stop)
    signal.signal(signal.SIGINT, stop)

    return app.exec()


if __name__ == "__main__":
    sys.exit(main())
