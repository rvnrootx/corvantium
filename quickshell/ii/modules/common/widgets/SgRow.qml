import QtQuick
import QtQuick.Layouts
import qs.modules.common
import qs.modules.common.widgets

// Label (and optional description) on the left, control on the right.
RowLayout {
    id: root
    property string label: ""
    property string description: ""
    property string valueText: ""

    Layout.fillWidth: true
    Layout.topMargin: 5
    Layout.bottomMargin: 5
    spacing: 14
    implicitHeight: Math.max(labelColumn.implicitHeight, 30)

    ColumnLayout {
        id: labelColumn
        Layout.fillWidth: true
        Layout.alignment: Qt.AlignVCenter
        spacing: 1

        StyledText {
            Layout.fillWidth: true
            text: root.label
            font.pixelSize: Appearance.font.pixelSize.small
            font.weight: Font.Medium
            color: Appearance.colors.colOnLayer0
        }
        StyledText {
            Layout.fillWidth: true
            visible: root.description !== ""
            text: root.description
            wrapMode: Text.WordWrap
            font.pixelSize: Appearance.font.pixelSize.smallest
            color: Appearance.colors.colSubtext
        }
    }

    StyledText {
        visible: root.valueText !== ""
        Layout.alignment: Qt.AlignVCenter
        text: root.valueText
        font.pixelSize: Appearance.font.pixelSize.smaller
        font.family: Appearance.font.family.monospace
        color: Appearance.colors.colSubtext
    }
}
