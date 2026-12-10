import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../Core"
import "../services"
import "../components"

// New-notification toast, shown under the status cluster.
PanelWindow {
    id: win

    screen: Quickshell.screens.length > 0 ? Quickshell.screens[0] : null
    visible: Notify.toastVisible && Notify.toast !== null
    color: "transparent"
    exclusiveZone: 0
    implicitHeight: 132

    anchors {
        top: true
        right: true
    }

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "corvantium:toast"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    mask: Region { item: body }

    Surface {
        id: body

        anchors.right: parent.right
        anchors.rightMargin: 14
        anchors.top: parent.top
        anchors.topMargin: 44
        width: 336
        height: content.implicitHeight + 22
        radius: Theme.r4

        opacity: Notify.toastVisible ? 1 : 0
        transform: Translate {
            x: Notify.toastVisible ? 0 : 18
            Behavior on x { NumberAnimation { duration: Motion.base; easing.type: Motion.outQuint } }
        }
        Behavior on opacity { NumberAnimation { duration: Motion.base; easing.type: Motion.outCurve } }

        HoverHandler {
            onHoveredChanged: Notify.toastHovered = hovered
        }

        TapHandler {
            onTapped: {
                if (Notify.toast)
                    Notify.dismiss(Notify.toast);
            }
        }

        ColumnLayout {
            id: content
            anchors.fill: parent
            anchors.margins: 11
            spacing: 4

            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Rectangle {
                    width: 5
                    height: 5
                    radius: 3
                    color: Theme.accent
                }
                Text {
                    Layout.fillWidth: true
                    text: Notify.toast ? Notify.toast.appName.toUpperCase() : ""
                    color: Theme.accent
                    font.family: Theme.mono
                    font.pixelSize: 8
                    font.letterSpacing: 1
                    elide: Text.ElideRight
                }
                Text {
                    text: "now"
                    color: Theme.inkFaint
                    font.family: Theme.mono
                    font.pixelSize: 8
                }
            }

            Text {
                Layout.fillWidth: true
                text: Notify.toast ? Notify.toast.summary : ""
                color: Theme.ink
                font.family: Theme.sans
                font.pixelSize: Theme.bodyLarge
                font.weight: Font.DemiBold
                elide: Text.ElideRight
                maximumLineCount: 1
            }

            Text {
                Layout.fillWidth: true
                visible: text !== ""
                text: Notify.toast ? Notify.toast.body : ""
                color: Theme.inkDim
                font.family: Theme.sans
                font.pixelSize: Theme.micro
                wrapMode: Text.WordWrap
                maximumLineCount: 2
                elide: Text.ElideRight
            }
        }
    }
}
