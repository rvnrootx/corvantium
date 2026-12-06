import QtQuick
import Quickshell
import Quickshell.Hyprland
import "../Core"
import "../services"
import "../components"

// Workspace constellation: live Hyprland workspaces as signal pips.
Item {
    id: root

    implicitWidth: row.width + 16
    implicitHeight: 30

    // Workspaces are Hyprland state. On any other compositor the pips are
    // hidden rather than showing an invented focused/empty workspace.
    readonly property bool hyprlandAvailable: (Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") || "") !== ""

    Surface {
        id: pill
        anchors.fill: parent
        radius: 15
        flat: true

        Row {
            id: row
            anchors.centerIn: parent
            spacing: 3

            Interactive {
                width: 20
                height: 20
                implicitWidth: 20
                implicitHeight: 20
                onClicked: Ui.openSurface("overview")

                Rectangle {
                    anchors.fill: parent
                    radius: 7
                    color: parent.active ? Theme.alpha(Theme.ink, 0.1) : "transparent"
                }
                Glyph {
                    anchors.centerIn: parent
                    name: "grid"
                    size: 11
                    tint: Theme.inkDim
                }
            }

            Repeater {
                model: root.hyprlandAvailable ? 10 : 0

                delegate: Interactive {
                    id: pip

                    required property int index
                    readonly property int number: index + 1
                    readonly property bool focused: Hyprland.focusedWorkspace
                        ? Hyprland.focusedWorkspace.id === pip.number
                        : false
                    readonly property var workspace: Hyprland.workspaces.values.find(item => item.id === pip.number) || null
                    readonly property bool occupied: pip.workspace !== null

                    width: pip.focused ? 26 : 12
                    height: 20
                    implicitHeight: 20

                    Behavior on width {
                        NumberAnimation { duration: Motion.base; easing.type: Motion.outQuint }
                    }

                    Rectangle {
                        anchors.centerIn: parent
                        width: pip.focused ? 24 : 7
                        height: pip.focused ? 18 : (pip.occupied ? 7 : 5)
                        radius: pip.focused ? 6 : 4
                        color: pip.focused
                            ? Theme.accent
                            : (pip.occupied ? Theme.alpha(Theme.ink, 0.42)
                                            : (pip.active ? Theme.alpha(Theme.ink, 0.2) : Theme.alpha(Theme.ink, 0.1)))

                        Behavior on color {
                            ColorAnimation { duration: Motion.quick }
                        }
                        Behavior on width {
                            NumberAnimation { duration: Motion.base; easing.type: Motion.outQuint }
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: pip.focused
                            text: pip.number < 10 ? "0" + pip.number : String(pip.number)
                            color: Theme.onAccent
                            font.family: Theme.mono
                            font.pixelSize: 8
                            font.bold: true
                        }
                    }

                    onClicked: {
                        if (typeof Hyprland.dispatch !== "function")
                            return;
                        Hyprland.dispatch(Hyprland.usingLua
                            ? "hl.dsp.focus({ workspace = \"" + pip.number + "\" })"
                            : "workspace " + pip.number);
                    }
                }
            }
        }
    }
}
