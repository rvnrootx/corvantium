pragma Singleton

import QtQuick
import Quickshell

// Application catalogue and ranked search over desktop entries.
Scope {
    id: root

    readonly property var entries: {
        const model = DesktopEntries.applications;
        return model && model.values ? model.values : [];
    }

    function score(entry, query) {
        const name = (entry.name || "").toLowerCase();
        const generic = (entry.genericName || "").toLowerCase();
        const comment = (entry.comment || "").toLowerCase();
        if (name === query) return 0;
        if (name.startsWith(query)) return 1;
        if (name.indexOf(query) !== -1) return 2;
        if (generic.indexOf(query) !== -1) return 3;
        if (comment.indexOf(query) !== -1) return 4;
        const words = name.split(/[\s\-_]+/);
        for (let i = 0; i < words.length; i++) {
            if (words[i].startsWith(query)) return 2;
        }
        return -1;
    }

    function search(query, limit) {
        const text = (query || "").trim().toLowerCase();
        const maximum = limit || 8;
        if (text === "")
            return root.frequent(maximum);
        const scored = [];
        const all = root.entries;
        for (let i = 0; i < all.length; i++) {
            const value = root.score(all[i], text);
            if (value >= 0)
                scored.push({ "entry": all[i], "score": value });
        }
        scored.sort((a, b) => {
            if (a.score !== b.score)
                return a.score - b.score;
            return (a.entry.name || "").localeCompare(b.entry.name || "");
        });
        return scored.slice(0, maximum).map(item => item.entry);
    }

    function frequent(limit) {
        const all = root.entries.slice();
        all.sort((a, b) => (a.name || "").localeCompare(b.name || ""));
        return all.slice(0, limit || 8);
    }

    function launch(entry) {
        if (!entry)
            return;
        try {
            entry.execute();
        } catch (error) {
            // Entry may have disappeared since the list was built.
        }
        Ui.closeSurface();
    }

    // Always returns a loadable path or an empty string. Never return the raw
    // icon name: Image resolves a bare name as a file next to the QML file.
    function iconOf(entry, fallback) {
        if (entry && entry.icon) {
            const themed = Quickshell.iconPath(entry.icon, true);
            if (themed !== "")
                return themed;
        }
        const generic = Quickshell.iconPath("application-x-executable", true);
        return generic !== "" ? generic : (fallback || "");
    }
}
