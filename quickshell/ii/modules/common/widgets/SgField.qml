import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.modules.common
import qs.modules.common.functions

// Single line text input with an underline.
TextField {
    id: root
    property int fieldWidth: 180
    signal committed(string text)

    implicitWidth: fieldWidth
    implicitHeight: 32
    Layout.alignment: Qt.AlignVCenter
    Layout.preferredWidth: fieldWidth
    placeholderTextColor: Appearance.colors.colSubtext
    color: Appearance.colors.colOnLayer0
    selectionColor: Appearance.colors.colPrimary
    selectedTextColor: Appearance.colors.colOnPrimary
    font {
        family: Appearance.font.family.monospace
        pixelSize: Appearance.font.pixelSize.smaller
    }
    leftPadding: 8
    rightPadding: 8
    background: Item { // Underline input, no box
        Rectangle {
            anchors {
                left: parent.left
                right: parent.right
                bottom: parent.bottom
            }
            implicitHeight: root.activeFocus ? 2 : 1
            color: root.activeFocus
                ? Appearance.colors.colPrimary
                : ColorUtils.applyAlpha(Appearance.colors.colOnLayer0, 0.14)

            Behavior on implicitHeight {
                animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
            }
        }
    }

    onEditingFinished: root.committed(text)
}
