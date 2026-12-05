import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions
import qs.services

SgPage {
    id: root
    title: "Wallpaper"
    subtitle: "Full-screen artwork and the palette that is generated from it"

    readonly property var images: (Wallpapers.wallpapers ?? []).filter(path => Images.isValidImageByName(path))

    Component.onCompleted: Wallpapers.generateThumbnail("normal")

    SgCard {
        title: "Library"
        hint: FileUtils.parentDirectory(Wallpapers.effectiveDirectory)

        Flow {
            Layout.fillWidth: true
            property int columns: Math.max(2, Math.floor(root.width / 150))
            spacing: 8

            Repeater {
                model: root.images.slice(0, 48)

                Rectangle {
                    id: tile
                    required property string modelData
                    readonly property string fileName: modelData.split("/").pop()

                    width: Math.floor((root.width - 56 - (parent.spacing * (parent.columns - 1))) / parent.columns)
                    height: Math.round(width * 0.62)
                    radius: 10
                    color: ColorUtils.applyAlpha(Appearance.colors.colOnLayer0, 0.06)
                    border.width: 1
                    border.color: tileHover.hovered
                        ? Appearance.colors.colPrimary
                        : ColorUtils.applyAlpha(Appearance.colors.colOnLayer0, 0.10)
                    clip: true

                    ThumbnailImage {
                        anchors.fill: parent
                        sourcePath: tile.modelData
                        fillMode: Image.PreserveAspectCrop
                        cache: false
                        asynchronous: true
                        generateThumbnail: false
                    }

                    StyledText {
                        anchors {
                            left: parent.left
                            right: parent.right
                            bottom: parent.bottom
                            margins: 6
                        }
                        visible: tileHover.hovered
                        text: tile.fileName
                        elide: Text.ElideMiddle
                        font.pixelSize: Appearance.font.pixelSize.smallest
                        color: "white"
                        style: Text.Outline
                    }

                    HoverHandler {
                        id: tileHover
                        cursorShape: Qt.PointingHandCursor
                    }

                    MouseArea {
                        anchors.fill: parent
                        onClicked: Wallpapers.select(tile.modelData)
                    }
                }
            }
        }

        StyledText {
            Layout.fillWidth: true
            Layout.topMargin: 8
            visible: root.images.length === 0
            text: "No images in " + FileUtils.parentDirectory(Wallpapers.effectiveDirectory)
            font.pixelSize: Appearance.font.pixelSize.smallest
            color: Appearance.colors.colSubtext
        }
    }

    SgCard {
        title: "Actions"

        SgRow {
            label: "Browse folders"
            description: "Opens the full wallpaper selector"

            SgButton {
                label: "Open"
                onActivated: Quickshell.execDetached(["qs", "-c", "ii", "ipc", "call", "wallpaperSelector", "toggle"])
            }
        }

        SgRow {
            label: "Random wallpaper"
            description: "Picks one from the current folder"

            SgButton {
                label: "Shuffle"
                onActivated: Wallpapers.randomFromCurrentFolder()
            }
        }

        SgRow {
            label: "Use the system file dialog"
            description: "Pick a file with the desktop's own chooser instead of the shell selector"

            SgToggle {
                checked: Config.options.wallpaperSelector.useSystemFileDialog
                onToggled: Config.options.wallpaperSelector.useSystemFileDialog = checked
            }
        }
    }
}
