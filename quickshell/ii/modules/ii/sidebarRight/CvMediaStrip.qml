import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions

// Compact now-playing row for the control centre: cover, title, transport.
Rectangle {
    id: root

    readonly property var player: MprisController.activePlayer

    visible: root.player !== null
    implicitHeight: 46
    radius: Appearance.boxy ? 6 : 10
    color: ColorUtils.applyAlpha(Appearance.colors.colOnLayer0, 0.04)
    border.width: 1
    border.color: ColorUtils.applyAlpha(Appearance.colors.colOnLayer0, 0.07)
    clip: true

    RowLayout {
        anchors {
            fill: parent
            leftMargin: 6
            rightMargin: 6
        }
        spacing: 8

        Rectangle {
            Layout.alignment: Qt.AlignVCenter
            implicitWidth: 34
            implicitHeight: 34
            radius: Appearance.boxy ? 4 : 7
            color: ColorUtils.applyAlpha(Appearance.colors.colOnLayer0, 0.08)

            StyledImage {
                anchors.fill: parent
                source: root.player?.trackArtUrl ?? ""
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: false
                visible: source.toString() !== ""
            }
            MaterialSymbol {
                anchors.centerIn: parent
                visible: (root.player?.trackArtUrl ?? "") === ""
                text: "music_note"
                iconSize: 16
                color: Appearance.colors.colSubtext
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0

            StyledText {
                Layout.fillWidth: true
                text: StringUtils.cleanMusicTitle(root.player?.trackTitle ?? "") || Translation.tr("Nothing playing")
                font.pixelSize: Appearance.font.pixelSize.smaller
                font.weight: Font.Medium
                color: Appearance.colors.colOnLayer0
                elide: Text.ElideRight
                maximumLineCount: 1
            }
            StyledText {
                Layout.fillWidth: true
                text: root.player?.trackArtist ?? ""
                font.pixelSize: Appearance.font.pixelSize.smallest
                color: Appearance.colors.colSubtext
                elide: Text.ElideRight
                maximumLineCount: 1
            }
        }

        MaterialSymbol {
            Layout.alignment: Qt.AlignVCenter
            text: (root.player?.isPlaying ?? false) ? "pause" : "play_arrow"
            iconSize: 20
            color: Appearance.colors.colOnLayer0
            MouseArea {
                anchors.fill: parent
                anchors.margins: -6
                cursorShape: Qt.PointingHandCursor
                onClicked: root.player?.togglePlaying()
            }
        }
        MaterialSymbol {
            Layout.alignment: Qt.AlignVCenter
            text: "skip_next"
            iconSize: 20
            color: Appearance.colors.colSubtext
            MouseArea {
                anchors.fill: parent
                anchors.margins: -6
                cursorShape: Qt.PointingHandCursor
                onClicked: root.player?.next()
            }
        }
    }
}
