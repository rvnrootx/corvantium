import QtQuick
import qs.modules.common.widgets
import QtQuick.Layouts
import qs.modules.common
import qs.modules.common.functions

SgPage {
    title: "Dynamic Island"
    subtitle: "The media capsule in the middle of the bar"

    SgCard {
        title: "Geometry"
        hint: "changes apply instantly"

        SgRow {
            label: "Capsule width"
            description: "Collapsed width in pixels"

            SgSlider {
                from: 40
                to: 2000
                stepSize: 2
                value: Config.options.bar.island.pillWidth
                onMoved: value => Config.options.bar.island.pillWidth = Math.round(value)
            }
        }

        SgRow {
            label: "Capsule height"

            SgSlider {
                from: 12
                to: 600
                stepSize: 1
                value: Config.options.bar.island.pillHeight
                onMoved: value => Config.options.bar.island.pillHeight = Math.round(value)
            }
        }

        SgRow {
            label: "Expanded width"

            SgSlider {
                from: 40
                to: 2000
                stepSize: 2
                value: Config.options.bar.island.cardWidth
                onMoved: value => Config.options.bar.island.cardWidth = Math.round(value)
            }
        }

        SgRow {
            label: "Expanded height"
            description: "Room for the player and the action row"

            SgSlider {
                from: 60
                to: 1400
                stepSize: 2
                value: Config.options.bar.island.cardHeight
                onMoved: value => Config.options.bar.island.cardHeight = Math.round(value)
            }
        }
    }

    SgCard {
        title: "Corners"

        SgRow {
            label: "Capsule shape"
            description: "Round is the classic capsule, square removes the rounding entirely"

            SgSegmented {
                implicitWidth: 230
                currentValue: Config.options.bar.island.shape
                options: [
                    { label: "Round", value: "round" },
                    { label: "Box", value: "box" },
                    { label: "Square", value: "square" }
                ]
                onSelected: value => Config.options.bar.island.shape = value
            }
        }
    }

    SgCard {
        title: "Surface"

        SgRow {
            label: "Transparency"
            description: "0 is solid black, 1 is fully transparent glass"

            SgSlider {
                from: 0
                to: 0.85
                stepSize: 0.01
                decimals: 2
                value: Config.options.bar.island.transparency
                onMoved: value => Config.options.bar.island.transparency = value
            }
        }

        SgRow {
            label: "No background"
            description: "Draw no island surface at all, only the artwork and text over the bar"

            SgToggle {
                checked: Config.options.bar.island.transparent
                onToggled: Config.options.bar.island.transparent = checked
            }
        }
    }

    SgCard {
        title: "Actions"
        hint: "shown when expanded"

        SgRow {
            label: "Settings"
            description: "Opens this app"

            SgToggle {
                checked: Config.options.bar.island.actions.settings
                onToggled: Config.options.bar.island.actions.settings = checked
            }
        }

        SgRow {
            label: "Notifications"
            description: "Opens the notification sidebar"

            SgToggle {
                checked: Config.options.bar.island.actions.notifications
                onToggled: Config.options.bar.island.actions.notifications = checked
            }
        }

        SgRow {
            label: "Volume mixer"

            SgToggle {
                checked: Config.options.bar.island.actions.mixer
                onToggled: Config.options.bar.island.actions.mixer = checked
            }
        }

        SgRow {
            label: "Light / dark switch"

            SgToggle {
                checked: Config.options.bar.island.actions.theme
                onToggled: Config.options.bar.island.actions.theme = checked
            }
        }
    }
}
