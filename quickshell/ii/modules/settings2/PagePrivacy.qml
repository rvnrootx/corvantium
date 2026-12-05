import QtQuick
import QtQuick.Layouts
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions

SgPage {
    id: root
    title: "Privacy"
    subtitle: "Every outbound request this shell can make, and how to turn it off."

    SgCard {
        title: "Network features"
        hint: "off = nothing leaves the machine"

        SgRow {
            label: "Weather"
            description: "Asks wttr.in for the forecast. The request carries your IP address."

            SgToggle {
                checked: Config.options.privacy.onlineWeather && Config.options.bar.weather.enable
                onToggled: {
                    Config.options.privacy.onlineWeather = checked;
                    Config.options.bar.weather.enable = checked;
                }
            }
        }

        SgRow {
            label: "Location (GPS / Geoclue)"
            description: "Off by default. When on, the weather query uses your coordinates."

            SgToggle {
                checked: Config.options.privacy.gps
                onToggled: Config.options.privacy.gps = checked
            }
        }

        SgRow {
            label: "AI features"
            description: "Gemini API calls: chat, translation and wallpaper categorising"

            SgToggle {
                checked: Config.options.policies.ai !== 0
                onToggled: Config.options.policies.ai = checked ? 1 : 0
            }
        }

        SgRow {
            label: "Online lyrics"
            description: "Looks up synced lyrics for the playing track"

            SgToggle {
                checked: Config.options.privacy.onlineLyrics
                onToggled: Config.options.privacy.onlineLyrics = checked
            }
        }

        SgRow {
            label: "Music recognition"
            description: "Sends a short audio fingerprint to Shazam's servers"

            SgToggle {
                checked: Config.options.privacy.musicRecognition
                onToggled: Config.options.privacy.musicRecognition = checked
            }
        }
    }

    SgCard {
        title: "Weather location"
        hint: "manual city stays local to the query"

        SgRow {
            label: "City"
            description: "Used when location services are off"

            SgField {
                fieldWidth: 200
                text: Config.options.bar.weather.city
                onCommitted: text => Config.options.bar.weather.city = text
            }
        }

        SgRow {
            label: "Imperial units"

            SgToggle {
                checked: Config.options.bar.weather.useUSCS
                onToggled: Config.options.bar.weather.useUSCS = checked
            }
        }

        SgRow {
            label: "Refresh interval"
            description: "Minutes between forecast lookups"

            SgStepper {
                from: 10
                to: 180
                stepSize: 5
                value: Config.options.bar.weather.fetchInterval
                onChanged: value => Config.options.bar.weather.fetchInterval = value
            }
        }
    }

    SgCard {
        title: "What is contacted"
        hint: "no analytics, no telemetry"

        StyledText {
            Layout.fillWidth: true
            text: "• wttr.in — weather, only when enabled above\n"
                + "• Shazam — audio fingerprint, only when you press the recognise button\n"
                + "• Lyrics provider — only when online lyrics is on\n"
                + "• Google Lens — only when you pick the Lens action after a snip\n"
                + "• Gemini API — only when AI features are on and you use them\n\n"
                + "Hyprland and Quickshell themselves send nothing. Random-wallpaper scripts only run when you bind them."
            wrapMode: Text.WordWrap
            font.pixelSize: Appearance.font.pixelSize.smaller
            color: Appearance.colors.colSubtext
        }
    }
}
