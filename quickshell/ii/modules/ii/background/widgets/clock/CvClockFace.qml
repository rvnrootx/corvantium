import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions

// Corvantium clock: accent spine, tabular time with a small seconds/meridiem
// column, and a letterspaced date line. Corner shape follows the clock config.
Item {
    id: root

    property color colText: Appearance.colors.colOnLayer0
    property var textHorizontalAlignment: Text.AlignHCenter

    readonly property var cv: Config.options.background.widgets.clock.cv
    readonly property int timeSize: cv.size ?? 116
    readonly property bool use24h: cv.use24h ?? true
    readonly property bool showSeconds: cv.showSeconds ?? false
    readonly property bool showDate: cv.showDate ?? true
    readonly property string shape: cv.shape ?? "round"
    readonly property real panelRadius: root.shape === "round" ? 20 : (root.shape === "box" ? 10 : 2)

    readonly property int hour24: DateTime.clock.hours
    readonly property int hour12: hour24 % 12 === 0 ? 12 : hour24 % 12
    readonly property string hourText: (root.use24h ? String(hour24) : String(hour12)).padStart(2, "0")
    readonly property string minuteText: String(DateTime.clock.minutes).padStart(2, "0")
    readonly property string secondText: String(DateTime.clock.seconds).padStart(2, "0")
    readonly property string meridiem: root.use24h ? "" : (hour24 < 12 ? "AM" : "PM")

    implicitWidth: clockColumn.implicitWidth + (accent.width + clockColumn.anchors.leftMargin)
    implicitHeight: Math.max(accent.implicitHeight, clockColumn.implicitHeight)

    Rectangle { // Optional frosted panel
        visible: root.cv.showPanel ?? false
        anchors.fill: clockColumn
        anchors.margins: -20
        radius: root.panelRadius
        color: ColorUtils.applyAlpha(Appearance.colors.colLayer0, 0.55)
        border.width: 1
        border.color: ColorUtils.applyAlpha(Appearance.colors.colOnLayer0, 0.08)
    }

    Rectangle { // Accent spine
        id: accent
        anchors {
            left: parent.left
            verticalCenter: clockColumn.verticalCenter
        }
        implicitWidth: 3
        implicitHeight: root.timeSize * 0.74
        radius: Appearance.boxy ? 1 : 2
        color: Appearance.colors.colPrimary
    }

    ColumnLayout {
        id: clockColumn
        anchors {
            left: accent.right
            leftMargin: 16
            verticalCenter: parent.verticalCenter
        }
        spacing: 0

        RowLayout {
            Layout.alignment: Qt.AlignLeft
            spacing: 8

            StyledText {
                text: `${root.hourText}:${root.minuteText}`
                color: root.colText
                font.pixelSize: root.timeSize
                font.weight: Font.DemiBold
                font.family: Appearance.font.family.monospace
                font.letterSpacing: -3
            }

            ColumnLayout { // Seconds and meridiem stack, so the hour stays dominant
                Layout.alignment: Qt.AlignBottom
                Layout.bottomMargin: Math.round(root.timeSize * 0.16)
                spacing: 0

                StyledText {
                    visible: root.showSeconds
                    text: root.secondText
                    color: ColorUtils.applyAlpha(root.colText, 0.7)
                    font.pixelSize: Math.round(root.timeSize * 0.22)
                    font.family: Appearance.font.family.monospace
                }
                StyledText {
                    visible: root.meridiem !== ""
                    text: root.meridiem
                    color: Appearance.colors.colPrimary
                    font.pixelSize: Math.round(root.timeSize * 0.17)
                    font.weight: Font.DemiBold
                    font.letterSpacing: 1.2
                }
            }
        }

        StyledText { // Date line
            visible: root.showDate
            Layout.alignment: Qt.AlignLeft
            Layout.topMargin: -Math.round(root.timeSize * 0.06)
            text: DateTime.longDate.toUpperCase()
            color: ColorUtils.applyAlpha(root.colText, 0.62)
            font.pixelSize: Math.max(11, Math.round(root.timeSize * 0.15))
            font.letterSpacing: 2.6
        }
    }

    opacity: root.cv.opacity ?? 1.0
}
