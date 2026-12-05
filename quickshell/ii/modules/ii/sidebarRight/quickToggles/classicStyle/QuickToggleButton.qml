import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions
import QtQuick

// Square-shouldered toggle tile: tinted when on, hairline when off.
GroupButton {
    id: button
    property string buttonIcon
    baseWidth: 40
    baseHeight: 40
    clickedWidth: baseWidth + 6
    toggled: false
    buttonRadius: 9
    buttonRadiusPressed: 7

    colBackground: ColorUtils.applyAlpha(Appearance.colors.colOnLayer0, 0.05)
    colBackgroundHover: ColorUtils.applyAlpha(Appearance.colors.colOnLayer0, 0.10)
    colBackgroundActive: ColorUtils.applyAlpha(Appearance.colors.colOnLayer0, 0.14)
    colBackgroundToggled: ColorUtils.applyAlpha(Appearance.colors.colPrimary, 0.26)
    colBackgroundToggledHover: ColorUtils.applyAlpha(Appearance.colors.colPrimary, 0.34)
    colBackgroundToggledActive: ColorUtils.applyAlpha(Appearance.colors.colPrimary, 0.44)

    contentItem: MaterialSymbol {
        anchors.centerIn: parent
        iconSize: 21
        fill: toggled ? 1 : 0
        color: toggled ? Appearance.colors.colPrimary : Appearance.colors.colOnLayer1
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        text: buttonIcon

        Behavior on color {
            animation: Appearance.animation.elementMoveFast.colorAnimation.createObject(this)
        }
    }

}
