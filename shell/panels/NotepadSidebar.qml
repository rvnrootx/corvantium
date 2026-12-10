import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../Core"
import "../services"
import "../components"

// Notepad sidebar, opened with SUPER + A.
//
// The window starts below the reserved 38px band, so the bar stays visible and
// clickable. Its mask covers the band's remainder because a click anywhere
// outside the sheet must close the sidebar; the sheet itself sits on top of
// that dismiss layer.
//
// The editor is the repository's existing notepad: the same plain-text file
// ($XDG_STATE_HOME/corvantium/notepad.txt), the same debounced save, and the
// same load/save lifecycle as quickshell/ii/modules/ii/sidebarLeft/Notepad.qml.
PanelWindow {
    id: win

    readonly property var targetScreen: {
        const screens = Quickshell.screens;
        for (let i = 0; i < screens.length; i++) {
            if (screens[i].name === Ui.focusedScreen)
                return screens[i];
        }
        return screens.length > 0 ? screens[0] : null;
    }

    readonly property string noteDir: (Quickshell.env("XDG_STATE_HOME")
        || ((Quickshell.env("HOME") || "") + "/.local/state")) + "/corvantium"
    readonly property string notePath: win.noteDir + "/notepad.txt"

    property bool closing: false
    property bool dirReady: false
    property bool loaded: false
    property int wordCount: 0

    readonly property int barHeight: 38

    screen: win.targetScreen
    visible: Ui.notepadOpen || win.closing
    color: "transparent"
    exclusiveZone: 0

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    // The bar's own exclusive zone already pushes this surface below the band,
    // so no extra top margin is needed. The sheet keeps an 8px glass gap.

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "corvantium:notepad"
    WlrLayershell.keyboardFocus: Ui.notepadOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    // Input region: the whole area below the bar. The dismiss handler lives
    // here, so the sidebar cannot swallow a click that should close it.
    mask: Region {
        x: 0
        y: 0
        width: win.width
        height: win.height
    }

    function save() {
        if (!win.loaded)
            return;
        noteFile.setText(noteArea.text);
    }

    function close() {
        if (!Ui.notepadOpen && !win.closing)
            return;
        Ui.notepadOpen = false;
        if (Theme.reducedMotion) {
            win.closing = false;
            return;
        }
        win.closing = true;
        slideOut.restart();
    }

    // ── Dismiss layer ────────────────────────────────────────────────────────
    MouseArea {
        anchors.fill: parent
        onClicked: win.close()
    }

    // ── Sheet ────────────────────────────────────────────────────────────────
    Surface {
        id: sheet

        width: Math.min(392, win.width - 24)
        height: win.height - 16
        x: -width - 24
        y: 8
        radius: Theme.r5
        topColor: Theme.glassFloatTop
        bottomColor: Theme.glassFloatBottom
        rimColor: Theme.alpha(Theme.ink, 0.13)

        // A click on the glass must not reach the dismiss layer.
        MouseArea {
            anchors.fill: parent
        }

        Column {
            id: column
            anchors.fill: parent
            anchors.margins: 18
            spacing: 12

            Row {
                width: parent.width
                spacing: 10

                Column {
                    width: parent.width - closeButton.width - 10
                    spacing: 2

                    Text {
                        text: "NOTEPAD"
                        color: Theme.accent
                        font.family: Theme.mono
                        font.pixelSize: Theme.micro
                        font.letterSpacing: 1.8
                        font.bold: true
                    }
                    Text {
                        text: win.loaded
                            ? (win.wordCount + (win.wordCount === 1 ? " word" : " words"))
                            : "Loading…"
                        color: Theme.inkFaint
                        font.family: Theme.sans
                        font.pixelSize: Theme.micro
                    }
                }

                Interactive {
                    id: closeButton
                    width: 26
                    height: 26
                    implicitWidth: 26
                    implicitHeight: 26
                    Accessible.name: "Close notepad"
                    onClicked: win.close()

                    Rectangle {
                        anchors.fill: parent
                        radius: 13
                        color: parent.active ? Theme.alpha(Theme.ink, 0.1) : "transparent"
                    }
                    Glyph { anchors.centerIn: parent; name: "close"; size: 11; tint: Theme.inkDim }
                }
            }

            Rectangle {
                width: parent.width
                height: parent.height - y
                radius: Theme.r2
                color: Theme.alpha(Theme.ink, 0.04)
                border.width: 1
                border.color: noteArea.activeFocus
                    ? Theme.alpha(Theme.accent, 0.35)
                    : Theme.alpha(Theme.ink, 0.08)

                Flickable {
                    id: scroller
                    anchors.fill: parent
                    anchors.margins: 10
                    contentWidth: width
                    contentHeight: noteArea.implicitHeight
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    TextArea.flickable: TextArea {
                        id: noteArea
                        width: scroller.width
                        placeholderText: "Write anything. It saves itself."
                        placeholderTextColor: Theme.inkFaint
                        color: Theme.ink
                        font.family: Theme.sans
                        font.pixelSize: Theme.bodyLarge
                        wrapMode: TextEdit.Wrap
                        selectByMouse: true
                        persistentSelection: true
                        background: null
                        padding: 0
                        onTextChanged: {
                            if (!win.loaded)
                                return;
                            const trimmed = text.trim();
                            win.wordCount = trimmed === "" ? 0 : trimmed.split(/\s+/).length;
                            saveDebounce.restart();
                        }
                    }

                    ScrollBar.vertical: ScrollBar {}
                }
            }
        }
    }

    // ── Motion ───────────────────────────────────────────────────────────────
    NumberAnimation {
        id: slideIn
        target: sheet
        property: "x"
        to: 8
        duration: Motion.base
        easing.type: Motion.outQuint
    }

    NumberAnimation {
        id: slideOut
        target: sheet
        property: "x"
        to: -sheet.width - 24
        duration: Motion.quick
        easing.type: Motion.inOutCurve
        onFinished: win.closing = false
    }

    onVisibleChanged: {
        if (visible) {
            win.closing = false;
            if (Theme.reducedMotion) {
                sheet.x = 8;
                return;
            }
            sheet.x = -sheet.width - 24;
            slideIn.restart();
            noteArea.forceActiveFocus();
        } else {
            sheet.x = -sheet.width - 24;
        }
    }

    Connections {
        target: Ui
        function onNotepadOpenChanged() {
            if (Ui.notepadOpen)
                focusTimer.restart();
        }
    }

    Timer {
        id: focusTimer
        interval: 60
        onTriggered: noteArea.forceActiveFocus()
    }

    Shortcut {
        sequence: "Escape"
        enabled: Ui.notepadOpen
        onActivated: win.close()
    }

    // ── Persistence ──────────────────────────────────────────────────────────
    Timer {
        id: saveDebounce
        interval: 600
        repeat: false
        onTriggered: win.save()
    }

    Process {
        id: mkdirProc
        running: true
        command: ["mkdir", "-p", win.noteDir]
        onExited: win.dirReady = true
    }

    FileView {
        id: noteFile
        path: win.dirReady ? Qt.resolvedUrl(win.notePath) : ""
        watchChanges: false
        onLoaded: {
            noteArea.text = noteFile.text();
            win.loaded = true;
            const trimmed = noteArea.text.trim();
            win.wordCount = trimmed === "" ? 0 : trimmed.split(/\s+/).length;
        }
        onLoadFailed: error => {
            if (error === FileViewError.FileNotFound) {
                noteFile.setText("");
                win.loaded = true;
                return;
            }
            console.log("[Notepad] Could not load notes: " + error);
            win.loaded = true;
        }
    }
}
