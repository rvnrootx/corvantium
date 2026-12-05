pragma ComponentBehavior: Bound
import qs.modules.common
import qs.modules.common.models
import qs.modules.common.widgets
import qs.services
import qs.modules.common.functions
import Qt5Compat.GraphicalEffects
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris

// Compact, opaque media card shown under the bar when the strip is clicked.
Item { // Player instance
    id: root
    property MprisPlayer player: null
    property var artUrl: player?.trackArtUrl
    property string artDownloadLocation: Directories.coverArt
    property string artFileName: Qt.md5(artUrl)
    property string artFilePath: `${artDownloadLocation}/${artFileName}`
    property bool downloaded: false
    property real radius: Appearance.rounding.normal
    property bool showBackground: true
    property list<real> visualizerPoints: []
    signal artActivated

    property color artDominantColor: ColorUtils.mix((colorQuantizer?.colors[0] ?? Appearance.colors.colPrimary), Appearance.colors.colPrimaryContainer, 0.8) || Appearance.m3colors.m3secondaryContainer
    property string displayedArtFilePath: root.downloaded ? Qt.resolvedUrl(artFilePath) : ""

    readonly property real trackLength: player?.length ?? 0
    readonly property real trackPosition: player?.position ?? 0
    readonly property color cardColor: ColorUtils.applyAlpha(ColorUtils.mix(Appearance.colors.colLayer0, "#000000", 0.35), 0.985)
    readonly property color titleColor: Appearance.colors.colOnLayer0
    readonly property color subtextColor: ColorUtils.applyAlpha(Appearance.colors.colOnLayer0, 0.6)
    readonly property color accentColor: Appearance.colors.colPrimary

    property QtObject blendedColors: AdaptedMaterialScheme {
        color: artDominantColor
    }

    Timer { // Force update for revision
        running: root.player?.playbackState == MprisPlaybackState.Playing
        interval: Config.options.resources.updateInterval
        repeat: true
        onTriggered: {
            root.player.positionChanged()
        }
    }

    onArtFilePathChanged: {
        if (!root.artUrl || root.artUrl.length === 0) {
            root.artDominantColor = Appearance.m3colors.m3secondaryContainer
            return;
        }

        // Binding does not work in Process
        coverArtDownloader.targetFile = root.artUrl
        coverArtDownloader.artFilePath = root.artFilePath
        // Download
        root.downloaded = false
        coverArtDownloader.running = true
    }

    Process { // Cover art downloader
        id: coverArtDownloader
        property string targetFile: root.artUrl
        property string artFilePath: root.artFilePath
        command: [ "bash", "-c", `[ -f ${artFilePath} ] || curl -4 -sSL '${targetFile}' -o '${artFilePath}'` ]
        onExited: (exitCode, exitStatus) => {
            root.downloaded = true
        }
    }

    ColorQuantizer {
        id: colorQuantizer
        source: root.displayedArtFilePath
        depth: 0 // 2^0 = 1 color
        rescaleSize: 1 // Rescale to 1x1 pixel for faster processing
    }

    function formatTime(seconds) {
        const total = Math.max(0, Math.floor(Number(seconds) || 0));
        return Math.floor(total / 60) + ":" + String(total % 60).padStart(2, "0");
    }

    function seekToFraction(fraction) {
        if (!root.player || !(root.trackLength > 0))
            return;
        root.player.position = Math.max(0, Math.min(1, fraction)) * root.trackLength;
    }

    component ControlButton: Item {
        id: button
        property string icon: ""
        property real iconSize: 22
        property real size: 32
        property bool filled: false
        property color background: "transparent"
        property color textColor: root.titleColor
        signal activated

        implicitWidth: size
        implicitHeight: size
        opacity: enabled ? 1 : 0.3

        Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: button.filled ? "#F2F2F2" : (controlHover.hovered ? ColorUtils.applyAlpha(root.titleColor, 0.12) : "transparent")
            Behavior on color {
                animation: Appearance.animation.elementMoveFast.colorAnimation.createObject(this)
            }
        }

        MaterialSymbol {
            anchors.centerIn: parent
            text: button.icon
            iconSize: button.iconSize
            fill: 1
            color: button.filled ? "#101010" : button.textColor
        }

        HoverHandler {
            id: controlHover
            cursorShape: Qt.PointingHandCursor
        }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton
            onClicked: button.activated()
        }
    }

    Rectangle { // Card background
        id: background
        anchors.fill: parent
        radius: root.radius
        color: root.cardColor
        border.width: root.showBackground ? 1 : 0
        border.color: ColorUtils.applyAlpha(root.titleColor, 0.08)
        opacity: root.showBackground ? 1 : 0

        layer.enabled: true
        layer.effect: OpacityMask {
            maskSource: Rectangle {
                width: background.width
                height: background.height
                radius: background.radius
            }
        }
    }

    ColumnLayout {
        anchors {
            fill: parent
            margins: 12
        }
        spacing: 8

        RowLayout { // Art, track and visualizer
            Layout.fillWidth: true
            spacing: 12

            Rectangle { // Cover art
                id: artBackground
                implicitWidth: 52
                implicitHeight: 52
                radius: 11
                color: ColorUtils.transparentize(root.subtextColor, 0.8)

                layer.enabled: true
                layer.effect: OpacityMask {
                    maskSource: Rectangle {
                        width: artBackground.width
                        height: artBackground.height
                        radius: artBackground.radius
                    }
                }

                StyledImage {
                    id: mediaArt
                    anchors.fill: parent
                    source: root.displayedArtFilePath
                    fillMode: Image.PreserveAspectCrop
                    cache: false
                    antialiasing: true
                    asynchronous: true
                }

                MaterialSymbol {
                    anchors.centerIn: parent
                    visible: root.displayedArtFilePath === ""
                    text: "music_note"
                    iconSize: 24
                    color: root.subtextColor
                }

                MouseArea { // Clicking the cover art opens the player
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton
                    cursorShape: Qt.PointingHandCursor
                    hoverEnabled: true
                    onPressed: mouse => mouse.accepted = true
                    onClicked: {
                        mouse.accepted = true;
                        root.artActivated();
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                spacing: 2

                StyledText {
                    Layout.fillWidth: true
                    text: StringUtils.cleanMusicTitle(root.player?.trackTitle) || Translation.tr("Untitled")
                    color: root.titleColor
                    font.pixelSize: Appearance.font.pixelSize.small
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                    maximumLineCount: 1
                }

                StyledText {
                    Layout.fillWidth: true
                    text: root.player?.trackArtist || ""
                    color: root.subtextColor
                    font.pixelSize: Appearance.font.pixelSize.smaller
                    elide: Text.ElideRight
                    maximumLineCount: 1
                }
            }

            MaterialSymbol {
                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                text: root.player?.isPlaying ? "graphic_eq" : "equalizer"
                iconSize: 22
                color: root.subtextColor
            }
        }

        RowLayout { // Seek
            Layout.fillWidth: true
            spacing: 10

            StyledText {
                Layout.preferredWidth: 34
                text: root.formatTime(root.trackPosition)
                color: root.subtextColor
                font.pixelSize: Appearance.font.pixelSize.smallest
            }

            Item {
                id: seekRoot
                Layout.fillWidth: true
                implicitHeight: 14

                property real dragProgress: -1
                readonly property real shownProgress: dragProgress >= 0
                    ? dragProgress
                    : (root.trackLength > 0 ? Math.max(0, Math.min(1, root.trackPosition / root.trackLength)) : 0)

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width
                    height: 4
                    radius: 2
                    color: ColorUtils.applyAlpha(root.titleColor, 0.18)
                }

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width * seekRoot.shownProgress
                    height: 4
                    radius: 2
                    color: root.titleColor
                }

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    x: Math.max(0, Math.min(parent.width - width, parent.width * seekRoot.shownProgress - width / 2))
                    width: 9
                    height: 9
                    radius: width / 2
                    color: root.titleColor
                    visible: seekHover.hovered || seekRoot.dragProgress >= 0
                }

                HoverHandler {
                    id: seekHover
                    cursorShape: Qt.PointingHandCursor
                }

                MouseArea {
                    anchors {
                        fill: parent
                        topMargin: -6
                        bottomMargin: -6
                    }
                    acceptedButtons: Qt.LeftButton
                    enabled: root.trackLength > 0 && (root.player?.canSeek ?? false)
                    function fractionAt(x) {
                        return Math.max(0, Math.min(1, x / Math.max(1, seekRoot.width)));
                    }
                    onPressed: (mouse) => seekRoot.dragProgress = fractionAt(mouse.x)
                    onPositionChanged: (mouse) => {
                        if (pressed)
                            seekRoot.dragProgress = fractionAt(mouse.x);
                    }
                    onReleased: (mouse) => {
                        if (seekRoot.dragProgress >= 0)
                            root.seekToFraction(seekRoot.dragProgress);
                        seekRoot.dragProgress = -1;
                    }
                }
            }

            StyledText {
                Layout.preferredWidth: 34
                horizontalAlignment: Text.AlignRight
                text: "-" + root.formatTime(Math.max(0, root.trackLength - root.trackPosition))
                color: root.subtextColor
                font.pixelSize: Appearance.font.pixelSize.smallest
            }
        }

        RowLayout { // Transport
            Layout.fillWidth: true
            Layout.topMargin: 2
            spacing: 26
            Layout.alignment: Qt.AlignHCenter

            ControlButton {
                Layout.alignment: Qt.AlignVCenter
                icon: "skip_previous"
                iconSize: 24
                enabled: root.player?.canGoPrevious ?? false
                onActivated: root.player?.previous()
            }

            ControlButton {
                Layout.alignment: Qt.AlignVCenter
                icon: root.player?.isPlaying ? "pause" : "play_arrow"
                iconSize: 22
                size: 38
                filled: true
                enabled: root.player?.isPlaying
                    ? (root.player?.canPause ?? false)
                    : (root.player?.canPlay ?? false)
                onActivated: root.player?.togglePlaying()
            }

            ControlButton {
                Layout.alignment: Qt.AlignVCenter
                icon: "skip_next"
                iconSize: 24
                enabled: root.player?.canGoNext ?? false
                onActivated: root.player?.next()
            }
        }
    }
}
