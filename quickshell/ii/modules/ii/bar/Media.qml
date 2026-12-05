import qs
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.ii.mediaControls
import qs.modules.common.functions
import qs.services
import QtQuick
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Services.Mpris
import Quickshell.Bluetooth

// Dynamic-island style media widget.
// Collapsed: a translucent capsule in the middle of the bar (art + track + lyric + waveform).
// Expanded: the capsule grows downwards into a player card with quick actions, macOS-notch style.
Item {
    id: root

    readonly property MprisPlayer activePlayer: MprisController.activePlayer
    readonly property bool hasPlayer: activePlayer !== null
    readonly property bool expanded: GlobalStates.mediaControlsOpen
    // Two pages in the expanded card: media (default) and a control centre,
    // switched by swiping the island or tapping the page dots.
    property string page: "media"
    readonly property bool controlsPage: root.page === "controls"
    readonly property var brightnessMonitor: Brightness.getMonitorForScreen(root.QsWindow.window?.screen)

    readonly property string cleanedTitle: StringUtils.cleanMusicTitle(activePlayer?.trackTitle) || Translation.tr("No media")
    readonly property string trackArtist: activePlayer?.trackArtist ?? ""
    readonly property string artUrl: activePlayer?.trackArtUrl ?? ""
    readonly property real trackLength: activePlayer?.length ?? 0
    readonly property real trackPosition: activePlayer?.position ?? 0

    // Lyrics, shared by the collapsed strip and the expanded card
    property string lyricKey: ""
    property var lyricLines: []
    property real playbackPosition: 0

    readonly property int currentLyricIndex: {
        if (!root.activePlayer || root.lyricLines.length === 0)
            return -1;
        let index = -1;
        for (let i = 0; i < root.lyricLines.length; i++) {
            if (root.lyricLines[i].time > root.playbackPosition)
                break;
            index = i;
        }
        return index;
    }
    readonly property string currentLyric: root.currentLyricIndex >= 0
        ? (root.lyricLines[root.currentLyricIndex].text ?? "")
        : ""

    // Geometry, all driven by config so the settings app can change it live
    readonly property var islandConfig: Config.options?.bar?.island ?? ({})
    readonly property real pillWidth: islandConfig.pillWidth ?? 278
    readonly property real pillHeight: islandConfig.pillHeight ?? 38
    readonly property real cardWidth: islandConfig.cardWidth ?? 340
    readonly property real cardHeight: islandConfig.cardHeight ?? 190
    readonly property real islandTransparency: islandConfig.transparency ?? 0.35
    readonly property bool islandTransparent: islandConfig.transparent ?? false
    readonly property string islandShape: islandConfig.shape ?? "round"
    readonly property bool showActions: (islandConfig.actions?.settings ?? true)
        || (islandConfig.actions?.notifications ?? true)
        || (islandConfig.actions?.mixer ?? true)
        || (islandConfig.actions?.theme ?? true)
    property real expansion: expanded ? 1 : 0

    implicitWidth: Math.max(cardWidth, pillWidth)
    implicitHeight: Appearance.sizes.barHeight + cardHeight

    Behavior on expansion {
        NumberAnimation {
            duration: 360
            easing.type: Easing.OutBack
            easing.overshoot: 1.05
        }
    }

    property var visualizerPoints: []
    readonly property var waveBars: {
        const pts = root.visualizerPoints;
        const max = pts.length > 0 ? Math.max.apply(null, pts) || 1 : 1;
        let bars = [];
        for (let i = 0; i < 5; i++) {
            let value = 0;
            if (pts.length > 0) {
                const idx = Math.min(pts.length - 1, i * 3);
                value = Math.max(0, Math.min(1, pts[idx] / max));
            }
            bars.push(value);
        }
        return bars;
    }

    function toggle() {
        GlobalStates.mediaControlsOpen = !GlobalStates.mediaControlsOpen;
    }

    function close() {
        GlobalStates.mediaControlsOpen = false;
    }

    function openPlayerApp() {
        if (!root.activePlayer) return;
        const bus = String(root.activePlayer.dbusName ?? "");
        const key = bus.replace("org.mpris.MediaPlayer2.", "").split(".")[0].toLowerCase();
        if (key === "") return;
        Quickshell.execDetached([`${FileUtils.trimFileProtocol(Directories.scriptPath)}/open-player.sh`, key]);
    }

    function openSettings() {
        root.close();
        Quickshell.execDetached(["qs", "-p", Quickshell.shellPath("settings.qml")]);
    }

    function openNotifications() {
        root.close();
        GlobalStates.sidebarRightOpen = false;
        GlobalStates.sidebarRightOpen = true;
    }

    function openMixer() {
        root.close();
        Quickshell.execDetached(["bash", "-c", Config.options.apps.volumeMixer]);
    }

    function toggleTheme() {
        MaterialThemeLoader.toggleLightDark();
    }

    function refreshLyrics() {
        if (!(Config.options.privacy.onlineLyrics ?? false)) { // Off by default: no lyric lookups leave the machine
            root.lyricKey = "";
            root.lyricLines = [];
            return;
        }
        if (!root.activePlayer) {
            root.lyricKey = "";
            root.lyricLines = [];
            return;
        }
        const key = [
            root.activePlayer.dbusName,
            root.activePlayer.trackTitle,
            root.activePlayer.trackArtist,
            root.activePlayer.trackAlbum,
            root.activePlayer.length
        ].join("\u0000");
        if (key === root.lyricKey)
            return;
        root.lyricKey = key;
        root.lyricLines = [];
        if (!root.activePlayer.trackTitle || !root.activePlayer.trackArtist)
            return;
        lyricProcess.exec([
            "python3", Quickshell.shellDir + "/services/lyrics.py",
            "--title", root.activePlayer.trackTitle,
            "--artist", root.activePlayer.trackArtist,
            "--album", root.activePlayer.trackAlbum || "",
            "--duration", String(root.activePlayer.length || 0)
        ]);
    }

    Connections {
        target: GlobalStates
        function onMediaControlsOpenChanged() {
            if (!GlobalStates.mediaControlsOpen)
                root.page = "media";
        }
    }

    Timer {
        running: root.activePlayer !== null
        interval: 250
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            root.activePlayer?.positionChanged();
            root.playbackPosition = root.activePlayer?.position ?? 0;
            root.refreshLyrics();
        }
    }

    Process {
        id: lyricProcess
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const payload = JSON.parse(text);
                    root.lyricLines = payload.lines || [];
                } catch (error) {
                    root.lyricLines = [];
                }
            }
        }
    }

    // Waveform source (cava), only while something is playing
    Process {
        id: cavaProc
        running: root.hasPlayer && (root.activePlayer?.isPlaying ?? false)
        onRunningChanged: {
            if (!cavaProc.running)
                root.visualizerPoints = [];
        }
        command: ["cava", "-p", `${FileUtils.trimFileProtocol(Directories.scriptPath)}/cava/raw_output_config.txt`]
        stdout: SplitParser {
            onRead: data => {
                let points = data.split(";").map(p => parseFloat(p.trim())).filter(p => !isNaN(p));
                root.visualizerPoints = points;
            }
        }
    }

    // Mask helper for the bar window: input should reach the island only where it is drawn
    property alias maskItem: maskArea
    Item {
        id: maskArea
        visible: false
        anchors.horizontalCenter: parent.horizontalCenter
        y: body.y
        width: body.width
        height: body.height
    }

    Rectangle { // Island body
        id: body
        anchors.horizontalCenter: parent.horizontalCenter
        y: (Appearance.sizes.barHeight - root.pillHeight) / 2

        width: root.pillWidth + (root.cardWidth - root.pillWidth) * root.expansion
        height: root.pillHeight + (root.cardHeight - root.pillHeight) * root.expansion
        radius: root.islandShape === "round"
            ? root.pillHeight / 2 + (20 - root.pillHeight / 2) * root.expansion
            : (root.islandShape === "box" ? 8 : 2)
        color: root.islandTransparent
            ? "transparent"
            : ColorUtils.applyAlpha(ColorUtils.mix(Appearance.m3colors.m3background, "#000000", 0.35), 1 - root.islandTransparency)
        border.width: root.islandTransparent ? 0 : 1
        border.color: ColorUtils.applyAlpha(Appearance.colors.colOnLayer0, 0.10)
        clip: true

        Behavior on color {
            animation: Appearance.animation.elementMoveFast.colorAnimation.createObject(this)
        }

        Item { // Collapsed pill
            id: pill
            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
            }
            height: root.pillHeight
            opacity: Math.max(0, 1 - root.expansion * 2.2)
            visible: opacity > 0.01

            MouseArea {
                id: pillMouseArea
                anchors.fill: parent
                acceptedButtons: Qt.MiddleButton | Qt.BackButton | Qt.ForwardButton | Qt.RightButton | Qt.LeftButton
                cursorShape: Qt.PointingHandCursor
                property real pressX: 0
                property real pressY: 0
                property bool swiped: false

                onPressed: event => {
                    pillMouseArea.pressX = event.x;
                    pillMouseArea.pressY = event.y;
                    pillMouseArea.swiped = false;
                    if (event.button === Qt.MiddleButton) {
                        root.activePlayer?.togglePlaying();
                    } else if (event.button === Qt.BackButton) {
                        root.activePlayer?.previous();
                    } else if (event.button === Qt.ForwardButton || event.button === Qt.RightButton) {
                        root.activePlayer?.next();
                    }
                }
                onReleased: event => {
                    if (event.button !== Qt.LeftButton) return;
                    const dx = event.x - pillMouseArea.pressX;
                    const dy = event.y - pillMouseArea.pressY;
                    if (Math.abs(dx) > 36 && Math.abs(dx) > Math.abs(dy)) {
                        pillMouseArea.swiped = true;
                        root.page = root.page === "media" ? "controls" : "media";
                        GlobalStates.mediaControlsOpen = true;
                    }
                }
                onClicked: event => {
                    if (event.button === Qt.LeftButton && !pillMouseArea.swiped)
                        root.toggle();
                }
            }

            RowLayout {
                anchors {
                    fill: parent
                    leftMargin: 6
                    rightMargin: 10
                }
                spacing: 8

                Rectangle { // Cover art
                    id: artBackground
                    Layout.alignment: Qt.AlignVCenter
                    implicitWidth: root.pillHeight - 10
                    implicitHeight: root.pillHeight - 10
                    radius: 6
                    color: Qt.rgba(1, 1, 1, 0.12)

                    layer.enabled: true
                    layer.effect: OpacityMask {
                        maskSource: Rectangle {
                            width: artBackground.width
                            height: artBackground.height
                            radius: artBackground.radius
                        }
                    }

                    StyledImage {
                        id: artImage
                        anchors.fill: parent
                        source: root.artUrl
                        visible: source.toString() !== ""
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        cache: false
                    }

                    MaterialSymbol {
                        anchors.centerIn: parent
                        visible: artImage.source.toString() === ""
                        text: "music_note"
                        iconSize: 14
                        color: Qt.rgba(1, 1, 1, 0.75)
                    }

                    MouseArea { // Open the player's window
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton
                        cursorShape: Qt.PointingHandCursor
                        hoverEnabled: true
                        onClicked: mouse => {
                            mouse.accepted = true;
                            root.openPlayerApp();
                        }
                        onPressed: mouse => mouse.accepted = true
                    }
                }

                ColumnLayout { // Title + one lyric line
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignVCenter
                    spacing: 0

                    StyledText {
                        Layout.fillWidth: true
                        font.pixelSize: Appearance.font.pixelSize.small
                        font.weight: Font.DemiBold
                        color: Qt.rgba(1, 1, 1, 0.95)
                        elide: Text.ElideRight
                        maximumLineCount: 1
                        text: `${root.cleanedTitle}${root.trackArtist !== "" ? ' • ' + root.trackArtist : ''}`
                    }

                    StyledText {
                        Layout.fillWidth: true
                        font.pixelSize: Appearance.font.pixelSize.smaller
                        color: Qt.rgba(1, 1, 1, 0.6)
                        elide: Text.ElideRight
                        maximumLineCount: 1
                        text: root.currentLyric !== "" ? root.currentLyric : " "
                    }
                }

                Row { // Waveform
                    Layout.alignment: Qt.AlignVCenter
                    spacing: 2

                    Repeater {
                        model: 5
                        Rectangle {
                            required property int index
                            width: 2
                            radius: 1
                            height: 4 + 16 * (root.waveBars[index] ?? 0)
                            anchors.verticalCenter: parent.verticalCenter
                            color: Qt.rgba(1, 1, 1, 0.85)
                            Behavior on height {
                                NumberAnimation { duration: 120; easing.type: Easing.OutQuad }
                            }
                        }
                    }
                }
            }
        }

        Item { // Expanded card
            id: card
            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
            }
            height: root.cardHeight
            opacity: Math.max(0, Math.min(1, (root.expansion - 0.35) / 0.5))
            visible: opacity > 0.01

            // Click on empty parts of the card to collapse, swipe to switch page
            MouseArea {
                id: cardBackgroundArea
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton
                property real pressX: 0
                property bool swiped: false

                onPressed: event => {
                    cardBackgroundArea.pressX = event.x;
                    cardBackgroundArea.swiped = false;
                }
                onReleased: event => {
                    if (!root.expanded) return;
                    const dx = event.x - cardBackgroundArea.pressX;
                    if (Math.abs(dx) > 60) {
                        cardBackgroundArea.swiped = true;
                        root.page = root.page === "media" ? "controls" : "media";
                    }
                }
                onClicked: {
                    if (!cardBackgroundArea.swiped)
                        root.close();
                }
            }

            ColumnLayout {
                anchors {
                    fill: parent
                    margins: 10
                }
                spacing: 6
                visible: !root.controlsPage

                Loader {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    active: root.hasPlayer
                    sourceComponent: PlayerControl {
                        player: root.activePlayer
                        showBackground: false
                        radius: root.islandShape === "round" ? 20 : (root.islandShape === "box" ? 8 : 2)
                        onArtActivated: root.openPlayerApp()
                    }
                }

                StyledText { // Nothing playing placeholder
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    visible: !root.hasPlayer
                    verticalAlignment: Text.AlignVCenter
                    horizontalAlignment: Text.AlignHCenter
                    font.pixelSize: Appearance.font.pixelSize.small
                    color: Qt.rgba(1, 1, 1, 0.6)
                    text: Translation.tr("Nothing playing")
                }

                RowLayout { // Quick actions
                    visible: root.showActions
                    Layout.fillWidth: true
                    Layout.leftMargin: 4
                    Layout.rightMargin: 4
                    Layout.bottomMargin: 2
                    spacing: 6

                    IslandActionButton {
                        visible: root.islandConfig.actions?.settings ?? true
                        icon: "tune"
                        label: Translation.tr("Settings")
                        onActivated: root.openSettings()
                    }
                    IslandActionButton {
                        visible: root.islandConfig.actions?.notifications ?? true
                        icon: "notifications"
                        label: Translation.tr("Notifications")
                        onActivated: root.openNotifications()
                    }
                    IslandActionButton {
                        visible: root.islandConfig.actions?.mixer ?? true
                        icon: "graphic_eq"
                        label: Translation.tr("Mixer")
                        onActivated: root.openMixer()
                    }
                    IslandActionButton {
                        visible: root.islandConfig.actions?.theme ?? true
                        icon: Appearance.m3colors.darkmode ? "light_mode" : "dark_mode"
                        label: Appearance.m3colors.darkmode ? Translation.tr("Light") : Translation.tr("Dark")
                        onActivated: root.toggleTheme()
                    }
                    Item {
                        Layout.fillWidth: true
                    }
                    IslandActionButton {
                        icon: "keyboard_arrow_up"
                        label: Translation.tr("Collapse")
                        onActivated: root.close()
                    }
                }
            }

            ColumnLayout { // Control centre page
                id: controlsPage
                anchors {
                    fill: parent
                    margins: 10
                }
                spacing: 7
                visible: root.controlsPage

                RowLayout { // Header
                    Layout.fillWidth: true
                    spacing: 6

                    StyledText {
                        text: Translation.tr("CONTROLS")
                        font.pixelSize: Appearance.font.pixelSize.smallest
                        font.letterSpacing: 1.4
                        font.weight: Font.DemiBold
                        color: Qt.rgba(1, 1, 1, 0.55)
                    }

                    Row { // Page dots
                        Layout.alignment: Qt.AlignVCenter
                        spacing: 4

                        Rectangle {
                            width: 14
                            height: 3
                            radius: 2
                            color: !root.controlsPage ? Qt.rgba(1, 1, 1, 0.85) : Qt.rgba(1, 1, 1, 0.22)
                            MouseArea {
                                anchors.fill: parent
                                anchors.margins: -5
                                onClicked: root.page = "media"
                            }
                        }
                        Rectangle {
                            width: 14
                            height: 3
                            radius: 2
                            color: root.controlsPage ? Qt.rgba(1, 1, 1, 0.85) : Qt.rgba(1, 1, 1, 0.22)
                            MouseArea {
                                anchors.fill: parent
                                anchors.margins: -5
                                onClicked: root.page = "controls"
                            }
                        }
                    }

                    Item { Layout.fillWidth: true }

                    MaterialSymbol {
                        text: "keyboard_arrow_up"
                        iconSize: 18
                        color: Qt.rgba(1, 1, 1, 0.7)
                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -6
                            onClicked: root.close()
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 5

                    IslandToggle {
                        icon: Network.wifiEnabled ? "wifi" : "wifi_off"
                        label: Translation.tr("Wi-Fi")
                        active: Network.wifiEnabled
                        onActivated: Network.toggleWifi()
                    }
                    IslandToggle {
                        icon: BluetoothStatus.connected ? "bluetooth_connected" : (BluetoothStatus.enabled ? "bluetooth" : "bluetooth_disabled")
                        label: Translation.tr("BT")
                        active: BluetoothStatus.enabled
                        onActivated: {
                            if (Bluetooth.defaultAdapter)
                                Bluetooth.defaultAdapter.enabled = !Bluetooth.defaultAdapter.enabled;
                        }
                    }
                    IslandToggle {
                        icon: "bedtime"
                        label: Translation.tr("Night")
                        active: Hyprsunset.temperatureActive
                        onActivated: Hyprsunset.toggleTemperature()
                    }
                    IslandToggle {
                        icon: Notifications.silent ? "notifications_off" : "notifications"
                        label: Translation.tr("DND")
                        active: Notifications.silent
                        onActivated: Notifications.silent = !Notifications.silent
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 5

                    IslandToggle {
                        icon: Appearance.m3colors.darkmode ? "dark_mode" : "light_mode"
                        label: Appearance.m3colors.darkmode ? Translation.tr("Dark") : Translation.tr("Light")
                        active: Appearance.m3colors.darkmode
                        onActivated: MaterialThemeLoader.toggleLightDark()
                    }
                    IslandToggle {
                        icon: (Audio.source?.audio?.muted ?? false) ? "mic_off" : "mic"
                        label: Translation.tr("Mic")
                        active: Audio.source?.audio?.muted ?? false
                        onActivated: {
                            if (Audio.source?.audio)
                                Audio.source.audio.muted = !Audio.source.audio.muted;
                        }
                    }
                    IslandToggle {
                        icon: "notifications"
                        label: Notifications.list.length > 0 ? String(Notifications.list.length) : Translation.tr("Inbox")
                        active: false
                        onActivated: root.openNotifications()
                    }
                    IslandToggle {
                        icon: "tune"
                        label: Translation.tr("Settings")
                        active: false
                        onActivated: root.openSettings()
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    IslandSlider {
                        Layout.fillWidth: true
                        value: root.brightnessMonitor?.brightness ?? 0
                        icon: "brightness_6"
                        onMoved: value => {
                            root.brightnessMonitor?.setBrightness(value);
                            if (Hyprsunset.gamma !== 100)
                                Hyprsunset.setGamma(100);
                        }
                    }
                    IslandSlider {
                        Layout.fillWidth: true
                        value: Audio.sink?.audio?.volume ?? 0
                        icon: "volume_up"
                        onMoved: value => {
                            if (Audio.sink?.audio)
                                Audio.sink.audio.volume = value;
                        }
                    }
                }
            }
        }
    }

    component IslandToggle: Rectangle {
        id: islandToggle
        property string icon: ""
        property string label: ""
        property bool active: false
        signal activated

        Layout.fillWidth: true
        implicitHeight: 34
        radius: 9
        color: islandToggle.active ? Qt.rgba(1, 1, 1, 0.18) : Qt.rgba(1, 1, 1, 0.06)
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, islandToggle.active ? 0.16 : 0.06)

        RowLayout {
            anchors.centerIn: parent
            spacing: 4

            MaterialSymbol {
                text: islandToggle.icon
                iconSize: 15
                color: Qt.rgba(1, 1, 1, islandToggle.active ? 0.95 : 0.65)
            }
            StyledText {
                text: islandToggle.label
                font.pixelSize: Appearance.font.pixelSize.smallest
                color: Qt.rgba(1, 1, 1, islandToggle.active ? 0.95 : 0.7)
                elide: Text.ElideRight
            }
        }

        HoverHandler {
            cursorShape: Qt.PointingHandCursor
        }

        MouseArea {
            anchors.fill: parent
            onClicked: islandToggle.activated()
        }
    }

    component IslandSlider: Rectangle {
        id: islandSlider
        property real value: 0
        property string icon: ""
        signal moved(real value)

        readonly property real fraction: Math.max(0, Math.min(1, islandSlider.value))

        implicitHeight: 26
        radius: 8
        color: Qt.rgba(1, 1, 1, 0.06)
        clip: true

        Rectangle {
            anchors {
                left: parent.left
                top: parent.top
                bottom: parent.bottom
            }
            width: parent.width * islandSlider.fraction
            color: Qt.rgba(1, 1, 1, 0.18)
        }

        RowLayout {
            anchors {
                fill: parent
                leftMargin: 8
                rightMargin: 8
            }
            spacing: 5

            MaterialSymbol {
                text: islandSlider.icon
                iconSize: 14
                color: Qt.rgba(1, 1, 1, 0.75)
            }
            StyledText {
                Layout.fillWidth: true
                text: Math.round(islandSlider.fraction * 100) + "%"
                font.pixelSize: Appearance.font.pixelSize.smallest
                font.family: Appearance.font.family.monospace
                color: Qt.rgba(1, 1, 1, 0.75)
            }
        }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton
            cursorShape: Qt.PointingHandCursor

            function emitAt(x) {
                islandSlider.moved(Math.max(0, Math.min(1, x / Math.max(1, islandSlider.width))));
            }

            onPressed: mouse => emitAt(mouse.x)
            onPositionChanged: mouse => {
                if (pressed)
                    emitAt(mouse.x);
            }
        }
    }

    component IslandActionButton: Rectangle {
        id: actionButton
        property string icon: ""
        property string label: ""
        signal activated

        Layout.fillWidth: true
        implicitHeight: 34
        radius: 10
        color: actionHover.hovered ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.05)
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.06)

        Behavior on color {
            animation: Appearance.animation.elementMoveFast.colorAnimation.createObject(this)
        }

        RowLayout {
            anchors.centerIn: parent
            spacing: 6
            MaterialSymbol {
                text: actionButton.icon
                iconSize: 17
                color: Qt.rgba(1, 1, 1, 0.9)
            }
            StyledText {
                visible: actionButton.width > 96
                text: actionButton.label
                font.pixelSize: Appearance.font.pixelSize.smaller
                color: Qt.rgba(1, 1, 1, 0.85)
            }
        }

        HoverHandler {
            id: actionHover
            cursorShape: Qt.PointingHandCursor
        }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton
            onClicked: actionButton.activated()
        }
    }
}
