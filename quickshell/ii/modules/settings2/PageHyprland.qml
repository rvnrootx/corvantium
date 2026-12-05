import QtQuick
import qs.modules.common.widgets
import QtQuick.Layouts
import qs.modules.common
import qs.modules.common.functions
import qs.services

SgPage {
    title: "Hyprland"
    subtitle: "Window gaps, borders, corners and effects — applied live with hyprctl"

    SgCard {
        title: "Gaps"

        SgRow {
            label: "Inner gaps"
            description: "Space between tiled windows"

            SgStepper {
                from: 0
                to: 40
                value: Config.options.hyprland.gapsIn
                onChanged: value => {
                    Config.options.hyprland.gapsIn = value;
                    HyprTweaks.apply("gapsIn");
                }
            }
        }

        SgRow {
            label: "Outer gaps"
            description: "Space between windows and the screen edge"

            SgStepper {
                from: 0
                to: 40
                value: Config.options.hyprland.gapsOut
                onChanged: value => {
                    Config.options.hyprland.gapsOut = value;
                    HyprTweaks.apply("gapsOut");
                }
            }
        }
    }

    SgCard {
        title: "Borders & corners"

        SgRow {
            label: "Border size"

            SgStepper {
                from: 0
                to: 8
                value: Config.options.hyprland.borderSize
                onChanged: value => {
                    Config.options.hyprland.borderSize = value;
                    HyprTweaks.apply("borderSize");
                }
            }
        }

        SgRow {
            label: "Corner rounding"

            SgStepper {
                from: 0
                to: 32
                value: Config.options.hyprland.rounding
                onChanged: value => {
                    Config.options.hyprland.rounding = value;
                    HyprTweaks.apply("rounding");
                }
            }
        }
    }

    SgCard {
        title: "Effects"

        SgRow {
            label: "Blur size"

            SgStepper {
                from: 1
                to: 24
                value: Config.options.hyprland.blurSize
                onChanged: value => {
                    Config.options.hyprland.blurSize = value;
                    HyprTweaks.apply("blurSize");
                }
            }
        }

        SgRow {
            label: "Blur passes"
            description: "Higher is smoother and more expensive"

            SgStepper {
                from: 1
                to: 6
                value: Config.options.hyprland.blurPasses
                onChanged: value => {
                    Config.options.hyprland.blurPasses = value;
                    HyprTweaks.apply("blurPasses");
                }
            }
        }

        SgRow {
            label: "Shadow range"

            SgStepper {
                from: 0
                to: 40
                value: Config.options.hyprland.shadowRange
                onChanged: value => {
                    Config.options.hyprland.shadowRange = value;
                    HyprTweaks.apply("shadowRange");
                }
            }
        }

        SgRow {
            label: "Dim inactive windows"

            SgSlider {
                from: 0
                to: 0.4
                stepSize: 0.01
                decimals: 2
                value: Config.options.hyprland.dimStrength
                onMoved: value => {
                    Config.options.hyprland.dimStrength = value;
                    HyprTweaks.apply("dimStrength");
                }
            }
        }

        SgRow {
            label: "Animations"

            SgToggle {
                checked: Config.options.hyprland.animations
                onToggled: {
                    Config.options.hyprland.animations = checked;
                    HyprTweaks.apply("animations");
                }
            }
        }
    }

    SgCard {
        title: "Persistence"
        hint: "config.json"

        SgRow {
            label: "Values are stored in the shell config"
            description: "They are re-applied on every login by the shell; your Hyprland files are never edited"

            SgButton {
                icon: "refresh"
                label: "Apply all"
                onActivated: HyprTweaks.applyAll()
            }
        }
    }
}
