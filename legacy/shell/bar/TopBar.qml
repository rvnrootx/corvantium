import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import "../Core"
import "../services"
import "../components"
import "../island"

// The reserved top strip.
//
// One surface reserves the band and hosts both floating clusters, so window
// placement never collides with them and no click is stolen from an
// application (the exclusive zone keeps windows out of the band entirely).
//
// geometry
// --------
// The reserved band is the Surface sheet itself. Two items own the band's
// left and right halves: the workspace constellation and the status cluster.
// Their anchors and margins are pure layout, so the clusters track the band
// over every output size and scale.
//
// The mask is the cluster content instead of the window bounds, so the clip
// region is the content the user can actually reach. The exclusive zone
// stays tracked by the implicit height: it tells the compositor to keep
// windows out of the 38px reserved strip.
//
// layer-shell
// -----------
// Same as the island: WrlLayer.Top, namespace corvantium:bar,
// exclusiveZone tracks the reported band height, and the Surface sheet owns
// the clip region.
Variants {
    model: Quickshell.screens

    PanelWindow {
        id: win

        required property var modelData

        // COSMIC coexistence. COSMIC's own panel already reserves the top edge,
        // so the compositor stacks this surface below it; placement stays
        // compositor-driven and no offset is assumed. cosmic_panel_margin is an
        // optional manual nudge for sessions that need one.
        readonly property bool cosmicSession: (Quickshell.env("XDG_SESSION_DESKTOP") || "").indexOf("COSMIC") !== -1
        readonly property int cosmicTopMargin: cosmicSession && Theme.settings.cosmic_panel_margin !== undefined
            ? Number(Theme.settings.cosmic_panel_margin)
            : 0

        screen: modelData
        visible: Ui.barVisible
        color: "transparent"
        implicitHeight: 38
        exclusiveZone: visible ? 38 : 0

        // The band spans the output. Without these the surface is content-sized
        // and the compositor centres it instead of placing it against the edge.
        anchors {
            top: true
            left: true
            right: true
        }
        margins.top: win.cosmicTopMargin

        // Only the two clusters take input. Masking the whole band made the
        // bar swallow every click aimed at the centred island pill, leaving
        // the island visually present but completely unresponsive.
        mask: Region {
            Region { item: workspaceCluster }
            Region { item: barPill }
            Region { item: statusCluster }
        }

        Item {
            id: clusterContent

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            height: parent.height

            // The expanded island owns the band; the clusters step aside so
            // they never draw over the island sheet.
            opacity: Ui.islandExpanded ? 0 : 1
            Behavior on opacity {
                NumberAnimation { duration: Motion.quick; easing.type: Motion.outCurve }
            }

            WorkspaceCluster {
                id: workspaceCluster
                anchors.left: parent.left
                anchors.leftMargin: 10
                anchors.verticalCenter: parent.verticalCenter
            }

            // Compact island pill, hosted in the bar (non-expanding).
            Item {
                id: barPill
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.verticalCenter: parent.verticalCenter
                implicitWidth: pillRow.width + 16
                implicitHeight: 30
                width: implicitWidth
                height: 30

                opacity: Ui.islandExpanded ? 0 : 1
                Behavior on opacity {
                    NumberAnimation { duration: Motion.quick; easing.type: Motion.outCurve }
                }

                Surface {
                    anchors.fill: parent
                    radius: 15
                    flat: true
                }

                Row {
                    id: pillRow
                    anchors.centerIn: parent
                    spacing: 8

                    Item {
                        id: signalDot
                        width: 20
                        height: 20
                        anchors.verticalCenter: parent.verticalCenter

                        ClippingRectangle {
                            anchors.fill: parent
                            radius: 6
                            color: Theme.sheetHigh
                            visible: Media.hasPlayer

                            Image {
                                id: pillArt
                                anchors.fill: parent
                                source: Media.artUrl
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                cache: true
                                visible: status === Image.Ready
                            }

                            Glyph {
                                anchors.centerIn: parent
                                name: "music"
                                size: 11
                                tint: Theme.inkSoft
                                visible: pillArt.status !== Image.Ready
                            }
                        }

                        Rectangle {
                            visible: !Media.hasPlayer
                            anchors.centerIn: parent
                            width: 6
                            height: 6
                            radius: 3
                            color: Media.playing ? Theme.accent : Theme.inkFaint

                            SequentialAnimation on opacity {
                                running: Media.playing && !Theme.reducedMotion
                                loops: Animation.Infinite
                                NumberAnimation { to: 0.35; duration: 900; easing.type: Easing.InOutSine }
                                NumberAnimation { to: 1.0; duration: 900; easing.type: Easing.InOutSine }
                            }
                        }
                    }

                    Text {
                        id: primaryText
                        anchors.verticalCenter: parent.verticalCenter
                        text: {
                            if (Media.hasPlayer) {
                                const name = Media.title !== "" ? Media.title
                                    : (Media.identity !== "" ? Media.identity : "Playing");
                                return Media.artist !== "" ? name + "  ·  " + Media.artist : name;
                            }
                            if (Notify.unread > 0)
                                return Notify.unread + " unread";
                            const date = new Date();
                            return Fmt.greeting(date) + " · " + Fmt.clock(date);
                        }
                        color: Media.hasPlayer ? Theme.ink : Theme.inkDim
                        font.family: Theme.sans
                        font.pixelSize: Theme.label
                        font.weight: Font.Medium
                        elide: Text.ElideRight
                        maximumLineCount: 1
                        width: Math.min(260, implicitWidth)
                    }

                    SpectrumBars {
                        visible: Media.playing && Spectrum.bars.length > 0
                        width: 22
                        height: 12
                        bars: 4
                        accent: Theme.accent
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Rectangle {
                        visible: Notify.unread > 0
                        width: badgeRow.width + 12
                        height: 18
                        radius: 9
                        color: Theme.alpha(Theme.ember, 0.18)
                        anchors.verticalCenter: parent.verticalCenter

                        Row {
                            id: badgeRow
                            anchors.centerIn: parent
                            spacing: 3
                            Glyph { name: "bell"; size: 9; tint: Theme.ember; anchors.verticalCenter: parent.verticalCenter }
                            Text {
                                text: Notify.unread
                                color: Theme.ember
                                font.family: Theme.mono
                                font.pixelSize: Theme.micro
                                font.bold: true
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }
                    }
                }
            }

            StatusCluster {
                id: statusCluster
                anchors.right: parent.right
                anchors.rightMargin: 10
                anchors.verticalCenter: parent.verticalCenter
            }
        }

        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "corvantium:bar"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        // Keep the surface in the compositor's active window group for the
        // whole time it is visible so the band is never removed while the
        // user switches to another surface.
        onVisibleChanged: {
            // Layer-shell surfaces don't need window activation management
        }
    }
}
