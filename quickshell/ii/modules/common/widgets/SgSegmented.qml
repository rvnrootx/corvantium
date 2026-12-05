import QtQuick
import QtQuick.Layouts
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions

// Underline selector: no filled capsule, the active option owns the accent line.
Item {
    id: root
    property var options: []
    property var currentValue: null
    property string displayKey: "label"

    signal selected(var value)

    implicitWidth: Math.max(segments.implicitWidth, 120)
    implicitHeight: 30
    Layout.alignment: Qt.AlignVCenter

    Rectangle { // Baseline
        anchors {
            left: parent.left
            right: parent.right
            bottom: parent.bottom
        }
        implicitHeight: 1
        color: ColorUtils.applyAlpha(Appearance.colors.colOnLayer0, 0.10)
    }

    Row {
        id: segments
        anchors {
            left: parent.left
            verticalCenter: parent.verticalCenter
        }
        spacing: 16

        Repeater {
            model: root.options
            delegate: Item {
                id: segment
                required property var modelData
                readonly property bool active: String(root.currentValue) === String(modelData.value)

                width: segmentLabel.implicitWidth + 4
                height: 30

                StyledText {
                    id: segmentLabel
                    anchors.centerIn: parent
                    text: (segment.modelData[root.displayKey] ?? String(segment.modelData.value))
                    font.pixelSize: Appearance.font.pixelSize.smaller
                    font.weight: segment.active ? Font.DemiBold : Font.Normal
                    color: segment.active ? Appearance.colors.colOnLayer0
                        : (segmentHover.hovered ? Appearance.colors.colOnLayer0 : Appearance.colors.colSubtext)
                }

                Rectangle { // Active underline
                    anchors {
                        left: parent.left
                        right: parent.right
                        bottom: parent.bottom
                    }
                    implicitHeight: 2
                    radius: 1
                    color: Appearance.colors.colPrimary
                    scale: segment.active ? 1 : 0
                    transformOrigin: Item.Bottom

                    Behavior on scale {
                        animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
                    }
                }

                HoverHandler {
                    id: segmentHover
                    cursorShape: Qt.PointingHandCursor
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: {
                        root.currentValue = segment.modelData.value;
                        root.selected(segment.modelData.value);
                    }
                }
            }
        }
    }
}
