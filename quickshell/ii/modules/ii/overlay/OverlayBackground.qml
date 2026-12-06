import QtQuick
import qs.modules.common
import qs.modules.common.functions

Rectangle {
    id: contentItem
    anchors.fill: parent
    color: "transparent"
    gradient: Gradient {
        orientation: Gradient.Vertical
        GradientStop {
            position: 0.0
            color: Appearance.colors.colLayer2Base
        }
        GradientStop {
            position: 1.0
            color: Appearance.colors.colLayer1Base
        }
    }
    border.width: 1
    border.color: ColorUtils.transparentize(Appearance.colors.colOutlineVariant, 0.75)
}
