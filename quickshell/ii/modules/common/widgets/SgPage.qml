import QtQuick
import QtQuick.Layouts
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions

// Scrollable page: kicker, headline, accent rule, then cards.
Flickable {
    id: root
    property string title: ""
    property string subtitle: ""
    property string kicker: "CORVANTIUM"
    default property alias contentData: contentColumn.data

    clip: true
    contentHeight: contentColumn.implicitHeight + 44
    boundsBehavior: Flickable.StopAtBounds
    flickableDirection: Flickable.VerticalFlick

    ColumnLayout {
        id: contentColumn
        x: 30
        y: 22
        width: Math.max(0, root.width - 60)
        spacing: 14

        ColumnLayout { // Header
            Layout.fillWidth: true
            Layout.bottomMargin: 8
            spacing: 3

            StyledText {
                text: `${root.kicker} / ${root.title.toUpperCase()}`
                font.pixelSize: Appearance.font.pixelSize.smallest
                font.family: Appearance.font.family.monospace
                font.letterSpacing: 1.2
                color: Appearance.colors.colPrimary
            }
            StyledText {
                text: root.title
                font.pixelSize: Math.round(27 * Appearance.font.scale)
                font.weight: Font.DemiBold
                color: Appearance.colors.colOnLayer0
            }
            StyledText {
                Layout.fillWidth: true
                visible: root.subtitle !== ""
                Layout.topMargin: 2
                text: root.subtitle
                wrapMode: Text.WordWrap
                font.pixelSize: Appearance.font.pixelSize.small
                color: Appearance.colors.colSubtext
            }
            Rectangle { // Accent rule
                Layout.topMargin: 8
                implicitWidth: 56
                implicitHeight: 2
                radius: 1
                color: Appearance.colors.colPrimary
            }
        }
    }
}
