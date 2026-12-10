pragma Singleton

import QtQuick
import Quickshell

// One icon vocabulary for the whole shell. Names are semantic so a glyph can be
// swapped without touching call sites.
Scope {
    id: glyphs

    readonly property var map: ({
        "search": "\u{f0349}",
        "close": "\u{f0156}",
        "check": "\u{f012c}",
        "chevronRight": "\u{f0142}",
        "chevronDown": "\u{f0140}",
        "chevronLeft": "\u{f0141}",
        "wifi": "\u{f05a9}",
        "wifiOff": "\u{f05aa}",
        "bluetooth": "\u{f00af}",
        "volume": "\u{f057e}",
        "volumeMute": "\u{f0581}",
        "microphone": "\u{f036c}",
        "microphoneOff": "\u{f036d}",
        "headphones": "\u{f02cb}",
        "speaker": "\u{f04c3}",
        "battery": "\u{f0079}",
        "batteryCharging": "\u{f0084}",
        "power": "\u{f0425}",
        "brightness": "\u{f00df}",
        "moon": "\u{f0594}",
        "sun": "\u{f0599}",
        "cpu": "\u{f04bc}",
        "memory": "\u{f035b}",
        "download": "\u{f01da}",
        "upload": "\u{f0932}",
        "play": "\u{f040a}",
        "pause": "\u{f03e4}",
        "next": "\u{f04ad}",
        "previous": "\u{f04ae}",
        "music": "\u{f075a}",
        "bell": "\u{f009a}",
        "bellOff": "\u{f009b}",
        "grid": "\u{f0573}",
        "terminal": "\u{f018d}",
        "settings": "\u{f0493}",
        "lock": "\u{f033e}",
        "logout": "\u{f0343}",
        "restart": "\u{f0709}",
        "suspend": "\u{f0904}",
        "camera": "\u{f0100}",
        "trash": "\u{f0a79}",
        "calendar": "\u{f00ed}",
        "clock": "\u{f0954}",
        "layers": "\u{f0328}",
        "window": "\u{f05c7}",
        "folder": "\u{f024b}",
        "globe": "\u{f0ac2}",
        "pin": "\u{f0403}",
        "shield": "\u{f0498}",
        "bolt": "\u{f0e0b}",
        "leaf": "\u{f032a}",
        "gauge": "\u{f029a}",
        "tray": "\u{f0209}",
        "dot": "\u{f111}"
    })

    function get(name) {
        return map[name] !== undefined ? map[name] : map.dot;
    }
}
