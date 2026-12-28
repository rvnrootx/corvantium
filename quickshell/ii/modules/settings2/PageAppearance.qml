import QtQuick
import qs.modules.common.widgets
import QtQuick.Layouts
import Quickshell
import qs.modules.common
import qs.modules.common.functions
import qs.services

SgPage {
    title: "Appearance"
    subtitle: "Mode, palette, transparency and typography"

    SgCard {
        title: "Corners"
        hint: "global"

        SgRow {
            label: "Shape language"
            description: "Boxy squares every panel, control and strip in the shell"

            SgSegmented {
                implicitWidth: 200
                currentValue: Config.options.appearance.shape
                options: [
                    { label: "Round", value: "round" },
                    { label: "Boxy", value: "box" }
                ]
                onSelected: value => Config.options.appearance.shape = value
            }
        }
    }

    SgCard {
        title: "Mode"
        hint: Appearance.m3colors.darkmode ? "currently dark" : "currently light"

        SgRow {
            label: "Shell theme"
            description: "Regenerates the palette from the current wallpaper"

            SgSegmented {
                implicitWidth: 190
                currentValue: Appearance.m3colors.darkmode ? "dark" : "light"
                options: [
                    { label: "Light", value: "light" },
                    { label: "Dark", value: "dark" }
                ]
                onSelected: value => Quickshell.execDetached(["bash", "-c", `${Directories.wallpaperSwitchScriptPath} --mode ${value} --noswitch`])
            }
        }

        SgRow {
            label: "Palette"
            description: "How colours are extracted from the wallpaper"

            SgSegmented {
                currentValue: Config.options.appearance.palette.type
                options: [
                    { label: "Auto", value: "auto" },
                    { label: "Content", value: "scheme-content" },
                    { label: "Expressive", value: "scheme-expressive" },
                    { label: "Neutral", value: "scheme-neutral" },
                    { label: "Mono", value: "scheme-monochrome" },
                    { label: "Spot", value: "scheme-tonal-spot" }
                ]
                onSelected: value => {
                    Config.options.appearance.palette.type = value;
                    Quickshell.execDetached(["bash", "-c", `${Directories.wallpaperSwitchScriptPath} --noswitch`]);
                }
            }
        }

        SgRow {
            label: "Wallpaper theming"
            description: "Tint apps and the terminal along with the shell"

            SgToggle {
                checked: Config.options.appearance.wallpaperTheming.enableAppsAndShell
                onToggled: Config.options.appearance.wallpaperTheming.enableAppsAndShell = checked
            }
        }
    }

    SgCard {
        title: "Night light"
        hint: Hyprsunset.available ? "hyprsunset" : "unavailable"

        Component.onCompleted: Hyprsunset.fetchState()

        SgRow {
            label: "Night light"
            description: Hyprsunset.available
                ? "Warm the screen colour temperature to cut blue light"
                : "Unavailable: hyprsunset is not running in this session"

            SgToggle {
                id: nightLightToggle
                visible: Hyprsunset.available
                checked: Hyprsunset.temperatureActive
                onToggled: {
                    Hyprsunset.toggleTemperature(checked);
                    nightLightToggle.checked = Qt.binding(() => Hyprsunset.temperatureActive);
                }
            }
        }
    }

    SgCard {
        title: "Transparency"

        SgRow {
            label: "Enable transparency"
            description: "Panels fade into the wallpaper"

            SgToggle {
                checked: Config.options.appearance.transparency.enable
                onToggled: Config.options.appearance.transparency.enable = checked
            }
        }

        SgRow {
            label: "Panel transparency"
            description: "How much background shows through"

            SgSlider {
                from: 0
                to: 0.6
                stepSize: 0.01
                decimals: 2
                value: Config.options.appearance.transparency.backgroundTransparency
                onMoved: value => Config.options.appearance.transparency.backgroundTransparency = value
            }
        }

        SgRow {
            label: "Content transparency"

            SgSlider {
                from: 0
                to: 1
                stepSize: 0.01
                decimals: 2
                value: Config.options.appearance.transparency.contentTransparency
                onMoved: value => Config.options.appearance.transparency.contentTransparency = value
            }
        }

        SgRow {
            label: "Automatic transparency"
            description: "Derive the amount from the wallpaper's vibrancy"

            SgToggle {
                checked: Config.options.appearance.transparency.automatic
                onToggled: Config.options.appearance.transparency.automatic = checked
            }
        }
    }

    SgCard {
        title: "Typography"
        hint: "applies everywhere"

        SgRow {
            label: "Text scale"
            description: "Multiplies every font size in the shell"

            SgSlider {
                from: 0.8
                to: 1.6
                stepSize: 0.02
                decimals: 2
                suffix: "×"
                value: Config.options.appearance.fontScale
                onMoved: value => Config.options.appearance.fontScale = value
            }
        }

        SgRow {
            label: "Interface font"

            SgField {
                text: Config.options.appearance.fonts.main
                onCommitted: text => Config.options.appearance.fonts.main = text
            }
        }

        SgRow {
            label: "Title font"

            SgField {
                text: Config.options.appearance.fonts.title
                onCommitted: text => Config.options.appearance.fonts.title = text
            }
        }

        SgRow {
            label: "Numbers font"

            SgField {
                text: Config.options.appearance.fonts.numbers
                onCommitted: text => Config.options.appearance.fonts.numbers = text
            }
        }

        SgRow {
            label: "Monospace font"

            SgField {
                text: Config.options.appearance.fonts.monospace
                onCommitted: text => Config.options.appearance.fonts.monospace = text
            }
        }
    }

    SgCard {
        title: "Screen"

        SgRow {
            label: "Fake screen rounding"
            description: "Rounded corners around the whole monitor"

            SgSegmented {
                implicitWidth: 300
                currentValue: Config.options.appearance.fakeScreenRounding
                options: [
                    { label: "Off", value: 0 },
                    { label: "Always", value: 1 },
                    { label: "Not fullscreen", value: 2 }
                ]
                onSelected: value => Config.options.appearance.fakeScreenRounding = value
            }
        }
    }
}
