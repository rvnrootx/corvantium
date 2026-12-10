import QtQuick
import Quickshell
import Quickshell.Widgets
import "../Core"
import "../services"
import "../components"

// Island page: media player, cover art, transport and synced lyrics.
Item {
    id: page

    property bool active: true
    opacity: active ? 1 : 0
    enabled: active

    Behavior on opacity {
        NumberAnimation { duration: Motion.quick; easing.type: Motion.outCurve }
    }

    // ── Artwork and identity ─────────────────────────────────────────────────
    ClippingRectangle {
        id: art
        width: 92
        height: 92
        radius: 20
        color: Theme.sheetHigh

        Image {
            id: artImage
            anchors.fill: parent
            source: Media.artUrl
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: true
            visible: artImage.status === Image.Ready
        }

        Rectangle {
            anchors.fill: parent
            visible: artImage.status !== Image.Ready
            gradient: Gradient {
                GradientStop { position: 0.0; color: Theme.alpha(Theme.accent, 0.30) }
                GradientStop { position: 1.0; color: Theme.alpha(Theme.plasma, 0.12) }
            }

            Glyph {
                anchors.centerIn: parent
                name: "music"
                size: 30
                tint: Theme.inkSoft
            }
        }
    }

    Column {
        id: mediaColumn
        anchors.left: art.right
        anchors.leftMargin: 16
        anchors.right: parent.right
        anchors.top: parent.top
        spacing: 8

        Column {
            width: parent.width
            spacing: 1

            Text {
                width: parent.width
                text: Media.hasPlayer
                    ? (Media.title !== "" ? Media.title
                        : (Media.identity !== "" ? Media.identity : "Untitled"))
                    : "Nothing playing"
                color: Theme.ink
                font.family: Theme.sans
                font.pixelSize: Theme.title
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }

            Text {
                width: parent.width
                text: Media.hasPlayer
                    ? (Media.artist !== "" ? Media.artist
                        : (Media.album !== "" ? Media.album
                            : (Media.identity !== "" ? Media.identity : "Unknown artist")))
                    : "Start a player that speaks MPRIS"
                color: Theme.inkDim
                font.family: Theme.sans
                font.pixelSize: Theme.body
                elide: Text.ElideRight
            }
        }

        Row {
            spacing: 2

            component Transport: Interactive {
                id: control
                property string glyph: "play"
                property int glyphSize: 16
                property bool highlighted: false
                width: 30
                height: 30
                implicitWidth: 30
                implicitHeight: 30

                Rectangle {
                    anchors.fill: parent
                    radius: width / 2
                    color: control.highlighted ? Theme.alpha(Theme.accent, 0.16)
                                               : (control.active ? Theme.alpha(Theme.ink, 0.08) : "transparent")
                    Behavior on color { ColorAnimation { duration: Motion.instant } }
                }
                Glyph {
                    anchors.centerIn: parent
                    name: control.glyph
                    size: control.glyphSize
                    tint: control.highlighted ? Theme.accent
                        : (control.enabled ? Theme.ink : Theme.inkFaint)
                }
            }

            Transport {
                glyph: "previous"
                enabled: Media.hasPlayer && Media.player.canGoPrevious
                opacity: enabled ? 1 : 0.4
                onClicked: Media.previous()
            }
            Transport {
                glyph: Media.playing ? "pause" : "play"
                glyphSize: 18
                highlighted: true
                enabled: Media.hasPlayer && Media.player.canTogglePlaying
                opacity: enabled ? 1 : 0.4
                onClicked: Media.togglePlaying()
            }
            Transport {
                glyph: "next"
                enabled: Media.hasPlayer && Media.player.canGoNext
                opacity: enabled ? 1 : 0.4
                onClicked: Media.next()
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                leftPadding: 8
                text: Fmt.duration(Media.position) + " / "
                    + (Media.length > 0 ? Fmt.duration(Media.length) : "--:--")
                color: Theme.inkFaint
                font.family: Theme.mono
                font.pixelSize: Theme.micro
            }
        }
    }

    Fader {
        id: seek
        anchors.left: art.right
        anchors.leftMargin: 16
        anchors.right: parent.right
        anchors.top: art.bottom
        anchors.topMargin: 6
        value: Media.position
        from: 0
        to: Math.max(1, Media.length)
        accent: Theme.accent
        interactive: Media.hasPlayer && Media.length > 0
        showKnob: true
        onMoved: seconds => Media.seekToSeconds(seconds)
    }

    // ── Lyrics ───────────────────────────────────────────────────────────────
    Item {
        id: lyricBox
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: seek.bottom
        anchors.topMargin: 10
        anchors.bottom: parent.bottom
        clip: true

        readonly property var lines: Media.lyricLines
        readonly property bool synced: lines.length > 0
        readonly property string plainText: Media.lyrics.plain || ""
        readonly property bool hasPlain: plainText.trim() !== ""
        readonly property int currentIndex: Media.currentLyricIndex()
        readonly property int rowHeight: 26
        readonly property real targetOffset: synced
            ? Math.max(0, Math.min(Math.max(0, lyricColumn.height - height),
                currentIndex * rowHeight + rowHeight / 2 - height / 2))
            : 0

        Flickable {
            id: lyricFlick
            anchors.fill: parent
            visible: lyricBox.synced
            clip: true
            contentWidth: width
            contentHeight: lyricColumn.height
            interactive: false
            boundsBehavior: Flickable.StopAtBounds

            contentY: lyricBox.targetOffset

            Behavior on contentY {
                enabled: !Theme.reducedMotion
                NumberAnimation { duration: Motion.slow; easing.type: Motion.outQuint }
            }

            Column {
                id: lyricColumn
                width: lyricFlick.width
                spacing: 0

                Repeater {
                    model: Media.lyricLines

                    delegate: Text {
                        id: lyricLine
                        required property var modelData
                        required property int index

                        readonly property bool current: index === lyricBox.currentIndex

                        width: lyricColumn.width
                        height: lyricBox.rowHeight
                        text: modelData.text
                        color: current ? Theme.mint
                            : (index < lyricBox.currentIndex ? Theme.inkFaint : Theme.inkDim)
                        font.family: Theme.mono
                        font.pixelSize: current ? Theme.body : Theme.label
                        font.weight: current ? Font.DemiBold : Font.Normal
                        verticalAlignment: Text.AlignVCenter
                        elide: Text.ElideRight
                        maximumLineCount: 1

                        Behavior on color {
                            ColorAnimation { duration: Motion.quick }
                        }
                    }
                }
            }
        }

        // Plain lyrics fallback, shown when the track has text but no timings.
        Flickable {
            id: plainFlick
            anchors.fill: parent
            visible: !lyricBox.synced && lyricBox.hasPlain
            clip: true
            contentWidth: width
            contentHeight: plainTextItem.implicitHeight
            boundsBehavior: Flickable.StopAtBounds

            Text {
                id: plainTextItem
                width: plainFlick.width
                text: lyricBox.plainText
                color: Theme.inkDim
                font.family: Theme.sans
                font.pixelSize: Theme.body
                wrapMode: Text.WordWrap
            }

            WheelHandler {
                onWheel: event => {
                    const limit = Math.max(0, plainFlick.contentHeight - plainFlick.height);
                    plainFlick.contentY = Math.max(0, Math.min(limit,
                        plainFlick.contentY - event.angleDelta.y / 2));
                }
            }
        }

        // Explicit empty states, so "nothing found" never looks like a bug.
        Column {
            anchors.centerIn: parent
            width: parent.width
            spacing: 2
            visible: !lyricBox.synced && !lyricBox.hasPlain
            opacity: visible ? 1 : 0

            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: {
                    if (!Media.hasPlayer)
                        return "No track to follow";
                    if (Media.lyrics.status === "loading")
                        return "Listening for lyrics…";
                    if (Media.lyrics.status === "no-match")
                        return "No lyrics found for this track";
                    if (Media.lyrics.status === "offline" || Media.lyrics.status === "error")
                        return "Lyrics service unreachable";
                    if (Media.lyrics.status === "metadata-missing")
                        return "This track has no title or artist";
                    return "No lyrics found for this track";
                }
                color: Theme.inkFaint
                font.family: Theme.sans
                font.pixelSize: Theme.body
                elide: Text.ElideRight
            }
            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                visible: Media.hasPlayer && Media.lyrics.status === "no-match"
                text: "The island shows plain lyrics when only text is available"
                color: Theme.inkFaint
                font.family: Theme.sans
                font.pixelSize: Theme.micro
                elide: Text.ElideRight
            }
        }

        // Soft edges: the lyric column fades instead of being cut off.
        Rectangle {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: 10
            visible: lyricBox.synced
            gradient: Gradient {
                GradientStop { position: 0.0; color: Theme.sheetRaised }
                GradientStop { position: 1.0; color: "transparent" }
            }
            opacity: 0.9
        }
    }
}
