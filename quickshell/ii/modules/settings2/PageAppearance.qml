import QtQuick
import qs.modules.common.widgets
import QtQuick.Layouts
import Quickshell
import qs.modules.common
import qs.modules.common.functions
import qs.services

SgPage {
    id: root
    title: "Appearance"
    subtitle: "Mode, palette, transparency and typography"

    readonly property string customPaletteColor: {
        const value = String(Config.options.appearance.palette.accentColor ?? "").trim();
        if (!/^#?[A-Fa-f0-9]{6}$/.test(value)) return "";
        return value.startsWith("#") ? value : `#${value}`;
    }

    function applyCustomColor(text) {
        let value = text.trim();
        if (value === "") return root.clearCustomColor();
        if (!value.startsWith("#")) value = `#${value}`;
        if (!/^#[A-Fa-f0-9]{6}$/.test(value)) {
            colorField.text = root.customPaletteColor;
            return;
        }
        colorField.text = value;
        Quickshell.execDetached([Directories.wallpaperSwitchScriptPath, "--noswitch", "--color", value]);
    }

    function pickCustomColor() {
        Quickshell.execDetached([Directories.wallpaperSwitchScriptPath, "--noswitch", "--color"]);
    }

    function clearCustomColor() {
        colorField.text = "";
        Quickshell.execDetached([Directories.wallpaperSwitchScriptPath, "--noswitch", "--color", "clear"]);
    }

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
            description: root.customPaletteColor !== ""
                ? "Regenerates the palette from your chosen colour"
                : "Regenerates the palette from the current wallpaper"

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
            description: "How the palette is built from the source colour"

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
            label: "Custom colour"
            description: "Use any colour as the source instead of the wallpaper"

            RowLayout {
                Layout.alignment: Qt.AlignVCenter
                spacing: 8

                Rectangle {
                    implicitWidth: 24
                    implicitHeight: 24
                    Layout.alignment: Qt.AlignVCenter
                    radius: 6
                    color: root.customPaletteColor !== "" ? root.customPaletteColor : "transparent"
                    border.width: 1
                    border.color: ColorUtils.applyAlpha(Appearance.colors.colOnLayer0, 0.22)

                    MaterialSymbol {
                        anchors.centerIn: parent
                        visible: root.customPaletteColor === ""
                        text: "wallpaper"
                        iconSize: 15
                        color: Appearance.colors.colSubtext
                    }
                }

                SgField {
                    id: colorField
                    fieldWidth: 96
                    placeholderText: "#RRGGBB"
                    text: root.customPaletteColor
                    onCommitted: text => root.applyCustomColor(text)

                    Binding {
                        target: colorField
                        property: "text"
                        value: root.customPaletteColor
                        when: !colorField.activeFocus
                    }
                }

                SgButton {
                    icon: "colorize"
                    label: "Pick"
                    onActivated: root.pickCustomColor()
                }

                SgButton {
                    visible: root.customPaletteColor !== ""
                    label: "Wallpaper"
                    onActivated: root.clearCustomColor()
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
