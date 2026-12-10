import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Item {
    id: root
    required property var scopeRoot
    property int sidebarPadding: 10
    anchors.fill: parent
    property bool translatorEnabled: Config.options.sidebar.translator.enable
    property var tabButtonList: [
        { "icon": "edit_note", "name": Translation.tr("Notepad") },
        ...(root.translatorEnabled ? [{ "icon": "translate", "name": Translation.tr("Translator") }] : []),
    ]
    property int tabCount: swipeView.count

    function focusActiveItem() {
        const item = swipeView.currentItem;
        if (item && item.focusEditor) item.focusEditor();
        else if (item) item.forceActiveFocus();
    }

    Connections {
        target: LeftPanel
        // The surface needs the keyboard before the text area can take it.
        function onNotepadShown() {
            focusTimer.restart();
        }
    }

    Timer {
        id: focusTimer
        interval: 0
        onTriggered: root.focusActiveItem()
    }

    Keys.onPressed: (event) => {
        if (event.modifiers === Qt.ControlModifier) {
            if (event.key === Qt.Key_PageDown) {
                swipeView.incrementCurrentIndex()
                event.accepted = true;
            }
            else if (event.key === Qt.Key_PageUp) {
                swipeView.decrementCurrentIndex()
                event.accepted = true;
            }
        }
    }

    ColumnLayout {
        anchors {
            fill: parent
            margins: sidebarPadding
        }
        spacing: 10

        RowLayout { // Tile header, aligned to the top-left corner
            Layout.fillWidth: true
            spacing: 4

            Repeater {
                model: root.tabButtonList

                Rectangle {
                    id: tabTile
                    required property var modelData
                    required property int index
                    readonly property bool active: swipeView.currentIndex === tabTile.index

                    implicitWidth: tabRow.implicitWidth + 20
                    implicitHeight: 30
                    radius: 6
                    color: tabTile.active
                        ? ColorUtils.applyAlpha(Appearance.colors.colPrimary, 0.14)
                        : (tabHover.hovered ? ColorUtils.applyAlpha(Appearance.colors.colOnLayer0, 0.05) : "transparent")

                    Behavior on color {
                        animation: Appearance.animation.elementMoveFast.colorAnimation.createObject(this)
                    }

                    RowLayout {
                        id: tabRow
                        anchors.centerIn: parent
                        spacing: 7

                        MaterialSymbol {
                            text: tabTile.modelData.icon
                            iconSize: 17
                            fill: tabTile.active ? 1 : 0
                            color: tabTile.active ? Appearance.colors.colPrimary : Appearance.colors.colSubtext
                        }
                        StyledText {
                            text: tabTile.modelData.name
                            font.pixelSize: Appearance.font.pixelSize.smaller
                            font.letterSpacing: tabTile.active ? 1.0 : 0.3
                            font.weight: tabTile.active ? Font.DemiBold : Font.Normal
                            color: tabTile.active ? Appearance.colors.colOnLayer0 : Appearance.colors.colSubtext
                        }
                    }

                    Rectangle { // Accent underline
                        anchors {
                            left: parent.left
                            right: parent.right
                            bottom: parent.bottom
                            leftMargin: 8
                            rightMargin: 8
                        }
                        implicitHeight: 2
                        radius: 1
                        color: Appearance.colors.colPrimary
                        opacity: tabTile.active ? 1 : 0

                        Behavior on opacity {
                            animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
                        }
                    }

                    HoverHandler {
                        id: tabHover
                        cursorShape: Qt.PointingHandCursor
                    }

                    MouseArea {
                        anchors.fill: parent
                        onClicked: swipeView.setCurrentIndex(tabTile.index)
                    }
                }
            }

            Item {
                Layout.fillWidth: true
            }

            StyledText { // Section counter
                text: `${swipeView.currentIndex + 1}/${Math.max(1, root.tabButtonList.length)}`
                font.pixelSize: Appearance.font.pixelSize.smallest
                font.family: Appearance.font.family.monospace
                color: Appearance.colors.colSubtext
            }

        }

        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            implicitWidth: swipeView.implicitWidth
            implicitHeight: swipeView.implicitHeight
            radius: 8
            color: ColorUtils.applyAlpha(Appearance.colors.colOnLayer0, 0.03)
            border.width: 1
            border.color: ColorUtils.applyAlpha(Appearance.colors.colOnLayer0, 0.07)

            SwipeView { // Content pages
                id: swipeView
                anchors.fill: parent
                spacing: 10
                currentIndex: 0
                clip: true

                contentChildren: [
                    notepad.createObject(),
                    ...(root.translatorEnabled ? [translator.createObject()] : []),
                ]
            }
        }
    }

    Component {
        id: notepad
        Notepad {}
    }
    Component {
        id: translator
        Translator {}
    }
}
