pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Corvantium design tokens.
//
// Identity: black glass with an ember signal. Surfaces are stacked sheets of
// true-black glass separated by light, not by borders. Ember is the singular
// accent; mint and ice are reserved for live state.
Scope {
    id: theme

    // ── Base material ────────────────────────────────────────────────────────
    readonly property color void0: "#000000"
    readonly property color void1: "#020202"
    readonly property color sheet: "#050505"
    readonly property color sheetRaised: "#090909"
    readonly property color sheetHigh: "#0e0e0e"
    readonly property color hairline: "#1c1c1c"

    // ── Ink ──────────────────────────────────────────────────────────────────
    readonly property color ink: "#f4f6fa"
    readonly property color inkSoft: "#c2c9d6"
    readonly property color inkDim: "#8b93a5"
    readonly property color inkFaint: "#5b6478"

    // ── Signal colours ───────────────────────────────────────────────────────
    property color ember: "#ff7a4d"
    property color emberSoft: "#ffa582"
    readonly property color mint: "#6fe7c4"
    readonly property color ice: "#8fb8ff"
    readonly property color plasma: "#b08cff"
    readonly property color danger: "#ff5d6c"
    readonly property color warning: "#ffc65c"

    // Accent can be re-tinted from the current wallpaper palette.
    property string accentSource: "corvantium"

    readonly property color accent: wallpaperAccent || ember
    readonly property color accentAlt: wallpaperAccentAlt || mint
    readonly property color onAccent: isLight(accent) ? "#12100d" : "#ffffff"

    // ── Typography ───────────────────────────────────────────────────────────
    readonly property string mono: "Iosevka Nerd Font"
    readonly property string sans: "Noto Sans"
    readonly property string numerals: mono

    readonly property int micro: 10
    readonly property int label: 11
    readonly property int body: 13
    readonly property int bodyLarge: 14
    readonly property int title: 18
    readonly property int headline: 23
    readonly property int display: 32
    readonly property int hero: 48

    // ── Spacing ──────────────────────────────────────────────────────────────
    readonly property int s1: 2
    readonly property int s2: 4
    readonly property int s3: 6
    readonly property int s4: 8
    readonly property int s5: 12
    readonly property int s6: 16
    readonly property int s7: 20
    readonly property int s8: 24
    readonly property int s9: 32
    readonly property int s10: 44

    // ── Radii ────────────────────────────────────────────────────────────────
    readonly property int r1: 7
    readonly property int r2: 11
    readonly property int r3: 15
    readonly property int r4: 20
    readonly property int r5: 27
    readonly property int r6: 34
    readonly property int rPill: 999

    // ── Glass recipes ────────────────────────────────────────────────────────
    readonly property color glassTop: Qt.rgba(0, 0, 0, 0.96)
    readonly property color glassBottom: Qt.rgba(0, 0, 0, 0.98)
    readonly property color glassFloatTop: Qt.rgba(0, 0, 0, 0.93)
    readonly property color glassFloatBottom: Qt.rgba(0, 0, 0, 0.97)
    readonly property color rim: Qt.rgba(1, 1, 1, 0.075)
    readonly property color rimLit: Qt.rgba(1, 1, 1, 0.16)
    readonly property color shade: Qt.rgba(0, 0, 0, 0.35)

    // ── Motion preference ────────────────────────────────────────────────────
    property bool reducedMotion: settings.reduced_motion === true || settings.reduce_transparency === true
    property bool solidSurfaces: settings.reduce_transparency === true
    property bool dockEnabled: settings.dock_enabled !== false
    property string clockFormat: settings.time_format === "12h" ? "h:mm" : "HH:mm"
    property bool islandEnabled: settings.island_enabled !== false

    property var settings: ({})
    property string wallpaperAccent: ""
    property string wallpaperAccentAlt: ""
    property string wallpaperPath: ""

    function isLight(color) {
        return (color.r * 0.299 + color.g * 0.587 + color.b * 0.114) > 0.6;
    }

    function tint(color, amount) {
        return Qt.lighter(color, 1 + amount);
    }

    function shade(color, amount) {
        return Qt.darker(color, 1 + amount);
    }

    function alpha(color, value) {
        return Qt.rgba(color.r, color.g, color.b, value);
    }

    function mix(a, b, t) {
        return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t,
                       a.a + (b.a - a.a) * t);
    }

    FileView {
        id: settingsFile
        path: Quickshell.shellDir + "/settings.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: theme.settings = theme.parse(text())
        onLoadFailed: theme.settings = ({})
    }

    FileView {
        id: paletteFile
        path: (Quickshell.env("HOME") || "") + "/.local/state/corvantium/palette.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            const data = theme.parse(text());
            theme.wallpaperAccent = typeof data.accent === "string" ? data.accent : "";
            theme.wallpaperAccentAlt = typeof data.alt === "string" ? data.alt : "";
            theme.wallpaperPath = typeof data.wallpaper === "string" ? data.wallpaper : "";
        }
        onLoadFailed: {
            theme.wallpaperAccent = "";
            theme.wallpaperAccentAlt = "";
        }
    }

    function parse(text) {
        try {
            const data = JSON.parse(text);
            return data && typeof data === "object" ? data : ({});
        } catch (error) {
            return ({});
        }
    }
}
