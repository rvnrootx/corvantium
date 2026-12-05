import QtQuick
import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets

// Bar button that opens the left sidebar. Uses a Material symbol (a pen by
// default) so it reads as "notepad", with the old icon set as a fallback.
RippleButton {
    id: root

    property bool showPing: false
    property bool translatorEnabled: Config.options.sidebar.translator.enable
    readonly property bool useSymbol: (Config.options.bar.leftSidebarIcon ?? "") !== ""
    visible: root.useSymbol || root.translatorEnabled

    property real buttonPadding: 5
    implicitWidth: 19.5 + buttonPadding * 2
    implicitHeight: 19.5 + buttonPadding * 2
    buttonRadius: Appearance.boxy ? Appearance.rounding.small : Appearance.rounding.full
    colBackgroundHover: Appearance.colors.colLayer1Hover
    colRipple: Appearance.colors.colLayer1Active
    colBackgroundToggled: Appearance.colors.colSecondaryContainer
    colBackgroundToggledHover: Appearance.colors.colSecondaryContainerHover
    colRippleToggled: Appearance.colors.colSecondaryContainerActive
    toggled: GlobalStates.sidebarLeftOpen

    onPressed: {
        GlobalStates.sidebarLeftOpen = !GlobalStates.sidebarLeftOpen;
    }

    Connections {
        target: GlobalStates
        function onSidebarLeftOpenChanged() {
            root.showPing = false;
        }
    }

    Item {
        id: iconSlot
        anchors.centerIn: parent
        implicitWidth: 19.5
        implicitHeight: 19.5

        Loader {
            anchors.fill: parent
            visible: root.useSymbol
            active: root.useSymbol
            sourceComponent: MaterialSymbol {
                anchors.centerIn: parent
                text: Config.options.bar.leftSidebarIcon
                iconSize: 19
                fill: GlobalStates.sidebarLeftOpen ? 1 : 0
                color: Appearance.colors.colOnLayer0
            }
        }

        CustomIcon {
            visible: !root.useSymbol
            anchors.centerIn: parent
            width: 19.5
            height: 19.5
            source: Config.options.bar.topLeftIcon == 'distro' ? SystemInfo.distroIcon : `${Config.options.bar.topLeftIcon}-symbolic`
            colorize: true
            color: Appearance.colors.colOnLayer0
        }

        Rectangle { // Unread / activity dot
            opacity: root.showPing ? 1 : 0
            visible: opacity > 0
            anchors {
                bottom: parent.bottom
                right: parent.right
                bottomMargin: -2
                rightMargin: -2
            }
            implicitWidth: 8
            implicitHeight: 8
            radius: Appearance.boxy ? 2 : 4
            color: Appearance.colors.colTertiary

            Behavior on opacity {
                animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
            }
        }
    }
}
