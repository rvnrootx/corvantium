import QtQuick

// Translucent Corvantium surface for centred overlay panels.
Item {
    id: root

    default property alias contentData: contentLayer.data

    property real cornerRadius: 20
    property color rimColor: "#4d8b78cf"
    property color topTint: "#f21a1626"
    property color bottomTint: "#f70d0b14"

    Rectangle {
        anchors.fill: parent
        radius: root.cornerRadius
        border.width: 1
        border.color: root.rimColor
        gradient: Gradient {
            GradientStop { position: 0.0; color: root.topTint }
            GradientStop { position: 1.0; color: root.bottomTint }
        }
    }

    Rectangle {
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: 1
        height: 1
        radius: 1
        color: "#1affffff"
        opacity: 0.5
    }

    Item {
        id: contentLayer
        anchors.fill: parent
    }
}
