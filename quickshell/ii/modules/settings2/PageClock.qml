import QtQuick
import QtQuick.Layouts
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions

SgPage {
    id: root
    title: "Desktop clock"
    subtitle: "The clock drawn on the wallpaper. With free placement you can drag it anywhere."

    readonly property var cfg: Config.options.background.widgets.clock

    SgCard {
        title: "General"

        SgRow {
            label: "Show the clock"
            description: "Also available while the screen is locked"

            SgToggle {
                checked: root.cfg.enable
                onToggled: root.cfg.enable = checked
            }
        }

        SgRow {
            label: "Style"

            SgSegmented {
                implicitWidth: 260
                currentValue: root.cfg.style
                options: [
                    { label: "Corvantium", value: "corvantium" },
                    { label: "Digital", value: "digital" },
                    { label: "Dial", value: "cookie" }
                ]
                onSelected: value => {
                    root.cfg.style = value;
                    root.cfg.styleLocked = value;
                }
            }
        }

        SgRow {
            label: "Only when locked"

            SgToggle {
                checked: root.cfg.showOnlyWhenLocked
                onToggled: root.cfg.showOnlyWhenLocked = checked
            }
        }
    }

    SgCard {
        title: "Placement"
        hint: "free = drag on the desktop"

        SgRow {
            label: "Strategy"

            SgSegmented {
                implicitWidth: 300
                currentValue: root.cfg.placementStrategy
                options: [
                    { label: "Free", value: "free" },
                    { label: "Quiet area", value: "leastBusy" },
                    { label: "Busy area", value: "mostBusy" }
                ]
                onSelected: value => root.cfg.placementStrategy = value
            }
        }

        SgRow {
            label: "Position"
            description: "Drag the clock to move it, then it stays there"

            SgStepper {
                from: 0
                to: 4000
                value: root.cfg.x
                onChanged: value => {
                    root.cfg.placementStrategy = "free";
                    root.cfg.x = value;
                }
            }
            SgStepper {
                from: 0
                to: 4000
                value: root.cfg.y
                onChanged: value => {
                    root.cfg.placementStrategy = "free";
                    root.cfg.y = value;
                }
            }
        }

        SgRow {
            label: "Reset position"

            SgButton {
                label: "Top left"
                onActivated: {
                    root.cfg.placementStrategy = "free";
                    root.cfg.x = 100;
                    root.cfg.y = 100;
                }
            }
        }
    }

    SgCard {
        title: "Look"

        SgRow {
            label: "Time size"
            description: "Font size in pixels"

            SgSlider {
                from: 48
                to: 220
                stepSize: 2
                value: root.cfg.cv.size
                onMoved: value => root.cfg.cv.size = Math.round(value)
            }
        }

        SgRow {
            label: "Corners"

            SgSegmented {
                implicitWidth: 220
                currentValue: root.cfg.cv.shape
                options: [
                    { label: "Round", value: "round" },
                    { label: "Box", value: "box" },
                    { label: "Square", value: "square" }
                ]
                onSelected: value => root.cfg.cv.shape = value
            }
        }

        SgRow {
            label: "24-hour time"

            SgToggle {
                checked: root.cfg.cv.use24h
                onToggled: root.cfg.cv.use24h = checked
            }
        }

        SgRow {
            label: "Seconds"

            SgToggle {
                checked: root.cfg.cv.showSeconds
                onToggled: root.cfg.cv.showSeconds = checked
            }
        }

        SgRow {
            label: "Date line"

            SgToggle {
                checked: root.cfg.cv.showDate
                onToggled: root.cfg.cv.showDate = checked
            }
        }

        SgRow {
            label: "Panel behind the clock"

            SgToggle {
                checked: root.cfg.cv.showPanel
                onToggled: root.cfg.cv.showPanel = checked
            }
        }

        SgRow {
            label: "Opacity"

            SgSlider {
                from: 0.2
                to: 1
                stepSize: 0.02
                decimals: 2
                value: root.cfg.cv.opacity
                onMoved: value => root.cfg.cv.opacity = value
            }
        }
    }
}
