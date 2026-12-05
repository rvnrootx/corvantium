pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Mpris
import qs
import qs.services
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets

// Dynamic-island media widget: a compact strip sitting flush with the top bar.
// It stays small until clicked, then expands downward with the seek controls.
Variants {
    model: Quickshell.screens

    PanelWindow {
        id: panel
        required property ShellScreen modelData
        screen: modelData
        anchors {
            top: true
            left: true
            right: true
        }
        // Stick flush with the top edge so the island reads as part of the bar.
        // It must not slide when the volume OSD appears; only click expands it.
        margins.top: 0
        implicitHeight: panel.player !== null ? island.implicitHeight : 0
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.namespace: "quickshell:mediaIsland"
        mask: Region { item: island }

        // Pick from live players only: a player that just quit can linger in
        // the controller's trackedPlayer, which would leave a stale card behind.
        readonly property MprisPlayer player: {
            const players = MprisController.players;
            if (!players || players.length === 0)
                return null;
            const playing = players.find(candidate => candidate.isPlaying);
            if (playing)
                return playing;
            const active = MprisController.activePlayer;
            if (active && players.indexOf(active) !== -1)
                return active;
            return players[0];
        }

        property string lyricKey: ""
        property var lyricLines: []
        property real playbackPosition: 0
        property bool expanded: false

        property string favoriteKey: ""
        property bool favorite: false

        readonly property color cardColor: ColorUtils.applyAlpha(ColorUtils.mix("#000000", Appearance.m3colors.m3background, 0.06), 0.94)
        readonly property color textColor: "#F7F7F7"
        readonly property color subtextColor: "#9E9E9E"
        readonly property color accentColor: Appearance.colors.colPrimary

        readonly property real trackLength: player?.length ?? 0
        readonly property string trackTitle: StringUtils.cleanMusicTitle(player?.trackTitle) || ""
        readonly property string trackArtist: player?.trackArtist ?? ""

        readonly property string sourceName: {
            if (!panel.player)
                return "";
            const name = (panel.player.dbusName ?? "").toLowerCase();
            if (name.includes("spotify"))
                return "Spotify";
            if (name.includes("mpv"))
                return "mpv";
            if (name.includes("vlc"))
                return "VLC";
            if (name.includes("celluloid"))
                return "Celluloid";
            if (name.includes("haruna"))
                return "Haruna";
            if (name.includes("firefox") || name.includes("chromium")
                    || name.includes("chrome") || name.includes("brave")
                    || name.includes("edge") || name.includes("browser"))
                return "Browser";
            const match = (panel.player.dbusName ?? "").match(/MediaPlayer2\.([^.]+)/);
            if (!match)
                return "";
            const part = match[1];
            return part.charAt(0).toUpperCase() + part.slice(1);
        }

        // Browsers and video players rarely expose lyrics, so fall back to the
        // title as the caption line for whatever they are playing.
        readonly property bool videoLike: {
            const name = (player?.dbusName ?? "").toLowerCase();
            return name.includes("browser") || name.includes("vlc") || name.includes("mpv")
                || name.includes("celluloid") || name.includes("haruna")
                || /\.(mp4|mkv|webm|mov|avi)$/i.test(player?.trackTitle ?? "");
        }

        readonly property int currentLyricIndex: {
            if (!panel.player || panel.lyricLines.length === 0)
                return -1;
            let index = -1;
            for (let i = 0; i < panel.lyricLines.length; i++) {
                if (panel.lyricLines[i].time > panel.playbackPosition)
                    break;
                index = i;
            }
            return index;
        }

        readonly property string currentLyric: currentLyricIndex >= 0
            ? (panel.lyricLines[currentLyricIndex].text ?? "")
            : ""

        readonly property string caption: currentLyric !== ""
            ? currentLyric
            : (videoLike ? trackTitle : "")

        readonly property string artUrl: player?.trackArtUrl ?? ""

        function formatTime(seconds) {
            const total = Math.max(0, Math.floor(Number(seconds) || 0));
            return Math.floor(total / 60) + ":" + String(total % 60).padStart(2, "0");
        }

        function refreshLyrics() {
            if (!panel.player) {
                panel.lyricKey = "";
                panel.lyricLines = [];
                return;
            }
            const key = [
                panel.player.dbusName,
                panel.player.trackTitle,
                panel.player.trackArtist,
                panel.player.trackAlbum,
                panel.player.length
            ].join("\u0000");
            if (key === panel.lyricKey)
                return;
            panel.lyricKey = key;
            panel.lyricLines = [];
            if (!panel.player.trackTitle || !panel.player.trackArtist)
                return;
            lyricProcess.exec([
                "python3", Quickshell.shellDir + "/services/lyrics.py",
                "--title", panel.player.trackTitle,
                "--artist", panel.player.trackArtist,
                "--album", panel.player.trackAlbum || "",
                "--duration", String(panel.player.length || 0)
            ]);
        }

        function seekToFraction(fraction) {
            if (!panel.player || !(panel.trackLength > 0))
                return;
            panel.player.position = Math.max(0, Math.min(1, fraction)) * panel.trackLength;
            panel.playbackPosition = panel.player.position;
        }

        function cycleLoop() {
            if (!panel.player || !panel.player.loopSupported)
                return;
            const state = panel.player.loopState;
            panel.player.loopState = state === MprisLoopState.None
                ? MprisLoopState.Track
                : (state === MprisLoopState.Track ? MprisLoopState.Playlist : MprisLoopState.None);
        }

        Process {
            id: lyricProcess
            stdout: StdioCollector {
                onStreamFinished: {
                    try {
                        const payload = JSON.parse(text);
                        panel.lyricLines = payload.lines || [];
                    } catch (error) {
                        panel.lyricLines = [];
                    }
                }
            }
        }

        Timer {
            interval: 250
            running: panel.player !== null
            repeat: true
            triggeredOnStart: true
            onTriggered: {
                panel.playbackPosition = panel.player?.position ?? 0;
                panel.refreshLyrics();
            }
        }

        // Reset state when the active player changes.
        Connections {
            target: panel
            function onPlayerChanged() {
                panel.expanded = false;
                panel.favorite = false;
                panel.favoriteKey = "";
            }
        }

        Rectangle {
            id: island
            anchors {
                top: parent.top
                horizontalCenter: parent.horizontalCenter
            }
            visible: panel.player !== null
            width: panel.expanded ? 620 : 580
            implicitHeight: content.implicitHeight + 18
            radius: 26
            color: panel.cardColor
            border.width: 1
            border.color: "#14FFFFFF"

            Behavior on width {
                NumberAnimation {
                    duration: 240
                    easing.type: Easing.OutCubic
                }
            }
            Behavior on implicitHeight {
                NumberAnimation {
                    duration: 240
                    easing.type: Easing.OutCubic
                }
            }

            // Swallow clicks outside the controls to toggle the island.
            MouseArea {
                id: toggleArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: panel.expanded = !panel.expanded
            }

            ColumnLayout {
                id: content
                anchors {
                    fill: parent
                    margins: 9
                }
                spacing: 8

                RowLayout { // Track header
                    Layout.fillWidth: true
                    spacing: 12

                    Item { // Album art
                        Layout.preferredWidth: 46
                        Layout.preferredHeight: 46

                        Rectangle {
                            anchors.fill: parent
                            radius: 12
                            color: "#1C1C1C"
                            visible: artImage.source.toString() === ""
                        }

                        MaterialSymbol {
                            anchors.centerIn: parent
                            text: "music_note"
                            iconSize: 22
                            color: "#B3FFFFFF"
                            visible: artImage.source.toString() === ""
                        }

                        Image {
                            id: artImage
                            anchors.fill: parent
                            source: panel.artUrl
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            visible: source.toString() !== ""
                            layer.enabled: true
                            layer.effect: OpacityMask {
                                maskSource: Item {
                                    width: artImage.width
                                    height: artImage.height
                                    Rectangle {
                                        anchors.fill: parent
                                        radius: 12
                                    }
                                }
                            }
                        }
                    }

                    ColumnLayout { // Title / artist / source + lyric
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignVCenter
                        spacing: 3

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 0

                            StyledText {
                                Layout.maximumWidth: 160
                                text: panel.trackTitle || Translation.tr("No media")
                                color: panel.textColor
                                font.pixelSize: Appearance.font.pixelSize.small
                                font.weight: Font.DemiBold
                                elide: Text.ElideRight
                                maximumLineCount: 1
                            }

                            StyledText {
                                Layout.maximumWidth: 100
                                visible: panel.trackArtist !== ""
                                text: " · " + panel.trackArtist
                                color: panel.subtextColor
                                font.pixelSize: Appearance.font.pixelSize.smallie
                                elide: Text.ElideRight
                                maximumLineCount: 1
                            }

                            StyledText {
                                Layout.maximumWidth: 84
                                visible: panel.sourceName !== ""
                                text: " · " + panel.sourceName
                                color: panel.subtextColor
                                font.pixelSize: Appearance.font.pixelSize.smallie
                                elide: Text.ElideRight
                                maximumLineCount: 1
                            }

                            Item { Layout.fillWidth: true }
                        }

                        StyledText {
                            id: lyricText
                            Layout.fillWidth: true
                            text: panel.caption !== "" ? panel.caption : " "
                            color: panel.caption !== "" ? panel.accentColor : panel.subtextColor
                            font.pixelSize: Appearance.font.pixelSize.smallie
                            font.weight: panel.caption !== "" ? Font.Medium : Font.Normal
                            elide: Text.ElideRight
                            maximumLineCount: 1

                            Behavior on opacity {
                                NumberAnimation {
                                    duration: 180
                                    easing.type: Easing.OutCubic
                                }
                            }
                        }
                    }

                    RowLayout { // Playback controls
                        Layout.alignment: Qt.AlignVCenter
                        spacing: 2

                        component CtrlButton: Item {
                            id: button
                            property string icon: ""
                            property real iconSize: 22
                            property real size: 30
                            property bool active: false
                            property color activeColor: panel.accentColor
                            property color iconColor: button.active ? button.activeColor : "#E9E9E9"
                            property color background: "transparent"
                            signal activated

                            implicitWidth: size
                            implicitHeight: size
                            opacity: enabled ? 1 : 0.32

                            Rectangle {
                                anchors.fill: parent
                                radius: width / 2
                                color: button.background !== "transparent" ? button.background : (hover.hovered ? "#1AFFFFFF" : "transparent")
                            }

                            MaterialSymbol {
                                anchors.centerIn: parent
                                text: button.icon
                                iconSize: button.iconSize
                                fill: button.active ? 1 : 0
                                color: button.iconColor
                            }

                            HoverHandler {
                                id: hover
                                cursorShape: Qt.PointingHandCursor
                            }

                            MouseArea {
                                anchors.fill: parent
                                acceptedButtons: Qt.LeftButton
                                onClicked: button.activated()
                            }
                        }

                        CtrlButton {
                            icon: "skip_previous"
                            iconSize: 20
                            enabled: panel.player?.canGoPrevious ?? false
                            onActivated: panel.player?.previous()
                        }

                        CtrlButton {
                            icon: panel.player?.isPlaying ? "pause" : "play_arrow"
                            iconSize: 22
                            size: 34
                            background: "#F2F2F2"
                            iconColor: "#101010"
                            enabled: panel.player?.isPlaying
                                ? (panel.player?.canPause ?? false)
                                : (panel.player?.canPlay ?? false)
                            onActivated: panel.player?.togglePlaying()
                        }

                        CtrlButton {
                            icon: "skip_next"
                            iconSize: 20
                            enabled: panel.player?.canGoNext ?? false
                            onActivated: panel.player?.next()
                        }

                        CtrlButton {
                            icon: (panel.player?.loopState ?? MprisLoopState.None) === MprisLoopState.Playlist
                                ? "repeat_one" : "repeat"
                            active: (panel.player?.loopState ?? MprisLoopState.None) !== MprisLoopState.None
                            visible: panel.player?.loopSupported ?? false
                            onActivated: panel.cycleLoop()
                        }

                        CtrlButton {
                            icon: panel.favorite ? "star" : "star_border"
                            iconSize: 20
                            active: panel.favorite
                            activeColor: panel.accentColor
                            onActivated: {
                                if (panel.favoriteKey === (panel.trackTitle + panel.trackArtist)) {
                                    panel.favorite = !panel.favorite;
                                } else {
                                    panel.favoriteKey = panel.trackTitle + panel.trackArtist;
                                    panel.favorite = true;
                                }
                            }
                        }
                    }
                }

                RowLayout { // Seek bar (expanded only)
                    Layout.fillWidth: true
                    spacing: 10
                    visible: panel.expanded
                    opacity: panel.expanded ? 1 : 0

                    Behavior on opacity {
                        NumberAnimation {
                            duration: 180
                            easing.type: Easing.OutCubic
                        }
                    }

                    StyledText {
                        Layout.preferredWidth: 38
                        text: panel.formatTime(panel.playbackPosition)
                        color: panel.subtextColor
                        font.pixelSize: Appearance.font.pixelSize.smaller
                    }

                    SeekBar {
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignVCenter
                        progress: panel.trackLength > 0
                            ? Math.max(0, Math.min(1, panel.playbackPosition / panel.trackLength))
                            : 0
                        enabled: panel.trackLength > 0 && (panel.player?.canSeek ?? false)
                        onSeekRequested: (fraction) => panel.seekToFraction(fraction)
                    }

                    StyledText {
                        Layout.preferredWidth: 38
                        horizontalAlignment: Text.AlignRight
                        text: "-" + panel.formatTime(Math.max(0, panel.trackLength - panel.playbackPosition))
                        color: panel.subtextColor
                        font.pixelSize: Appearance.font.pixelSize.smaller
                    }
                }
            }

            // Seek bar: flat track, accent fill, small handle on hover/drag
            component SeekBar: Item {
                id: seekRoot
                implicitHeight: 18

                property real progress: 0
                property real dragProgress: -1
                readonly property real shownProgress: dragProgress >= 0 ? dragProgress : progress
                signal seekRequested(real fraction)

                function fractionAt(x) {
                    return Math.max(0, Math.min(1, x / Math.max(1, seekRoot.width)));
                }

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width
                    height: 4
                    radius: 2
                    color: "#33FFFFFF"
                }

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width * seekRoot.shownProgress
                    height: 4
                    radius: 2
                    color: seekRoot.enabled ? panel.accentColor : panel.subtextColor
                }

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    x: Math.max(0, Math.min(parent.width - width, parent.width * seekRoot.shownProgress - width / 2))
                    width: 10
                    height: 10
                    radius: 5
                    color: panel.textColor
                    visible: seekHover.hovered || seekRoot.dragProgress >= 0
                }

                HoverHandler {
                    id: seekHover
                    cursorShape: Qt.PointingHandCursor
                }

                MouseArea {
                    anchors {
                        fill: parent
                        topMargin: -8
                        bottomMargin: -8
                    }
                    acceptedButtons: Qt.LeftButton
                    enabled: seekRoot.enabled
                    onPressed: (mouse) => seekRoot.dragProgress = seekRoot.fractionAt(mouse.x)
                    onPositionChanged: (mouse) => {
                        if (pressed)
                            seekRoot.dragProgress = seekRoot.fractionAt(mouse.x);
                    }
                    onReleased: (mouse) => {
                        if (seekRoot.dragProgress >= 0)
                            seekRoot.seekRequested(seekRoot.dragProgress);
                        seekRoot.dragProgress = -1;
                    }
                }
            }
        }

        // Fade each new lyric line in instead of snapping
        Connections {
            target: panel
            function onCurrentLyricChanged() {
                lyricText.opacity = 0;
                Qt.callLater(() => lyricText.opacity = 1);
            }
        }
    }
}
