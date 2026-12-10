pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import "../Core"

// MPRIS playback plus the existing LRCLIB lyric service.
Scope {
    id: root

    property var player: null
    property var availablePlayers: []

    property string title: ""
    property string artist: ""
    property string album: ""
    property string artUrl: ""
    property string identity: ""
    property real length: 0
    property real position: 0
    property bool playing: false
    property bool canSeek: false

    readonly property bool hasPlayer: player !== null
    readonly property real progress: length > 0 ? Math.max(0, Math.min(1, position / length)) : 0

    // ── Lyrics (existing python service, unchanged interface) ────────────────
    property var lyrics: ({ status: "idle", lines: [], plain: "", message: "" })
    property int lyricOffset: 0
    property string lyricSignature: ""
    readonly property var lyricLines: lyrics.lines || []

    function refresh() {
        const players = Mpris.players.values;
        root.availablePlayers = players;
        let selected = null;
        for (let i = 0; i < players.length; i++) {
            if (players[i].isPlaying) {
                selected = players[i];
                break;
            }
        }
        if (!selected && players.length > 0)
            selected = players[0];

        if (selected !== root.player) {
            root.player = selected;
            root.position = 0;
            if (!selected) {
                root.title = "";
                root.artist = "";
                root.album = "";
                root.artUrl = "";
                root.identity = "";
                root.length = 0;
                root.playing = false;
                root.lyrics = ({ status: "idle", lines: [], plain: "", message: "" });
                root.lyricSignature = "";
                return;
            }
        }
        if (!selected)
            return;

        const signature = [selected.dbusName, selected.trackTitle, selected.trackArtist,
                           selected.trackAlbum, selected.length].join("\u0000");
        root.title = selected.trackTitle || "";
        root.artist = selected.trackArtist || "";
        root.album = selected.trackAlbum || "";
        root.artUrl = selected.trackArtUrl || "";
        root.identity = selected.identity || "";
        root.length = selected.length || 0;
        root.playing = selected.isPlaying === true;
        root.canSeek = selected.canSeek === true || selected.canControl === true;

        if (signature !== root.lyricSignature) {
            root.lyricSignature = signature;
            root.lyricOffset = 0;
            root.lyrics = ({ status: "loading", lines: [], plain: "", message: "" });
            lyricProcess.exec([
                "python3", Quickshell.shellDir + "/services/lyrics.py",
                "--title", root.title, "--artist", root.artist,
                "--album", root.album, "--duration", String(root.length || 0)
            ]);
        }
    }

    function togglePlaying() {
        if (root.player && root.player.canTogglePlaying)
            root.player.togglePlaying();
    }

    function next() {
        if (root.player && root.player.canGoNext)
            root.player.next();
    }

    function previous() {
        if (root.player && root.player.canGoPrevious)
            root.player.previous();
    }

    function seekToSeconds(seconds) {
        if (!root.player || root.length <= 0)
            return;
        const target = Math.max(0, Math.min(root.length, seconds));
        root.position = target;
        try {
            if (typeof root.player.seekTo === "function")
                root.player.seekTo(target);
            else if (typeof root.player.seek === "function")
                root.player.seek(target - (root.player.position || 0));
            else
                root.player.position = target;
        } catch (error) {
            // Player refused the seek; the interpolated position resyncs on the next poll.
        }
    }

    function seekToFraction(fraction) {
        root.seekToSeconds(Math.max(0, Math.min(1, fraction)) * root.length);
    }

    function currentLyricIndex() {
        if (!root.hasPlayer || root.lyricLines.length === 0)
            return -1;
        const at = (root.position + root.lyricOffset / 1000);
        let current = -1;
        for (let i = 0; i < root.lyricLines.length; i++) {
            if (root.lyricLines[i].time > at)
                break;
            current = i;
        }
        return current;
    }

    function currentLyric() {
        const index = root.currentLyricIndex();
        if (index >= 0)
            return root.lyricLines[index].text;
        return "";
    }

    function nextLyric() {
        const index = root.currentLyricIndex();
        if (index >= 0 && index + 1 < root.lyricLines.length)
            return root.lyricLines[index + 1].text;
        return "";
    }

    readonly property string statusLine: {
        if (!root.hasPlayer)
            return "Nothing playing";
        if (root.lyrics.status === "loading")
            return "Listening for lyrics…";
        if (root.currentLyric() !== "")
            return root.currentLyric();
        if (root.lyrics.status === "no-match")
            return root.artist !== "" ? root.artist : "No lyrics for this track";
        return root.artist !== "" ? root.artist : (root.identity !== "" ? root.identity : "Playing");
    }

    Process {
        id: lyricProcess
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.lyrics = JSON.parse(text);
                } catch (error) {
                    root.lyrics = ({ status: "error", lines: [], plain: "", message: "" });
                }
            }
        }
    }

    Timer {
        interval: 2000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }

    // Interpolate between MPRIS position polls so the seek bar stays smooth.
    Timer {
        interval: 250
        running: root.playing
        repeat: true
        onTriggered: {
            if (!root.player)
                return;
            const raw = root.player.position;
            if (typeof raw === "number" && Math.abs(raw - root.position) > 1.4)
                root.position = raw;
            else
                root.position = Math.min(root.length > 0 ? root.length : root.position + 0.25,
                                         root.position + 0.25);
        }
    }

    Timer {
        interval: 4000
        running: root.hasPlayer && root.playing
        repeat: true
        onTriggered: root.refresh()
    }
}
