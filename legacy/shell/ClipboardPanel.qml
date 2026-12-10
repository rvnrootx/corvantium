import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "components"

// Windows 11 inspired clipboard history. History lives in cliphist; this panel
// only reads it, copies entries back with the right MIME type and pastes them.
FocusScope {
    id: panel

    property var shellState: null
    property string focusAddress: ""

    signal dismissed()

    property var rows: []
    property string query: ""
    property string filterMode: "all"
    property bool loading: false
    property bool available: true
    property bool watcherRunning: true
    property bool pasteAvailable: true
    property string errorText: ""
    property string lastError: ""
    property string statusText: ""
    property string pendingKey: ""
    property int currentIndex: 0
    property bool clearArmed: false

    readonly property var theme: panel.shellState ? panel.shellState : ({})
    readonly property color accent: theme.chartreuse || "#ff7a4d"
    readonly property color accentAlt: theme.violet || "#6fe7c4"
    readonly property color body: theme.text || "#f4f6fa"
    readonly property color quiet: theme.muted || "#8b93a5"
    readonly property color line: theme.edge || "#1c1c1c"
    readonly property color raised: theme.raised || "#0e0e0e"
    readonly property color danger: "#ff5d6c"
    // True-black surface steps so the panel belongs to the same material as
    // the rest of the shell instead of the old violet palette.
    readonly property color row: "#070707"
    readonly property color rowHover: "#101010"
    readonly property color field: "#0b0b0b"
    readonly property color hoverWash: "#181818"
    readonly property color accentWash: Qt.rgba(accent.r, accent.g, accent.b, 0.18)
    readonly property color dangerWash: Qt.rgba(danger.r, danger.g, danger.b, 0.18)

    readonly property var visibleRows: {
        const needle = panel.query.trim().toLowerCase()
        const wantPinned = panel.filterMode === "pinned"
        const source = panel.rows || []
        const filtered = []
        for (let index = 0; index < source.length; index++) {
            const row = source[index]
            if (wantPinned && !row.pinned) continue
            if (needle.length > 0
                    && String(row.preview).toLowerCase().indexOf(needle) === -1
                    && String(row.meta).toLowerCase().indexOf(needle) === -1) continue
            filtered.push(row)
        }
        return filtered
    }

    function helper() {
        return Quickshell.shellDir + "/../scripts/corvantium-clipboard"
    }

    function call(action) {
        const args = ["bash", helper(), action]
        for (let index = 1; index < arguments.length; index++) args.push(String(arguments[index]))
        return args
    }

    function activatePanel() {
        clearArmed = false
        statusText = ""
        if (rows.length === 0) loading = true
        refresh()
        searchField.forceActiveFocus()
        // The layer surface may not accept focus in the same frame it maps.
        focusRetry.restart()
    }

    function refresh() {
        if (listProcess.running) return
        if (rows.length === 0) loading = true
        listProcess.exec(panel.call("list"))
    }

    function finishLoad() {
        loading = false
    }

    function handleList(text) {
        const raw = (text || "").trim()
        if (raw.length === 0) {
            available = false
            errorText = lastError.length > 0 ? lastError : "Clipboard history did not respond."
            return
        }
        let data = null
        try { data = JSON.parse(raw) } catch (error) {
            errorText = "Clipboard history returned unreadable data."
            return
        }
        if (!data || data.ok !== true) {
            available = false
            errorText = data && data.error ? data.error : "Clipboard history is unavailable."
            rows = []
            return
        }
        available = true
        watcherRunning = data.watcher === true
        pasteAvailable = data.paste !== false
        rows = data.items || []
        errorText = ""
        lastError = ""
        if (panel.currentIndex >= panel.visibleRows.length) {
            panel.currentIndex = Math.max(0, panel.visibleRows.length - 1)
        }
    }

    function notify(message) {
        noticeProcess.exec(["notify-send", "--app-name=Corvantium", "Corvantium", message])
    }

    function handlePasteResult(text) {
        let data = null
        try { data = JSON.parse((text || "").trim()) } catch (error) { return }
        if (!data.ok) {
            notify(data.error || "That clipboard entry could not be read.")
            return
        }
        if (data.pasted !== true) {
            notify(data.paste_error || "Entry copied, but Corvantium could not paste it.")
        }
    }

    function handleCopyResult(text) {
        let data = null
        try { data = JSON.parse((text || "").trim()) } catch (error) { return }
        if (!data.ok) {
            statusText = data.error || "Copy failed."
            return
        }
        statusText = "Copied to the clipboard"
    }

    function activate(row, copyOnly) {
        if (!row) return
        clearArmed = false
        if (copyOnly || !pasteAvailable) {
            copyProcess.exec(panel.call("copy", row.key))
            return
        }
        pendingKey = row.key
        dismissed()
        pasteTimer.restart()
    }

    function activateCurrent(copyOnly) {
        if (visibleRows.length === 0) return
        activate(visibleRows[currentIndex], copyOnly)
    }

    function move(delta) {
        if (visibleRows.length === 0) return
        currentIndex = Math.max(0, Math.min(visibleRows.length - 1, currentIndex + delta))
        list.positionViewAtIndex(currentIndex, ListView.Contain)
    }

    function togglePin(row) {
        if (!row) return
        if (row.pinned) pinProcess.exec(panel.call("unpin", row.pinId))
        else pinProcess.exec(panel.call("pin", row.id))
    }

    function remove(row) {
        if (!row) return
        if (row.pinned) removeProcess.exec(panel.call("discard", row.pinId))
        else removeProcess.exec(panel.call("delete", row.id))
    }

    function removeCurrent() {
        if (visibleRows.length === 0) return
        remove(visibleRows[currentIndex])
    }

    function clearHistory() {
        if (!clearArmed) {
            clearArmed = true
            clearTimer.restart()
            return
        }
        clearArmed = false
        clearTimer.stop()
        clearProcess.exec(panel.call("clear"))
    }

    function startCapture() {
        statusText = "Starting clipboard capture…"
        Quickshell.execDetached(["bash", helper(), "watch"])
        watcherTimer.restart()
    }

    Process {
        id: listProcess
        stdout: StdioCollector { onStreamFinished: panel.handleList(text) }
        stderr: StdioCollector {
            onStreamFinished: if (text.trim().length > 0) panel.lastError = text.trim()
        }
        onExited: panel.finishLoad()
    }

    Process {
        id: copyProcess
        stdout: StdioCollector { onStreamFinished: panel.handleCopyResult(text) }
        stderr: StdioCollector { onStreamFinished: if (text.trim().length > 0) panel.statusText = text.trim() }
    }

    Process {
        id: pasteProcess
        stdout: StdioCollector { onStreamFinished: panel.handlePasteResult(text) }
    }

    Process {
        id: pinProcess
        onExited: panel.refresh()
    }

    Process {
        id: removeProcess
        onExited: panel.refresh()
    }

    Process {
        id: clearProcess
        onExited: panel.refresh()
    }

    Process { id: noticeProcess }

    Timer {
        id: pasteTimer
        interval: 220
        repeat: false
        onTriggered: {
            if (panel.pendingKey.length === 0) return
            const args = panel.call("paste", panel.pendingKey)
            if (panel.focusAddress.length > 0) {
                args.push("--focus")
                args.push(panel.focusAddress)
            }
            panel.pendingKey = ""
            pasteProcess.exec(args)
        }
    }

    Timer {
        id: clearTimer
        interval: 4000
        repeat: false
        onTriggered: panel.clearArmed = false
    }

    Timer {
        id: watcherTimer
        interval: 1500
        repeat: false
        onTriggered: panel.refresh()
    }

    Timer {
        id: focusRetry
        interval: 140
        repeat: false
        onTriggered: searchField.forceActiveFocus()
    }

    Keys.onPressed: function(event) {
        if (event.key === Qt.Key_Escape) {
            panel.dismissed()
            event.accepted = true
        } else if (event.key === Qt.Key_Up) {
            panel.move(-1)
            event.accepted = true
        } else if (event.key === Qt.Key_Down) {
            panel.move(1)
            event.accepted = true
        } else if (event.key === Qt.Key_Delete) {
            panel.removeCurrent()
            event.accepted = true
        } else if (event.key === Qt.Key_P && (event.modifiers & Qt.ControlModifier)) {
            panel.togglePin(panel.visibleRows[panel.currentIndex])
            event.accepted = true
        }
    }

    Item {
        anchors.fill: parent

        MouseArea {
            anchors.fill: parent
            onClicked: panel.dismissed()
        }

        GlassCard {
            id: card
            width: Math.min(760, parent.width - 56)
            height: Math.min(560, parent.height - 96)
            anchors.horizontalCenter: parent.horizontalCenter
            y: Math.max(52, (parent.height - height) / 2 - 28)

            MouseArea { anchors.fill: parent }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 20
                anchors.topMargin: 17
                spacing: 11

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2
                        Text {
                            text: "CLIPBOARD"
                            color: panel.accent
                            font.family: "Iosevka Nerd Font"
                            font.pixelSize: 10
                            font.bold: true
                            font.letterSpacing: 1.6
                        }
                        Text {
                            text: panel.statusText.length > 0
                                  ? panel.statusText
                                  : (panel.rows.length === 0
                                     ? "Your recent copies appear here"
                                     : panel.rows.length + " entries · " + panel.rows.filter(function (row) { return row.pinned }).length + " pinned")
                            color: panel.statusText.length > 0 ? panel.accent : panel.quiet
                            font.family: "Iosevka Nerd Font"
                            font.pixelSize: 9
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                    }

                    Rectangle {
                        Layout.preferredHeight: 26
                        Layout.preferredWidth: clearLabel.implicitWidth + 22
                        radius: 9
                        color: panel.clearArmed ? panel.dangerWash : (clearHover.hovered ? panel.raised : "transparent")
                        border.width: 1
                        border.color: panel.clearArmed ? panel.danger : "transparent"
                        Text {
                            id: clearLabel
                            anchors.centerIn: parent
                            text: panel.clearArmed ? "CONFIRM CLEAR" : "CLEAR HISTORY"
                            color: panel.clearArmed ? panel.danger : panel.quiet
                            font.family: "Iosevka Nerd Font"
                            font.pixelSize: 9
                            font.bold: true
                            font.letterSpacing: 0.6
                        }
                        MouseArea {
                            id: clearHover
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: panel.clearHistory()
                        }
                    }

                    Rectangle {
                        Layout.preferredWidth: 26
                        Layout.preferredHeight: 26
                        radius: 9
                        color: closeHover.hovered ? panel.raised : "transparent"
                        Text {
                            anchors.centerIn: parent
                            text: "×"
                            color: panel.quiet
                            font.pixelSize: 15
                        }
                        MouseArea {
                            id: closeHover
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: panel.dismissed()
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 42
                    radius: 12
                    color: panel.field
                    border.width: 1
                    border.color: searchField.activeFocus ? panel.accent : panel.line

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 8
                        spacing: 8

                        Text {
                            text: "⌕"
                            color: panel.accentAlt
                            font.pixelSize: 15
                        }

                        TextField {
                            id: searchField
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            placeholderText: "Search clipboard history…"
                            text: panel.query
                            color: panel.body
                            placeholderTextColor: panel.quiet
                            selectionColor: panel.accentAlt
                            selectedTextColor: "#000000"
                            font.family: "Iosevka Nerd Font"
                            font.pixelSize: 13
                            background: null
                            leftPadding: 0

                            onTextChanged: {
                                panel.query = text
                                panel.currentIndex = 0
                            }
                            Keys.onPressed: function(event) {
                                if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                    panel.activateCurrent((event.modifiers & Qt.ShiftModifier) !== 0)
                                    event.accepted = true
                                } else if (event.key === Qt.Key_Down) {
                                    panel.move(1)
                                    event.accepted = true
                                } else if (event.key === Qt.Key_Up) {
                                    panel.move(-1)
                                    event.accepted = true
                                }
                            }
                        }

                        Rectangle {
                            visible: panel.query.length > 0
                            Layout.preferredWidth: 20
                            Layout.preferredHeight: 20
                            radius: 7
                            color: queryClear.hovered ? panel.raised : "transparent"
                            Text {
                                anchors.centerIn: parent
                                text: "×"
                                color: panel.quiet
                                font.pixelSize: 13
                            }
                            MouseArea {
                                id: queryClear
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    searchField.text = ""
                                    panel.query = ""
                                    searchField.forceActiveFocus()
                                }
                            }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Repeater {
                        model: [
                            { label: "ALL", value: "all" },
                            { label: "PINNED", value: "pinned" }
                        ]
                        delegate: Rectangle {
                            required property var modelData
                            Layout.preferredWidth: chipLabel.implicitWidth + 22
                            Layout.preferredHeight: 24
                            radius: 8
                            color: panel.filterMode === modelData.value ? panel.accentWash : (chipHover.hovered ? panel.raised : "transparent")
                            border.width: 1
                            border.color: panel.filterMode === modelData.value ? panel.accent : "transparent"
                            Text {
                                id: chipLabel
                                anchors.centerIn: parent
                                text: modelData.label
                                color: panel.filterMode === modelData.value ? panel.body : panel.quiet
                                font.family: "Iosevka Nerd Font"
                                font.pixelSize: 9
                                font.bold: true
                                font.letterSpacing: 0.8
                            }
                            MouseArea {
                                id: chipHover
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    panel.filterMode = modelData.value
                                    panel.currentIndex = 0
                                }
                            }
                        }
                    }

                    Item { Layout.fillWidth: true }

                    RowLayout {
                        spacing: 5
                        Rectangle {
                            width: 6
                            height: 6
                            radius: 3
                            color: panel.watcherRunning ? panel.accent : panel.quiet
                        }
                        Text {
                            text: panel.watcherRunning ? "CAPTURE ON" : "CAPTURE OFF"
                            color: panel.watcherRunning ? panel.accent : panel.quiet
                            font.family: "Iosevka Nerd Font"
                            font.pixelSize: 9
                            font.letterSpacing: 0.7
                        }
                    }
                }

                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    ListView {
                        id: list
                        anchors.fill: parent
                        clip: true
                        spacing: 6
                        model: panel.visibleRows
                        currentIndex: panel.currentIndex
                        boundsBehavior: Flickable.StopAtBounds
                        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                        delegate: Rectangle {
                            id: rowItem
                            required property var modelData
                            required property int index

                            readonly property bool isCurrent: index === panel.currentIndex
                            readonly property bool isImage: modelData.kind === "image"
                            property string thumbPath: ""
                            property bool thumbRequested: false

                            width: ListView.view.width
                            height: 64
                            radius: 12
                            color: isCurrent ? panel.accentWash : (rowHover.hovered ? panel.rowHover : panel.row)
                            border.width: 1
                            border.color: isCurrent ? panel.accent : panel.line

                            function maybeRequestThumb() {
                                if (!isImage || thumbRequested) return
                                thumbRequested = true
                                thumbProcess.exec(["bash", panel.helper(), "thumb", modelData.key])
                            }

                            Component.onCompleted: maybeRequestThumb()
                            onModelDataChanged: {
                                thumbPath = ""
                                thumbRequested = false
                                maybeRequestThumb()
                            }

                            MouseArea {
                                id: rowHover
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: panel.activate(rowItem.modelData, false)
                            }

                            Rectangle {
                                visible: rowItem.isCurrent
                                anchors.left: parent.left
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                anchors.margins: 8
                                width: 3
                                radius: 2
                                color: panel.accent
                            }

                            Rectangle {
                                id: chip
                                anchors.left: parent.left
                                anchors.leftMargin: 18
                                anchors.verticalCenter: parent.verticalCenter
                                width: 38
                                height: 38
                                radius: 10
                                color: panel.raised
                                clip: true

                                Image {
                                    anchors.fill: parent
                                    visible: rowItem.isImage && rowItem.thumbPath.length > 0
                                    source: rowItem.thumbPath.length > 0 ? "file://" + rowItem.thumbPath : ""
                                    fillMode: Image.PreserveAspectCrop
                                    sourceSize.width: 76
                                    sourceSize.height: 76
                                    asynchronous: true
                                }

                                Text {
                                    anchors.centerIn: parent
                                    visible: !rowItem.isImage || rowItem.thumbPath.length === 0
                                    text: rowItem.isImage ? "▣" : "T"
                                    color: panel.accentAlt
                                    font.family: "Iosevka Nerd Font"
                                    font.pixelSize: 14
                                    font.bold: true
                                }
                            }

                            ColumnLayout {
                                anchors.left: chip.right
                                anchors.leftMargin: 12
                                anchors.right: actions.left
                                anchors.rightMargin: 10
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 3

                                Text {
                                    Layout.fillWidth: true
                                    text: rowItem.modelData.preview
                                    color: panel.body
                                    font.family: rowItem.isImage ? "Iosevka Nerd Font" : "Noto Sans"
                                    font.pixelSize: 11
                                    elide: Text.ElideRight
                                    maximumLineCount: 2
                                    wrapMode: Text.Wrap
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: rowItem.modelData.meta + (rowItem.modelData.pinned ? "  ·  PINNED" : "")
                                    color: rowItem.modelData.pinned ? panel.accent : panel.quiet
                                    font.family: "Iosevka Nerd Font"
                                    font.pixelSize: 9
                                    font.letterSpacing: 0.6
                                    elide: Text.ElideRight
                                }
                            }

                            RowLayout {
                                id: actions
                                anchors.right: parent.right
                                anchors.rightMargin: 12
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 5

                                Rectangle {
                                    Layout.preferredWidth: pinLabel.implicitWidth + 18
                                    Layout.preferredHeight: 25
                                    radius: 8
                                    color: pinHover.hovered ? panel.hoverWash : panel.raised
                                    border.width: 1
                                    border.color: rowItem.modelData.pinned ? panel.accent : "transparent"

                                    Text {
                                        id: pinLabel
                                        anchors.centerIn: parent
                                        text: rowItem.modelData.pinned ? "UNPIN" : "PIN"
                                        color: rowItem.modelData.pinned ? panel.accent : panel.quiet
                                        font.family: "Iosevka Nerd Font"
                                        font.pixelSize: 9
                                        font.bold: true
                                        font.letterSpacing: 0.7
                                    }

                                    MouseArea {
                                        id: pinHover
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: panel.togglePin(rowItem.modelData)
                                    }
                                }

                                Rectangle {
                                    Layout.preferredWidth: 25
                                    Layout.preferredHeight: 25
                                    radius: 8
                                    color: deleteHover.hovered ? panel.dangerWash : panel.raised

                                    Text {
                                        anchors.centerIn: parent
                                        text: "×"
                                        color: deleteHover.hovered ? panel.danger : panel.quiet
                                        font.pixelSize: 14
                                    }

                                    MouseArea {
                                        id: deleteHover
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: panel.remove(rowItem.modelData)
                                    }
                                }
                            }

                            Process {
                                id: thumbProcess
                                stdout: StdioCollector {
                                    onStreamFinished: {
                                        try {
                                            const data = JSON.parse(text)
                                            if (data.ok && data.path) rowItem.thumbPath = data.path
                                        } catch (error) {}
                                    }
                                }
                            }
                        }
                    }

                    ColumnLayout {
                        anchors.centerIn: parent
                        width: parent.width - 40
                        spacing: 8
                        visible: !panel.available && panel.errorText.length > 0

                        Text {
                            Layout.fillWidth: true
                            text: "CLIPBOARD UNAVAILABLE"
                            color: panel.danger
                            font.family: "Iosevka Nerd Font"
                            font.pixelSize: 11
                            font.bold: true
                            horizontalAlignment: Text.AlignHCenter
                        }
                        Text {
                            Layout.fillWidth: true
                            text: panel.errorText + "  Install cliphist and wl-clipboard, then try again."
                            color: panel.quiet
                            font.family: "Iosevka Nerd Font"
                            font.pixelSize: 9
                            wrapMode: Text.Wrap
                            horizontalAlignment: Text.AlignHCenter
                        }
                        Rectangle {
                            Layout.alignment: Qt.AlignHCenter
                            Layout.preferredWidth: 96
                            Layout.preferredHeight: 28
                            radius: 9
                            color: retryHover.hovered ? panel.hoverWash : panel.raised
                            border.width: 1
                            border.color: panel.line
                            Text {
                                anchors.centerIn: parent
                                text: "RETRY"
                                color: panel.body
                                font.family: "Iosevka Nerd Font"
                                font.pixelSize: 9
                                font.bold: true
                            }
                            MouseArea {
                                id: retryHover
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    panel.errorText = ""
                                    panel.refresh()
                                }
                            }
                        }
                    }

                    ColumnLayout {
                        anchors.centerIn: parent
                        width: parent.width - 48
                        spacing: 7
                        visible: panel.available && panel.rows.length === 0 && !panel.loading

                        Text {
                            Layout.fillWidth: true
                            text: panel.query.length > 0 ? "NO MATCHES" : "NOTHING COPIED YET"
                            color: panel.body
                            font.family: "Iosevka Nerd Font"
                            font.pixelSize: 13
                            font.bold: true
                            font.letterSpacing: 1
                            horizontalAlignment: Text.AlignHCenter
                        }
                        Text {
                            Layout.fillWidth: true
                            text: panel.query.length > 0
                                  ? "Nothing in your history matches “" + panel.query + "”."
                                  : "Copy text or an image anywhere and it will show up here."
                            color: panel.quiet
                            font.family: "Iosevka Nerd Font"
                            font.pixelSize: 9
                            wrapMode: Text.Wrap
                            horizontalAlignment: Text.AlignHCenter
                        }
                        Rectangle {
                            visible: !panel.watcherRunning
                            Layout.alignment: Qt.AlignHCenter
                            Layout.preferredWidth: 130
                            Layout.preferredHeight: 28
                            radius: 9
                            color: captureHover.hovered ? panel.raised : "transparent"
                            border.width: 1
                            border.color: panel.accent
                            Text {
                                anchors.centerIn: parent
                                text: "START CAPTURE"
                                color: panel.accent
                                font.family: "Iosevka Nerd Font"
                                font.pixelSize: 9
                                font.bold: true
                                font.letterSpacing: 0.6
                            }
                            MouseArea {
                                id: captureHover
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: panel.startCapture()
                            }
                        }
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: panel.loading && panel.rows.length === 0
                        text: "LOADING HISTORY…"
                        color: panel.quiet
                        font.family: "Iosevka Nerd Font"
                        font.pixelSize: 9
                        font.letterSpacing: 1.2
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 1
                    color: panel.line
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Text {
                        Layout.fillWidth: true
                        text: panel.pasteAvailable
                              ? "↑ ↓ NAVIGATE  ·  ENTER PASTE  ·  SHIFT+ENTER COPY  ·  DEL REMOVE  ·  ESC CLOSE"
                              : "ENTER COPIES ONLY — NO KEYBOARD INJECTOR FOUND"
                        color: panel.pasteAvailable ? panel.quiet : panel.accent
                        font.family: "Iosevka Nerd Font"
                        font.pixelSize: 9
                        font.letterSpacing: 0.6
                        elide: Text.ElideRight
                    }

                    Text {
                        text: "cliphist"
                        color: panel.quiet
                        font.family: "Iosevka Nerd Font"
                        font.pixelSize: 9
                    }
                }
            }
        }
    }
}
