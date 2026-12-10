import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "../Core"
import "../services"
import "../components"

// Overview: the desktop laid out as a map.
//
// Ten Hyprland workspaces form a 5 x 2 canvas. Windows are placed at their real
// position inside each workspace and rendered with live screencopy, so what is
// shown is the actual compositor state. Dragging a window onto another cell
// asks Hyprland to move it.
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
    visible: Ui.overviewOpen
    color: "transparent"
    exclusiveZone: 0

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "corvantium:overview"
    WlrLayershell.keyboardFocus: Ui.overviewOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    property string query: ""
    property var dragSource: null
    property int hoveredWorkspace: -1
    property var appResults: []

    readonly property var toplevels: ToplevelManager.toplevels.values
    readonly property var monitor: Windows.focusedMonitor

    readonly property int columns: 5
    readonly property int rows: 2
    readonly property real gap: 12
    readonly property real gridWidth: Math.min(win.width - 140, 1180)
    readonly property real gridHeight: Math.min(win.height - 250, 470)
    readonly property real cellWidth: (gridWidth - gap * (columns - 1)) / columns
    readonly property real cellHeight: (gridHeight - gap * (rows - 1)) / rows
    readonly property real monitorWidth: monitor && monitor.width ? monitor.width : 1920
    readonly property real monitorHeight: monitor && monitor.height ? monitor.height : 1080
    readonly property real monitorX: monitor && monitor.x !== undefined ? monitor.x : 0
    readonly property real monitorY: monitor && monitor.y !== undefined ? monitor.y : 0

    onVisibleChanged: {
        Windows.setActive(visible);
        win.dragSource = null;
        win.hoveredWorkspace = -1;
        if (visible) {
            win.query = "";
            searchField.forceActiveFocus();
        }
    }

    function cellX(workspace) {
        return ((workspace - 1) % win.columns) * (win.cellWidth + win.gap);
    }

    function cellY(workspace) {
        return Math.floor((workspace - 1) / win.columns) * (win.cellHeight + win.gap);
    }

    function focusedWorkspaceOnMonitor() {
        if (!Hyprland.focusedWorkspace)
            return 1;
        return Hyprland.focusedWorkspace.id;
    }

    function focusWorkspace(number) {
        if (typeof Hyprland.dispatch !== "function")
            return;
        Hyprland.dispatch(Hyprland.usingLua
            ? "hl.dsp.focus({ workspace = \"" + number + "\" })"
            : "workspace " + number);
        Ui.closeSurface();
    }

    function focusWindow(client) {
        if (!client || typeof Hyprland.dispatch !== "function")
            return;
        Hyprland.dispatch(Hyprland.usingLua
            ? "hl.dsp.focus({ window = \"address:" + client.address + "\" })"
            : "focuswindow address:" + client.address);
        Ui.closeSurface();
    }

    function closeWindow(client) {
        if (!client || typeof Hyprland.dispatch !== "function")
            return;
        Hyprland.dispatch(Hyprland.usingLua
            ? "hl.dsp.window.close({ window = \"address:" + client.address + "\" })"
            : "closewindow address:" + client.address);
    }

    function moveWindowToWorkspace(client, workspace) {
        if (!client || typeof Hyprland.dispatch !== "function")
            return;
        Hyprland.dispatch(Hyprland.usingLua
            ? "hl.dsp.window.move({ workspace = " + workspace + ", follow = false, window = \"address:" + client.address + "\" })"
            : "movetoworkspacesilent " + workspace + ",address:" + client.address);
        Windows.refresh();
    }

    function toplevelFor(client) {
        if (!client)
            return null;
        for (let i = 0; i < win.toplevels.length; i++) {
            const hypr = win.toplevels[i].HyprlandToplevel;
            if (hypr && hypr.address && ("0x" + hypr.address) === client.address)
                return win.toplevels[i];
        }
        return null;
    }

    function visibleClients() {
        const text = win.query.trim().toLowerCase();
        const list = Windows.clients;
        if (text === "")
            return list;
        return list.filter(client => {
            const title = (client.title || "").toLowerCase();
            const klass = (client.class || "").toLowerCase();
            return title.indexOf(text) !== -1 || klass.indexOf(text) !== -1;
        });
    }

    function updateAppResults() {
        win.appResults = win.query.trim() === "" ? [] : Apps.search(win.query, 5);
    }

    // ── Backdrop ─────────────────────────────────────────────────────────────
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, 0.95) }
            GradientStop { position: 0.55; color: Qt.rgba(0, 0, 0, 0.96) }
            GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.97) }
        }

        TapHandler {
            onTapped: Ui.closeSurface()
        }
    }

    // ── Header ───────────────────────────────────────────────────────────────
    ColumnLayout {
        id: header

        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: 42
        width: Math.min(win.gridWidth, 760)
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            Text {
                text: "WORKSPACE MAP"
                color: Theme.accent
                font.family: Theme.mono
                font.pixelSize: Theme.micro
                font.letterSpacing: 2
                font.bold: true
            }

            Rectangle {
                Layout.fillWidth: true
                height: 1
                color: Theme.alpha(Theme.ink, 0.08)
            }

            Text {
                text: Windows.clients.length + " windows"
                color: Theme.inkFaint
                font.family: Theme.mono
                font.pixelSize: Theme.micro
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Glyph { name: "search"; size: 13; tint: Theme.inkDim }

            TextField {
                id: searchField

                Layout.fillWidth: true
                Layout.preferredHeight: 30
                placeholderText: "Find a window or application"
                color: Theme.ink
                placeholderTextColor: Theme.inkFaint
                font.family: Theme.sans
                font.pixelSize: Theme.bodyLarge
                selectByMouse: true
                background: Item {}

                onTextChanged: {
                    win.query = text;
                    win.updateAppResults();
                }

                Keys.onEscapePressed: Ui.closeSurface()
                Keys.onReturnPressed: {
                    if (win.appResults.length > 0)
                        Apps.launch(win.appResults[0]);
                }
            }

            Text {
                text: "esc"
                color: Theme.inkFaint
                font.family: Theme.mono
                font.pixelSize: 8
            }
        }

        Row {
            Layout.fillWidth: true
            spacing: 6
            visible: win.appResults.length > 0

            Repeater {
                model: win.appResults

                delegate: Interactive {
                    id: appChip
                    required property var modelData
                    height: 26
                    implicitHeight: 26
                    width: appLabel.width + 26

                    Rectangle {
                        anchors.fill: parent
                        radius: 13
                        color: appChip.active ? Theme.alpha(Theme.ink, 0.1) : Theme.alpha(Theme.ink, 0.05)
                    }
                    Row {
                        id: appLabel
                        anchors.centerIn: parent
                        spacing: 5
                        Image {
                            width: 14
                            height: 14
                            sourceSize.width: 28
                            sourceSize.height: 28
                            fillMode: Image.PreserveAspectFit
                            source: Apps.iconOf(appChip.modelData, "")
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        Text {
                            text: appChip.modelData.name
                            color: Theme.inkSoft
                            font.family: Theme.sans
                            font.pixelSize: Theme.micro
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }
                    onClicked: Apps.launch(appChip.modelData)
                }
            }
        }
    }

    // ── Workspace canvas ─────────────────────────────────────────────────────
    Item {
        id: canvas

        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: 18
        width: win.gridWidth
        height: win.gridHeight

        Repeater {
            model: win.columns * win.rows

            delegate: Item {
                id: cell

                required property int index
                readonly property int number: index + 1
                readonly property bool focused: win.focusedWorkspaceOnMonitor() === cell.number
                readonly property bool dropTarget: win.hoveredWorkspace === cell.number
                readonly property int windowCount: Windows.byWorkspace[cell.number]
                    ? Windows.byWorkspace[cell.number].length : 0

                x: win.cellX(cell.number)
                y: win.cellY(cell.number)
                width: win.cellWidth
                height: win.cellHeight

                Rectangle {
                    anchors.fill: parent
                    radius: Theme.r4
                    color: cell.focused ? Theme.alpha(Theme.ink, 0.075)
                                        : (cell.dropTarget ? Theme.alpha(Theme.accent, 0.12)
                                                           : Theme.alpha(Theme.ink, 0.035))
                    border.width: 1
                    border.color: cell.focused ? Theme.alpha(Theme.accent, 0.55)
                                               : (cell.dropTarget ? Theme.alpha(Theme.accent, 0.7)
                                                                  : Theme.alpha(Theme.ink, 0.06))

                    Behavior on color { ColorAnimation { duration: Motion.quick } }
                    Behavior on border.color { ColorAnimation { duration: Motion.quick } }
                }

                Text {
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.margins: 10
                    text: cell.number < 10 ? "0" + cell.number : String(cell.number)
                    color: cell.focused ? Theme.accent : Theme.inkFaint
                    font.family: Theme.mono
                    font.pixelSize: 10
                    font.bold: true
                    font.letterSpacing: 0.6
                }

                Text {
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 10
                    text: cell.windowCount > 0 ? cell.windowCount : ""
                    color: Theme.inkFaint
                    font.family: Theme.mono
                    font.pixelSize: 9
                }

                TapHandler {
                    acceptedButtons: Qt.LeftButton
                    onTapped: win.focusWorkspace(cell.number)
                }

                DropArea {
                    anchors.fill: parent
                    onEntered: win.hoveredWorkspace = cell.number
                    onExited: {
                        if (win.hoveredWorkspace === cell.number)
                            win.hoveredWorkspace = -1;
                    }
                    onDropped: {
                        if (win.dragSource)
                            win.moveWindowToWorkspace(win.dragSource, cell.number);
                        win.dragSource = null;
                        win.hoveredWorkspace = -1;
                    }
                }
            }
        }

        // Windows, positioned from real geometry.
        Repeater {
            model: win.visibleClients()

            delegate: Item {
                id: windowLayer

                required property var modelData
                readonly property var client: windowLayer.modelData
                readonly property int workspace: client.workspace ? client.workspace.id : 0
                readonly property var monitorForClient: Windows.monitorFor(client)
                readonly property bool onCanvas: workspace >= 1 && workspace <= win.columns * win.rows
                readonly property var toplevel: win.toplevelFor(client)

                visible: onCanvas
                z: 10

                width: Math.max(46, Math.min(win.cellWidth - 16,
                    ((client.size ? client.size[0] : 800) / win.monitorWidth) * win.cellWidth))
                height: Math.max(34, Math.min(win.cellHeight - 16,
                    ((client.size ? client.size[1] : 600) / win.monitorHeight) * win.cellHeight))

                x: win.cellX(workspace)
                    + Math.max(6, Math.min(win.cellWidth - width - 6,
                        (((client.at ? client.at[0] : 0) - (monitorForClient ? monitorForClient.x : win.monitorX))
                            / win.monitorWidth) * win.cellWidth))
                y: win.cellY(workspace)
                    + Math.max(22, Math.min(win.cellHeight - height - 6,
                        (((client.at ? client.at[1] : 0) - (monitorForClient ? monitorForClient.y : win.monitorY))
                            / win.monitorHeight) * win.cellHeight))

                WindowCard {
                    anchors.fill: parent
                    client: windowLayer.client
                    toplevel: windowLayer.toplevel
                    focused: windowLayer.toplevel ? windowLayer.toplevel.activated === true : false
                    opacity: dragArea.drag.active ? 0.8 : 1
                }

                Drag.active: dragArea.drag.active
                Drag.source: windowLayer
                Drag.hotSpot.x: width / 2
                Drag.hotSpot.y: height / 2

                MouseArea {
                    id: dragArea
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                    drag.target: dragArea.drag.active ? windowLayer : undefined
                    cursorShape: Qt.PointingHandCursor

                    onPressed: win.dragSource = windowLayer.client
                    onReleased: {
                        if (win.hoveredWorkspace !== -1 && win.hoveredWorkspace !== windowLayer.workspace)
                            win.moveWindowToWorkspace(windowLayer.client, win.hoveredWorkspace);
                        win.dragSource = null;
                        win.hoveredWorkspace = -1;
                    }
                    onClicked: event => {
                        if (event.button === Qt.MiddleButton)
                            win.closeWindow(windowLayer.client);
                        else
                            win.focusWindow(windowLayer.client);
                        event.accepted = true;
                    }
                }
            }
        }

        // Empty state
        Column {
            anchors.centerIn: parent
            spacing: 8
            visible: Windows.clients.length === 0

            Glyph {
                name: "layers"
                size: 26
                tint: Theme.inkFaint
                anchors.horizontalCenter: parent.horizontalCenter
            }
            Text {
                text: Windows.available
                    ? "No windows are mapped on this output."
                    : "Hyprland compositor state is not reachable."
                color: Theme.inkDim
                font.family: Theme.sans
                font.pixelSize: Theme.body
                horizontalAlignment: Text.AlignHCenter
                width: 320
                wrapMode: Text.WordWrap
            }
        }
    }

    // ── Footer ───────────────────────────────────────────────────────────────
    RowLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 26
        spacing: 16

        Text { text: "click focus"; color: Theme.inkFaint; font.family: Theme.mono; font.pixelSize: 8 }
        Text { text: "drag to move"; color: Theme.inkFaint; font.family: Theme.mono; font.pixelSize: 8 }
        Text { text: "middle click close"; color: Theme.inkFaint; font.family: Theme.mono; font.pixelSize: 8 }
        Text { text: "esc leave"; color: Theme.inkFaint; font.family: Theme.mono; font.pixelSize: 8 }
    }

    Shortcut {
        sequence: "Escape"
        enabled: Ui.overviewOpen
        onActivated: Ui.closeSurface()
    }
}
