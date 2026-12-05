import QtQuick
import QtQuick.Layouts
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions

// Flat hairline panel with a rule-separated header. No shadows, no heavy rounding:
// the label rule and the accent tick are what identify a group.
Rectangle {
    id: root
    property string title: ""
    property string hint: ""
    default property alias contentData: body.data

    Layout.fillWidth: true
    implicitHeight: layout.implicitHeight + 30
    radius: 10
    color: ColorUtils.applyAlpha(Appearance.colors.colOnLayer0, Appearance.m3colors.darkmode ? 0.03 : 0.02)
    border.width: 1
    border.color: ColorUtils.applyAlpha(Appearance.colors.colOnLayer0, 0.09)

    ColumnLayout {
        id: layout
        anchors {
            left: parent.left
            right: parent.right
            top: parent.top
            margins: 15
        }
        spacing: 4

        Item {
            visible: root.title !== ""
            Layout.fillWidth: true
            implicitHeight: headerRow.implicitHeight + 8

            RowLayout {
                id: headerRow
                anchors {
                    left: parent.left
                    right: parent.right
                    top: parent.top
                }
                spacing: 8

                Rectangle {
                    implicitWidth: 3
                    implicitHeight: 10
                    radius: 1
                    color: Appearance.colors.colPrimary
                }
                StyledText {
                    text: root.title.toUpperCase()
                    font.pixelSize: Appearance.font.pixelSize.smallest
                    font.weight: Font.DemiBold
                    font.letterSpacing: 1.7
                    color: Appearance.colors.colSubtext
                }
                Rectangle { // Rule
                    Layout.fillWidth: true
                    implicitHeight: 1
                    color: ColorUtils.applyAlpha(Appearance.colors.colOnLayer0, 0.07)
                }
                StyledText {
                    text: root.hint
                    font.pixelSize: Appearance.font.pixelSize.smallest
                    font.family: Appearance.font.family.monospace
                    color: Appearance.colors.colSubtext
                }
            }
        }

        ColumnLayout {
            id: body
            Layout.fillWidth: true
            spacing: 3
        }
    }
}
