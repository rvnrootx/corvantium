pragma Singleton
import QtQuick
import Quickshell
import qs.modules.common

/**
 * Applies the Hyprland values stored in config.json with `hyprctl keyword`.
 *
 * Nothing is written into ~/.config/hypr, so the compositor config stays untouched.
 * Values are re-applied whenever the shell starts, which happens on every login.
 */
Singleton {
    id: root

    readonly property var map: ({
        gapsIn: "general:gaps_in",
        gapsOut: "general:gaps_out",
        borderSize: "general:border_size",
        rounding: "decoration:rounding",
        blurSize: "decoration:blur:size",
        blurPasses: "decoration:blur:passes",
        shadowRange: "decoration:shadow:range",
        dimStrength: "decoration:dim_strength",
        animations: "animations:enabled"
    })

    function apply(key) {
        const target = root.map[key];
        if (!target)
            return;
        const raw = Config.options?.hyprland?.[key];
        if (raw === undefined || raw === null)
            return;
        const value = typeof raw === "boolean" ? (raw ? "true" : "false") : String(raw);
        Quickshell.execDetached(["hyprctl", "keyword", target, value]);
    }

    function applyAll() {
        for (const key in root.map)
            root.apply(key);
        console.log("[HyprTweaks] Applied stored Hyprland overrides");
    }

    Timer { // Give Hyprland a moment after login before poking it
        interval: 1200
        running: true
        repeat: false
        onTriggered: root.applyAll()
    }
}
