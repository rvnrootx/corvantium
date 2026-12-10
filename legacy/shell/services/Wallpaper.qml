pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Wallpaper selection and wallpaper-derived palette.
Scope {
    id: root

    property int generation: 0
    property string lastMessage: ""

    readonly property string currentPalettePath: (Quickshell.env("HOME") || "") + "/.local/state/corvantium/palette.json"

    function choose() {
        chooser.exec([Quickshell.shellDir + "/../scripts/corvantium-launch", "wallpaper"]);
    }

    function apply(path) {
        if (!path || path === "")
            return;
        applyProcess.exec([Quickshell.shellDir + "/../scripts/corvantium-system", "wallpaper-set", path]);
    }

    // Recompute the accent pair from the wallpaper in use.
    function refreshPalette() {
        paletteProcess.exec([Quickshell.shellDir + "/../scripts/corvantium-system", "palette"]);
    }

    function retintFromCurrent() {
        root.refreshPalette();
        root.generation = root.generation + 1;
    }

    Process {
        id: chooser
        onExited: root.refreshPalette()
    }

    Process {
        id: applyProcess
        onExited: {
            root.refreshPalette();
            root.generation = root.generation + 1;
        }
    }

    Process {
        id: paletteProcess
        stdout: StdioCollector {
            onStreamFinished: root.lastMessage = text.trim()
        }
    }

    Timer {
        interval: 1500
        running: true
        onTriggered: root.refreshPalette()
    }
}
