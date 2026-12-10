import QtQuick

// Pointer feedback for a custom-drawn control.
Item {
    id: root

    property bool interactive: true
    property bool hovered: hoverHandler.hovered
    property bool down: tapHandler.pressed
    readonly property bool active: root.hovered || root.down

    signal clicked()
    signal rightClicked()

    implicitWidth: 0
    implicitHeight: 0

    HoverHandler {
        id: hoverHandler
        enabled: root.interactive
        cursorShape: root.interactive ? Qt.PointingHandCursor : Qt.ArrowCursor
    }

    TapHandler {
        id: tapHandler
        enabled: root.interactive
        acceptedButtons: Qt.LeftButton
        onTapped: root.clicked()
    }

    TapHandler {
        enabled: root.interactive
        acceptedButtons: Qt.RightButton
        onTapped: root.rightClicked()
    }
}
