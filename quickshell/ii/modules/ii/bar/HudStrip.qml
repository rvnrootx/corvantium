import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import qs
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions
import qs.services

// Live performance readout for the bar: CPU, GPU, VRAM, RAM, temperature and FPS.
// Clicking it drops a detail card down from the bar, which fades away on its own.
Item {
    id: root

    readonly property var perf: Config.options?.bar?.perf ?? ({})
    readonly property bool hasFps: HudStats.fps >= 0
    readonly property color labelColor: ColorUtils.applyAlpha(Appearance.colors.colOnLayer0, 0.55)
    readonly property string hudShape: root.perf.shape ?? "round"

    readonly property bool expanded: GlobalStates.hudExpanded

    function setExpanded(value) {
        GlobalStates.hudExpanded = value;
    }
    // Exposed so the bar window can grow its input region while the card is open.
    // A Region only reads an item's geometry, never its opacity or visibility, so
    // the closed card must report an empty rectangle or it keeps swallowing
    // clicks on the window underneath it.
    property alias detailMaskItem: detailMask
    Item {
        id: detailMask
        visible: false
        x: detailCard.x
        y: detailCard.y
        width: (root.expanded && root.visible) ? detailCard.width : 0
        height: (root.expanded && root.visible) ? detailCard.implicitHeight : 0
    }

    function pad(value) {
        const text = String(Math.round(value));
        return text.length >= 3 ? text : (" ".repeat(3 - text.length) + text);
    }

    readonly property var metrics: {
        const p = root.perf;
        const list = [];
        if (p.showCpu ?? true)
            list.push({ icon: "developer_board", value: pad(ResourceUsage.cpuUsage * 100) + "%",
                        danger: ResourceUsage.cpuUsage * 100 >= 90 });
        if ((p.showGpu ?? true) && HudStats.hasGpu)
            list.push({ icon: "videogame_asset", value: pad(HudStats.gpuUsage) + "%",
                        danger: HudStats.gpuUsage >= 96 });
        if ((p.showVram ?? true) && HudStats.hasGpu && HudStats.vramTotal > 0)
            list.push({ icon: "memory", danger: false,
                        value: `${(HudStats.vramUsed / 1024).toFixed(1)}/${(HudStats.vramTotal / 1024).toFixed(0)}G` });
        if (p.showRam ?? true)
            list.push({ icon: "storage", value: pad(ResourceUsage.memoryUsedPercentage * 100) + "%",
                        danger: ResourceUsage.memoryUsedPercentage * 100 >= 92 });
        if (p.showTemp ?? true) {
            const temp = HudStats.hasGpu ? HudStats.gpuTemp : HudStats.cpuTemp;
            list.push({ icon: "thermostat", value: Math.round(temp) + "°", danger: temp >= 85 });
        }
        if (p.showFps ?? true)
            list.push({ icon: "speed", danger: false, dim: !root.hasFps,
                        value: root.hasFps ? String(Math.round(HudStats.fps)) : "--" });
        return list;
    }

    readonly property var details: {
        const rows = [
            { label: Translation.tr("CPU load"), value: Math.round(ResourceUsage.cpuUsage * 100) + " %" },
            { label: Translation.tr("CPU temp"), value: Math.round(HudStats.cpuTemp) + " °C" },
        ];
        if (HudStats.hasGpu) {
            rows.push({ label: Translation.tr("GPU load"), value: Math.round(HudStats.gpuUsage) + " %" });
            rows.push({ label: Translation.tr("GPU temp"), value: Math.round(HudStats.gpuTemp) + " °C" });
            rows.push({ label: Translation.tr("VRAM"),
                        value: `${(HudStats.vramUsed / 1024).toFixed(1)} / ${(HudStats.vramTotal / 1024).toFixed(0)} GB` });
        }
        rows.push({ label: Translation.tr("Memory"),
                    value: `${(ResourceUsage.memoryUsed / 1048576).toFixed(1)} / ${(ResourceUsage.memoryTotal / 1048576).toFixed(0)} GB` });
        rows.push({ label: Translation.tr("FPS"), value: root.hasFps ? String(Math.round(HudStats.fps)) : Translation.tr("no game") });
        return rows;
    }

    visible: (perf.enable ?? true) && metrics.length > 0
    implicitWidth: row.implicitWidth
    implicitHeight: Appearance.sizes.barHeight

    Rectangle { // Optional strip background
        visible: root.perf.background ?? false
        anchors {
            fill: row
            margins: -8
            topMargin: -4
            bottomMargin: -4
        }
        radius: root.hudShape === "round" ? height / 2 : (root.hudShape === "box" ? 8 : 0)
        color: ColorUtils.applyAlpha(Appearance.colors.colOnLayer0, 0.07)
        border.width: 1
        border.color: ColorUtils.applyAlpha(Appearance.colors.colOnLayer0, 0.06)
    }

    RowLayout {
        id: row
        anchors.verticalCenter: parent.verticalCenter
        spacing: 9

        Repeater {
            model: root.metrics

            RowLayout {
                spacing: 3

                MaterialSymbol {
                    Layout.alignment: Qt.AlignVCenter
                    text: modelData.icon
                    iconSize: Appearance.font.pixelSize.small
                    color: modelData.danger ? Appearance.colors.colError : root.labelColor
                }

                StyledText {
                    Layout.alignment: Qt.AlignVCenter
                    text: modelData.value
                    font.pixelSize: Appearance.font.pixelSize.smaller
                    font.family: Appearance.font.family.monospace
                    font.weight: Font.Medium
                    color: modelData.danger
                        ? Appearance.colors.colError
                        : modelData.dim ? root.labelColor : Appearance.colors.colOnLayer0
                }
            }
        }
    }

    // Strip: click toggles the detail card, other buttons pass through untouched
    MouseArea {
        id: stripArea
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton
        cursorShape: Qt.PointingHandCursor
        onClicked: root.setExpanded(!root.expanded)
        onEntered: hideTimer.restart()
    }

    // Detail card
    Rectangle {
        id: detailCard
        visible: opacity > 0.01
        opacity: root.expanded ? 1 : 0
        x: 0
        y: Appearance.sizes.barHeight + 2
        width: 268
        implicitHeight: detailColumn.implicitHeight + 24
        radius: 14
        color: ColorUtils.applyAlpha(Appearance.colors.colLayer0, 0.97)
        border.width: 1
        border.color: Appearance.colors.colLayer0Border

        Behavior on opacity {
            NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
        }

        ColumnLayout {
            id: detailColumn
            anchors {
                fill: parent
                margins: 12
            }
            spacing: 6

            Repeater {
                model: root.details

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    StyledText {
                        Layout.fillWidth: true
                        text: modelData.label
                        font.pixelSize: Appearance.font.pixelSize.smallest
                        color: Appearance.colors.colSubtext
                    }
                    StyledText {
                        text: modelData.value
                        font.pixelSize: Appearance.font.pixelSize.smallest
                        font.family: Appearance.font.family.monospace
                        font.weight: Font.Medium
                        color: Appearance.colors.colOnLayer0
                    }
                }
            }
        }

        HoverHandler {
            onHoveredChanged: {
                if (hovered) hideTimer.restart();
                if (!hovered && root.expanded) hideTimer.restart();
            }
        }

        MouseArea {
            anchors.fill: parent
        }
    }

    Timer {
        id: hideTimer
        interval: 3600
        repeat: false
        running: root.expanded
        onTriggered: root.setExpanded(false)
    }

    Connections {
        target: GlobalStates
        function onHudExpandedChanged() {
            if (GlobalStates.hudExpanded) hideTimer.restart();
        }
    }

    IpcHandler {
        target: "hud"

        function toggle(): void {
            root.setExpanded(!root.expanded);
        }

        function expand(): void {
            root.setExpanded(true);
        }

        function collapse(): void {
            root.setExpanded(false);
        }
    }
}
