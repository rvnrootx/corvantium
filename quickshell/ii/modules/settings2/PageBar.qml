import QtQuick
import qs.modules.common.widgets
import QtQuick.Layouts
import qs.modules.common
import qs.modules.common.functions

SgPage {
    title: "Bar"
    subtitle: "Placement, thickness and which modules are shown"

    SgCard {
        title: "Layout"

        SgRow {
            label: "Bar height"
            description: "Thickness in pixels"

            SgSlider {
                from: 16
                to: 1000
                stepSize: 1
                value: Config.options.bar.height
                onMoved: value => Config.options.bar.height = Math.round(value)
            }
        }

        SgRow {
            label: "Position"

            SgSegmented {
                implicitWidth: 220
                currentValue: Config.options.bar.bottom ? "bottom" : "top"
                options: [
                    { label: "Top", value: "top" },
                    { label: "Bottom", value: "bottom" }
                ]
                onSelected: value => Config.options.bar.bottom = (value === "bottom")
            }
        }

        SgRow {
            label: "Corners"
            description: "Hug the screen edge, float, or stay square"

            SgSegmented {
                implicitWidth: 230
                currentValue: Config.options.bar.cornerStyle
                options: [
                    { label: "Hug", value: 0 },
                    { label: "Float", value: 1 },
                    { label: "Square", value: 2 }
                ]
                onSelected: value => Config.options.bar.cornerStyle = value
            }
        }

        SgRow {
            label: "Background"
            description: "Off keeps the bar fully transparent"

            SgToggle {
                checked: Config.options.bar.showBackground
                onToggled: Config.options.bar.showBackground = checked
            }
        }

        SgRow {
            label: "Verbose labels"
            description: "Show extra text such as battery percentage"

            SgToggle {
                checked: Config.options.bar.verbose
                onToggled: Config.options.bar.verbose = checked
            }
        }
    }

    SgCard {
        title: "Workspaces"

        SgRow {
            label: "Shown workspaces"

            SgStepper {
                from: 1
                to: 20
                value: Config.options.bar.workspaces.shown
                onChanged: value => Config.options.bar.workspaces.shown = value
            }
        }

        SgRow {
            label: "Monochrome icons"

            SgToggle {
                checked: Config.options.bar.workspaces.monochromeIcons
                onToggled: Config.options.bar.workspaces.monochromeIcons = checked
            }
        }

        SgRow {
            label: "App icons"
            description: "Show the app's icon instead of its name"

            SgToggle {
                checked: Config.options.bar.workspaces.showAppIcons
                onToggled: Config.options.bar.workspaces.showAppIcons = checked
            }
        }

        SgRow {
            label: "Always show numbers"

            SgToggle {
                checked: Config.options.bar.workspaces.alwaysShowNumbers
                onToggled: Config.options.bar.workspaces.alwaysShowNumbers = checked
            }
        }

        SgRow {
            label: "Cell size"
            description: "Width of one workspace slot in pixels"

            SgSlider {
                from: 18
                to: 44
                stepSize: 1
                value: Config.options.bar.workspaces.size
                onMoved: value => Config.options.bar.workspaces.size = Math.round(value)
            }
        }

        SgRow {
            label: "Corners"

            SgSegmented {
                implicitWidth: 230
                currentValue: Config.options.bar.workspaces.shape
                options: [
                    { label: "Round", value: "round" },
                    { label: "Box", value: "box" },
                    { label: "Square", value: "square" }
                ]
                onSelected: value => Config.options.bar.workspaces.shape = value
            }
        }

        SgRow {
            label: "Strip background"

            SgToggle {
                checked: Config.options.bar.workspaces.background
                onToggled: Config.options.bar.workspaces.background = checked
            }
        }

        SgRow {
            label: "Background transparency"
            description: "1 is invisible, 0 is solid"

            SgSlider {
                from: 0
                to: 0.95
                stepSize: 0.05
                decimals: 2
                value: Config.options.bar.workspaces.transparency
                onMoved: value => Config.options.bar.workspaces.transparency = value
            }
        }
    }

    SgCard {
        title: "Clock"
        hint: "Qt date format"

        SgRow {
            label: "Time"
            description: "hh:mm gives a 24-hour clock"

            SgField {
                text: Config.options.time.format
                onCommitted: text => Config.options.time.format = text
            }
        }

        SgRow {
            label: "Date"

            SgField {
                text: Config.options.time.dateFormat
                onCommitted: text => Config.options.time.dateFormat = text
            }
        }

        SgRow {
            label: "Calendar locale"

            SgField {
                text: Config.options.calendar.locale
                onCommitted: text => Config.options.calendar.locale = text
            }
        }
    }

    SgCard {
        title: "Indicators"

        SgRow {
            label: "Weather"
            description: "Needs a configured city or GPS"

            SgToggle {
                checked: Config.options.bar.weather.enable
                onToggled: Config.options.bar.weather.enable = checked
            }
        }

        SgRow {
            label: "Unread notification count"

            SgToggle {
                checked: Config.options.bar.indicators.notifications.showUnreadCount
                onToggled: Config.options.bar.indicators.notifications.showUnreadCount = checked
            }
        }

        SgRow {
            label: "Click to show tooltips"

            SgToggle {
                checked: Config.options.bar.tooltips.clickToShow
                onToggled: Config.options.bar.tooltips.clickToShow = checked
            }
        }
    }

    SgCard {
        title: "Performance strip"
        hint: "Live CPU, GPU, VRAM, RAM, temperature and FPS shown between the workspaces and the media island."

        SgRow {
            label: "Show the strip"
            description: "Turn the whole readout on or off"

            SgToggle {
                checked: Config.options.bar.perf.enable
                onToggled: Config.options.bar.perf.enable = checked
            }
        }

        SgRow {
            label: "CPU load"

            SgToggle {
                checked: Config.options.bar.perf.showCpu
                onToggled: Config.options.bar.perf.showCpu = checked
            }
        }

        SgRow {
            label: "GPU load"

            SgToggle {
                checked: Config.options.bar.perf.showGpu
                onToggled: Config.options.bar.perf.showGpu = checked
            }
        }

        SgRow {
            label: "VRAM usage"

            SgToggle {
                checked: Config.options.bar.perf.showVram
                onToggled: Config.options.bar.perf.showVram = checked
            }
        }

        SgRow {
            label: "RAM usage"

            SgToggle {
                checked: Config.options.bar.perf.showRam
                onToggled: Config.options.bar.perf.showRam = checked
            }
        }

        SgRow {
            label: "Temperature"
            description: "GPU temperature when a GPU is present, CPU otherwise"

            SgToggle {
                checked: Config.options.bar.perf.showTemp
                onToggled: Config.options.bar.perf.showTemp = checked
            }
        }

        SgRow {
            label: "Frame rate"
            description: "Read from the newest MangoHud log while a game runs"

            SgToggle {
                checked: Config.options.bar.perf.showFps
                onToggled: Config.options.bar.perf.showFps = checked
            }
        }

        SgRow {
            label: "Corners"

            SgSegmented {
                implicitWidth: 230
                currentValue: Config.options.bar.perf.shape
                options: [
                    { label: "Round", value: "round" },
                    { label: "Box", value: "box" },
                    { label: "Square", value: "square" }
                ]
                onSelected: value => Config.options.bar.perf.shape = value
            }
        }

        SgRow {
            label: "Strip background"

            SgToggle {
                checked: Config.options.bar.perf.background
                onToggled: Config.options.bar.perf.background = checked
            }
        }

        SgRow {
            label: "MangoHud log folder"
            description: "Folder the FPS is read from"

            SgField {
                implicitWidth: 260
                text: Config.options.bar.perf.fpsLogDir
                onCommitted: text => Config.options.bar.perf.fpsLogDir = text
            }
        }
    }

    SgCard {
        title: "Control centre"

        SgRow {
            label: "Session control section"
            description: "Logout, reboot and power off buttons in the right sidebar"

            SgToggle {
                checked: Config.options.sidebar.sessionControls.enable
                onToggled: Config.options.sidebar.sessionControls.enable = checked
            }
        }
    }
}
