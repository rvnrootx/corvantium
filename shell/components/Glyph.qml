import QtQuick
import "../Core"

Text {
    id: root

    property string name: "dot"
    property int size: 14
    property color tint: Theme.inkSoft

    text: Glyphs.get(root.name)
    color: root.tint
    font.family: Theme.mono
    font.pixelSize: root.size
    font.weight: Font.Medium
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
    renderType: Text.NativeRendering
    Accessible.ignored: true
}
