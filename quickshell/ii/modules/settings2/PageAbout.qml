import QtQuick
import qs.modules.common.widgets
import QtQuick.Layouts
import Quickshell
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets
import qs.services

SgPage {
    title: "About"
    subtitle: "This shell and the files it reads"

    SgCard {
        title: "Shell"

        SgRow {
            label: "Config"
            description: Directories.shellConfigPath

            SgButton {
                icon: "content_copy"
                label: "Copy path"
                onActivated: Quickshell.clipboardText = Directories.shellConfigPath
            }
        }

        SgRow {
            label: "Quickshell"
            description: "Qt " + Qt.application.version + " · " + (Appearance.m3colors.darkmode ? "dark palette" : "light palette")

            SgButton {
                icon: "open_in_new"
                label: "Open config"
                onActivated: Qt.openUrlExternally(`file://${Directories.shellConfigPath}`)
            }
        }

        SgRow {
            label: "Theme file"
            description: Directories.generatedMaterialThemePath

            SgButton {
                icon: "palette"
                label: "Reload"
                onActivated: MaterialThemeLoader.reapplyTheme()
            }
        }
    }

    SgCard {
        title: "Shortcuts"

        SgRow {
            label: "Win + I"
            description: "Open this settings app"
        }
        SgRow {
            label: "Click the capsule"
            description: "Expand the dynamic island; click anywhere else or the arrow to fold it"
        }
        SgRow {
            label: "Middle / side buttons"
            description: "On the capsule: play-pause, previous track, next track"
        }
    }
}
