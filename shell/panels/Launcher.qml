import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Wayland
import "../Core"
import "../services"
import "../components"

// Application launcher.
//
// Reads real desktop entries, ranks them, and is fully keyboard driven. The
// surface is one sheet with a single input and a live result rail — no tiles.
PanelWindow {
    id: win

    readonly property var targetScreen: {
        const screens = Quickshell.screens;
        for (let i = 0; i < screens.length; i++) {
            if (screens[i].name === Ui.focusedScreen)
                return screens[i];
        }
        return screens.length > 0 ? screens[0] : null;
    }

    screen: win.targetScreen
    visible: Ui.launcherOpen && !Ui.overviewOpen
    color: "transparent"
    exclusiveZone: 0

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "corvantium:launcher"
    WlrLayershell.keyboardFocus: Ui.launcherOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    property var results: []
    property int cursor: 0

    function rebuild() {
        win.results = Apps.search(queryField.text, 8);
        win.cursor = 0;
    }

    function move(delta) {
        if (win.results.length === 0)
            return;
        win.cursor = (win.cursor + delta + win.results.length) % win.results.length;
    }

    function launchCurrent() {
        if (win.results.length === 0)
            return;
        Apps.launch(win.results[win.cursor]);
    }

    function close() {
        Ui.closeSurface();
        queryField.text = "";
    }

    onVisibleChanged: {
        if (visible) {
            win.rebuild();
            queryField.forceActiveFocus();
        } else {
            win.cursor = 0;
        }
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.alpha(Theme.void0, 0.45)

        TapHandler { onTapped: win.close() }
    }

    Surface {
        id: panel

        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: Math.max(72, win.height * 0.16)
        width: Math.min(620, win.width - 48)
        height: shell.implicitHeight + 36
        radius: Theme.r5
        shadowStrength: 0.6

        opacity: Ui.launcherOpen ? 1 : 0
        transform: Translate {
            y: Ui.launcherOpen ? 0 : -10
            Behavior on y { NumberAnimation { duration: Motion.base; easing.type: Motion.outQuint } }
        }
        Behavior on opacity { NumberAnimation { duration: Motion.base; easing.type: Motion.outCurve } }

        ColumnLayout {
            id: shell
            x: 18
            y: 16
            width: parent.width - 36
            spacing: 10

            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                Glyph { name: "search"; size: 15; tint: Theme.accent }

                TextField {
                    id: queryField
                    Layout.fillWidth: true
                    Layout.preferredHeight: 34
                    placeholderText: "Search applications, actions and windows"
                    color: Theme.ink
                    placeholderTextColor: Theme.inkFaint
                    font.family: Theme.sans
                    font.pixelSize: Theme.title
                    selectByMouse: true
                    background: Item {}

                    onTextChanged: win.rebuild()

                    Keys.onDownPressed: win.move(1)
                    Keys.onUpPressed: win.move(-1)
                    Keys.onReturnPressed: win.launchCurrent()
                    Keys.onEnterPressed: win.launchCurrent()
                    Keys.onEscapePressed: win.close()
                    Keys.onTabPressed: win.move(event.modifiers & Qt.ShiftModifier ? -1 : 1)
                }

                Text {
                    text: win.results.length > 0 ? win.cursor + 1 + " / " + win.results.length : "—"
                    color: Theme.inkFaint
                    font.family: Theme.mono
                    font.pixelSize: Theme.micro
                }
            }

            Rectangle {
                Layout.fillWidth: true
                height: 1
                color: Theme.alpha(Theme.ink, 0.07)
            }

            Text {
                Layout.fillWidth: true
                visible: win.results.length === 0
                text: queryField.text === "" ? "No applications found." : "Nothing matches \"" + queryField.text + "\"."
                color: Theme.inkFaint
                font.family: Theme.sans
                font.pixelSize: Theme.body
                topPadding: 6
                bottomPadding: 6
            }

            Repeater {
                model: win.results

                delegate: Item {
                    id: row
                    required property var modelData
                    required property int index
                    Layout.fillWidth: true
                    implicitHeight: 42
                    height: 42

                    readonly property bool selected: win.cursor === row.index

                    Rectangle {
                        anchors.fill: parent
                        radius: Theme.r2
                        color: row.selected ? Theme.alpha(Theme.accent, 0.14)
                                            : (hoverHandler.hovered ? Theme.alpha(Theme.ink, 0.06) : "transparent")
                        Behavior on color { ColorAnimation { duration: Motion.instant } }
                    }

                    HoverHandler {
                        id: hoverHandler
                        onHoveredChanged: if (hovered) win.cursor = row.index
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 10

                        Image {
                            Layout.preferredWidth: 24
                            Layout.preferredHeight: 24
                            sourceSize.width: 48
                            sourceSize.height: 48
                            fillMode: Image.PreserveAspectFit
                            source: Apps.iconOf(row.modelData, "")
                            visible: source !== ""
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 0
                            Text {
                                text: row.modelData.name || "Application"
                                color: row.selected ? Theme.ink : Theme.inkSoft
                                font.family: Theme.sans
                                font.pixelSize: Theme.bodyLarge
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                            Text {
                                text: row.modelData.genericName || row.modelData.comment || ""
                                color: Theme.inkFaint
                                font.family: Theme.sans
                                font.pixelSize: Theme.micro
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                                visible: text !== ""
                            }
                        }
                        Glyph {
                            visible: row.selected
                            name: "chevronRight"
                            size: 10
                            tint: Theme.accent
                        }
                    }

                    TapHandler {
                        onTapped: {
                            win.cursor = row.index;
                            win.launchCurrent();
                        }
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                height: 1
                color: Theme.alpha(Theme.ink, 0.06)
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 12

                Text { text: "↑↓ navigate"; color: Theme.inkFaint; font.family: Theme.mono; font.pixelSize: 8 }
                Text { text: "↵ open"; color: Theme.inkFaint; font.family: Theme.mono; font.pixelSize: 8 }
                Text { text: "esc close"; color: Theme.inkFaint; font.family: Theme.mono; font.pixelSize: 8 }
                Item { Layout.fillWidth: true }
                Text {
                    text: Apps.entries.length + " entries"
                    color: Theme.inkFaint
                    font.family: Theme.mono
                    font.pixelSize: 8
                }
            }
        }
    }

    Shortcut {
        sequence: "Escape"
        enabled: Ui.launcherOpen
        onActivated: win.close()
    }
}
