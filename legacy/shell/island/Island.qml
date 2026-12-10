import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import "../Core"
import "../services"
import "../components"

// Corvantium's Dynamic Island.
//
// A compact signal pill that opens into a contextual surface. The pill is a
// fixed 34px band at the top of the layer window; the expanded body grows
// below it. The layer surface is masked to the compact row so the desktop
// underneath keeps its input.
//
// geometry
// --------
//   body = expanded                              body = compact row
//   ┌──────────────────────────┐
//   │   expanded body          │  34px pill, anchored to parent.top
//   ├──────────────────────────┤  (continuous with the body above)
//   │   compact row            │
//   └──────────────────────────┘
//
// The expanded sheet keeps its own width/height; `anchors.top` with a margin
// of 46 places its top edge exactly 46px below the window top, which is the
// pill height (34) plus a 12px glass gap. The mask is the compact row, so the
// layer surface never clips the expanded body to the pill's bounding box.
//
// layer-shell
// -----------
// Same layer as the reserved strip: WlrLayer.Top, namespace corvantium:island.
// The window spans the whole output and reserves nothing: the bar already
// reserves the 38px band the pill sits in, and a second exclusive zone would
// stack this surface underneath the bar. The explicit anchors exist so the
// window covers the output instead of being centred on its content.
Variants {
    model: Quickshell.screens

    PanelWindow {
        id: win

        required property var modelData

        readonly property bool activeScreen: Ui.focusedScreen === ""
            ? modelData === Quickshell.screens[0]
            : modelData.name === Ui.focusedScreen

        screen: modelData
        visible: Theme.islandEnabled && win.activeScreen && !Ui.overviewOpen
        color: "transparent"
        // The bar owns the reserved top band and the island draws inside it.
        // -1 means "place me at the edge and ignore other exclusive zones";
        // 0 still lets the compositor stack this surface below the bar.
        exclusiveZone: -1

        // Spans the whole output.
        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "corvantium:island"
        // On-demand, not on-demand-only-when-expanded: the compositor decides
        // whether to hand over the keyboard at the moment of the press, so a
        // surface that still advertises None when the opening click lands never
        // receives focus for that click (cosmic-comp's behaviour, observed with
        // WAYLAND_DEBUG). Advertising OnDemand while the pointer is on the pill
        // makes the click that opens the island count. OnDemand never takes the
        // keyboard by itself, so idle hover costs nothing.
        // Hyprland only routes pointer clicks to a layer surface that advertises
        // on-demand keyboard interactivity, and the surface must already say so
        // when the opening click lands. Hover is therefore required; OnDemand
        // does not grab the keyboard by itself, so idle hover costs nothing.
        WlrLayershell.keyboardFocus: (Ui.islandExpanded || body.hovered)
            ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

        // The mask is the input region. Bind its geometry directly rather than
        // naming an item: the region must grow with the expanded sheet, or the
        // compositor keeps the original pill-sized input area and every control
        // below the 38px band falls through to the window underneath.
        mask: Region {
            x: inputArea.x
            y: inputArea.y
            width: inputArea.width
            height: inputArea.height
        }

        Item {
            id: inputArea
            anchors.top: parent.top
            anchors.horizontalCenter: parent.horizontalCenter
            width: body.width
            height: body.expanded ? body.height : 38
        }

        function dispatchWorkspace(number) {
            if (Hyprland.focusedWorkspace && Hyprland.focusedWorkspace.id === number)
                return;
        }

        Item {
            id: body

            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top

            readonly property bool expanded: Ui.islandExpanded
            readonly property real expandedWidth: Math.min(668, win.width - 96)

            readonly property real sheetRadius: expanded ? 30 : height / 2

            // The pill fills the reserved 38px band so it can carry a track
            // line and one lyric line. The expanded height is the sheet plus
            // the pill and the 12px glass gap.
            width: expanded ? expandedWidth
                : (Media.hasPlayer
                    ? (hoverHandler.hovered ? 380 : 360)
                    : (hoverHandler.hovered ? 300 : 280))
            height: expanded ? expandedBody.implicitHeight + 50 : 38

            Behavior on width {
                NumberAnimation { duration: Motion.base; easing.type: Motion.outQuint }
            }
            Behavior on height {
                NumberAnimation { duration: Motion.base; easing.type: Motion.outQuint }
            }

            // The pill and the expanded sheet share one glass body. Without it
            // the island's text floats directly over the application below.
            Surface {
                anchors.fill: parent
                radius: body.sheetRadius
            }

            HoverHandler {
                id: hoverHandler
                cursorShape: Qt.PointingHandCursor
            }
            readonly property bool hovered: hoverHandler.hovered

            // Hover opens the island briefly; leaving closes it unless pinned.
            Timer {
                id: collapseTimer
                interval: 900
                onTriggered: {
                    if (!hoverHandler.hovered && !Ui.islandPinned)
                        Ui.collapseIsland();
                }
            }

            // Diagnostics for focus delivery; inert unless CORVANTIUM_DEBUG_FOCUS=1.
            readonly property bool debugFocus: Quickshell.env("CORVANTIUM_DEBUG_FOCUS") === "1"

            Connections {
                target: islandKeys
                function onActiveFocusChanged() {
                    if (body.debugFocus)
                        console.log("[island-focus] activeFocus=" + islandKeys.activeFocus
                            + " expanded=" + Ui.islandExpanded + " visible=" + win.visible);
                }
            }

            onExpandedChanged: {
                if (!expanded)
                    collapseTimer.stop();
                if (debugFocus)
                    console.log("[island-focus] expanded=" + expanded
                        + " activeFocus=" + islandKeys.activeFocus
                        + " visible=" + win.visible
                        + " keyboardFocus=" + (expanded ? "OnDemand" : "None"));
            }

            Connections {
                target: hoverHandler
                function onHoveredChanged() {
                    if (!hoverHandler.hovered && Ui.islandExpanded && !Ui.islandPinned)
                        collapseTimer.restart();
                }
            }

            // ── Expanded body ────────────────────────────────────────────────
            // Anchored to the top of the window with a margin of 46px: the
            // 34px pill plus a 12px gap. The sheet has no other anchor, so
            // it is a normal flowed sheet that shares the window's masked
            // region; the mask is the compact row, not the body, so nothing
            // outside the pill is ever drawn or sampled.
            Item {
                id: expandedBody
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.topMargin: 50
                anchors.leftMargin: 20
                anchors.rightMargin: 20
                implicitHeight: detail.implicitHeight
                opacity: body.expanded ? 1 : 0
                visible: opacity > 0.01

                Behavior on opacity {
                    NumberAnimation { duration: Motion.quick; easing.type: Motion.outCurve }
                }

                IslandExpanded {
                    id: detail
                    width: parent.width
                }
            }

            // ── Compact row (pill) ───────────────────────────────────────────
            Item {
                id: compactRow

                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: 14
                anchors.rightMargin: 12
                height: 38

                // Album art doubles as the pill's leading icon; the idle dot
                // only appears when nothing is playing.
                Item {
                    id: signalDot
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    width: 20
                    height: 20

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

                // Two lines while a player is present: identity on top, the
                // current lyric underneath. The pill is still the compact
                // surface; the expanded sheet carries the full lyric context.
                Column {
                    id: primary
                    anchors.left: signalDot.right
                    anchors.leftMargin: 8
                    anchors.right: indicators.left
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 0

                    Text {
                        width: parent.width
                        // Track identity, not the live lyric.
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
                        font.pixelSize: body.expanded ? Theme.body : Theme.label
                        font.weight: Font.Medium
                        elide: Text.ElideRight
                        maximumLineCount: 1
                    }

                    Text {
                        width: parent.width
                        visible: Media.hasPlayer && text !== ""
                        text: Media.currentLyric()
                        color: Media.playing ? Theme.mint : Theme.inkFaint
                        font.family: Theme.mono
                        font.pixelSize: Theme.micro
                        elide: Text.ElideRight
                        maximumLineCount: 1
                    }
                }

                Row {
                    id: indicators
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8

                    // Real spectrum, only while audio is flowing.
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

                    Interactive {
                        width: 18
                        height: 18
                        implicitWidth: 18
                        implicitHeight: 18
                        visible: body.expanded
                        onClicked: Ui.collapseIsland()

                        Rectangle {
                            anchors.fill: parent
                            radius: 9
                            color: parent.active ? Theme.alpha(Theme.ink, 0.1) : "transparent"
                        }
                        Glyph {
                            anchors.centerIn: parent
                            name: "chevronDown"
                            size: 11
                            tint: Theme.inkDim
                            rotation: 180
                        }
                    }
                }

                TapHandler {
                    acceptedButtons: Qt.LeftButton
                    onTapped: {
                        if (body.expanded)
                            Ui.collapseIsland();
                        else {
                            Ui.islandExpanded = true;
                            Ui.islandPinned = true;
                        }
                    }
                }

                TapHandler {
                    acceptedButtons: Qt.RightButton
                    onTapped: Ui.openSurface("control")
                }
            }

            // ── Keyboard surface (island owns focus) ─────────────────────────
            // A FocusScope owns the island's keyboard handling. Focus is driven
            // from the expanded state instead of a `focus` binding, because
            // forceActiveFocus() writes the focus property and would break such
            // a binding; onExpandedChanged is the single place that applies it.
            FocusScope {
                id: islandKeys
                anchors.fill: parent
                // Focus follows the sheet. It is never forced: forcing it made
                // the island keep the on-demand keyboard grab after closing.
                focus: body.expanded

                Item {
                    id: keyTarget
                    anchors.fill: parent
                    focus: true

                    Keys.onPressed: event => {
                        if (body.debugFocus) {
                            console.log("[island-focus] key " + event.key + " text=" + event.text + " scan=" + event.nativeScanCode + " vkey=" + event.nativeVirtualKey + " mods=" + event.nativeModifiers + " accepted=" + event.accepted + " expanded=" + Ui.islandExpanded);
                        }
                        if (event.key === Qt.Key_Escape) {
                            Ui.collapseIsland();
                            event.accepted = true;
                        } else if (event.key === Qt.Key_Space) {
                            Media.togglePlaying();
                            event.accepted = true;
                        } else if (event.key === Qt.Key_Left) {
                            Media.seekToSeconds(Media.position - 5);
                            event.accepted = true;
                        } else if (event.key === Qt.Key_Right) {
                            Media.seekToSeconds(Media.position + 5);
                            event.accepted = true;
                        } else if (event.key === Qt.Key_C) {
                            Ui.openSurface("control");
                            event.accepted = true;
                        } else if (event.key === Qt.Key_N) {
                            Ui.openSurface("notifications");
                            event.accepted = true;
                        } else if (event.key === Qt.Key_O) {
                            Ui.openSurface("overview");
                            event.accepted = true;
                        } else if (event.key === Qt.Key_L) {
                            Ui.openSurface("launcher");
                            event.accepted = true;
                        }
                    }

                    Accessible.name: "Corvantium island"
                    Accessible.role: Accessible.Button
                }
            }
        }
    }
}
