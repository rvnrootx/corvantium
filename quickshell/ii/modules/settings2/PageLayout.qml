import QtQuick
import QtQuick.Layouts
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions

// Placement: one line per element, like a game's keybind screen.
// X/Y are pixels from the element's slot. W/H scale that element in percent,
// with no practical upper limit, so anything can be made any size and moved
// anywhere along the bar.
SgPage {
    id: root
    title: "Placement"
    subtitle: "Move and resize anything. Changes apply immediately."

    readonly property var elements: [
        { key: "sidebar", label: "Notepad button" },
        { key: "workspaces", label: "Workspaces" },
        { key: "island", label: "Dynamic island" },
        { key: "hud", label: "Performance strip" },
        { key: "clock", label: "Clock" },
        { key: "battery", label: "Battery" },
        { key: "status", label: "Status icons" },
        { key: "network", label: "Wi-Fi icon" },
        { key: "bluetooth", label: "Bluetooth icon" },
        { key: "tray", label: "System tray" },
        { key: "weather", label: "Weather" }
    ]

    readonly property var order: Config.options.bar.rightOrder ?? []
    readonly property var orderNames: ({
        "clock": "Clock",
        "battery": "Battery",
        "status": "Status icons",
        "tray": "System tray",
        "spacer": "Gap",
        "weather": "Weather"
    })

    function entryFor(key) {
        return Config.options.bar.offsets[key];
    }

    function scalePercent(key, axis) {
        const value = root.entryFor(key)[axis];
        return Math.round((value === undefined ? 1 : value) * 100);
    }

    function move(index, delta) {
        const next = (root.order ?? []).slice();
        const target = index + delta;
        if (target < 0 || target >= next.length) return;
        const [item] = next.splice(index, 1);
        next.splice(target, 0, item);
        Config.options.bar.rightOrder = next;
    }

    function resetEntry(key) {
        const entry = root.entryFor(key);
        entry.x = 0;
        entry.y = 0;
        entry.scaleX = 1;
        entry.scaleY = 1;
    }

    component ColumnLabel: StyledText {
        Layout.preferredWidth: 94
        horizontalAlignment: Text.AlignHCenter
        font.pixelSize: Appearance.font.pixelSize.smallest
        font.family: Appearance.font.family.monospace
        font.letterSpacing: 1
        color: Appearance.colors.colSubtext
    }

    SgCard {
        title: "Bar elements"
        hint: "X / Y pixels · W / H percent"

        RowLayout { // Header
            Layout.fillWidth: true
            Layout.topMargin: 2
            Layout.bottomMargin: 2
            spacing: 6

            StyledText {
                Layout.fillWidth: true
                text: "ELEMENT"
                font.pixelSize: Appearance.font.pixelSize.smallest
                font.family: Appearance.font.family.monospace
                font.letterSpacing: 1
                color: Appearance.colors.colSubtext
            }
            ColumnLabel { text: "X" }
            ColumnLabel { text: "Y" }
            ColumnLabel { text: "W %" }
            ColumnLabel { text: "H %" }
            Item { implicitWidth: 26 }
        }

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 1
            color: ColorUtils.applyAlpha(Appearance.colors.colOnLayer0, 0.08)
        }

        Repeater {
            model: root.elements

            RowLayout {
                required property var modelData

                Layout.fillWidth: true
                Layout.topMargin: 1
                Layout.bottomMargin: 1
                spacing: 6

                StyledText {
                    Layout.fillWidth: true
                    text: modelData.label
                    font.pixelSize: Appearance.font.pixelSize.small
                    color: Appearance.colors.colOnLayer0
                }

                SgNumber {
                    value: root.entryFor(modelData.key).x
                    from: -10000
                    to: 10000
                    stepSize: 4
                    onChanged: value => root.entryFor(modelData.key).x = value
                }
                SgNumber {
                    value: root.entryFor(modelData.key).y
                    from: -10000
                    to: 10000
                    stepSize: 4
                    onChanged: value => root.entryFor(modelData.key).y = value
                }
                SgNumber {
                    value: root.scalePercent(modelData.key, "scaleX")
                    from: 10
                    to: 2000
                    stepSize: 5
                    onChanged: value => root.entryFor(modelData.key).scaleX = value / 100
                }
                SgNumber {
                    value: root.scalePercent(modelData.key, "scaleY")
                    from: 10
                    to: 2000
                    stepSize: 5
                    onChanged: value => root.entryFor(modelData.key).scaleY = value / 100
                }

                SgButton {
                    icon: "restart_alt"
                    onActivated: root.resetEntry(modelData.key)
                }
            }
        }
    }

    SgCard {
        title: "Right side order"
        hint: "top of the list sits at the right edge"

        Repeater {
            model: root.order

            RowLayout {
                required property string modelData
                required property int index

                Layout.fillWidth: true
                Layout.topMargin: 1
                Layout.bottomMargin: 1
                spacing: 6

                StyledText {
                    Layout.fillWidth: true
                    text: root.orderNames[modelData] ?? modelData
                    font.pixelSize: Appearance.font.pixelSize.small
                    color: Appearance.colors.colOnLayer0
                }

                SgButton {
                    icon: "arrow_upward"
                    onActivated: root.move(index, -1)
                }
                SgButton {
                    icon: "arrow_downward"
                    onActivated: root.move(index, 1)
                }
            }
        }

        SgRow {
            label: "Reset order"

            SgButton {
                label: "Default"
                onActivated: Config.options.bar.rightOrder = ["clock", "battery", "status", "tray", "spacer", "weather"]
            }
        }
    }

    SgCard {
        title: "Spacing"
        hint: "gap between modules"

        SgRow {
            label: "Gap between modules"

            SgSlider {
                from: 0
                to: 200
                stepSize: 1
                value: Config.options.bar.itemSpacing
                onMoved: value => Config.options.bar.itemSpacing = Math.round(value)
            }
        }

        SgRow {
            label: "Performance strip side"

            SgSegmented {
                implicitWidth: 190
                currentValue: Config.options.bar.hudSide
                options: [
                    { label: "Left", value: "left" },
                    { label: "Right", value: "right" }
                ]
                onSelected: value => Config.options.bar.hudSide = value
            }
        }
    }

    SgRow {
        label: "Reset every element"

        SgButton {
            icon: "restart_alt"
            label: "Reset all"
            onActivated: {
                for (const element of root.elements)
                    root.resetEntry(element.key);
            }
        }
    }
}
