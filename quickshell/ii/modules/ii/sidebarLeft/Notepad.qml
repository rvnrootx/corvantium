import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions
import qs.services

// Plain scratchpad. Everything typed here is written straight to
// $XDG_STATE_HOME/quickshell/ii/notepad.txt, so it survives restarts.
Item {
    id: root

    readonly property string noteDir: FileUtils.trimFileProtocol(`${Directories.state}/user`)
    readonly property string notePath: root.noteDir + "/notepad.txt"
    property bool dirReady: false
    readonly property int wordCount: {
        const trimmed = noteArea.text.trim();
        return trimmed === "" ? 0 : trimmed.split(/\s+/).length;
    }
    property bool loaded: false

    function save() {
        // Never write before the real file is on screen, or a not-yet-ready
        // path would save an empty note over the saved one.
        if (!root.loaded || String(noteFile.path) === "")
            return;
        noteFile.setText(noteArea.text);
    }

    function focusEditor() {
        noteArea.forceActiveFocus();
    }

    ColumnLayout {
        anchors {
            fill: parent
            margins: 6
        }
        spacing: 8

        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: 4
            Layout.rightMargin: 4
            spacing: 8

            MaterialSymbol {
                text: "edit_note"
                iconSize: 18
                color: Appearance.colors.colPrimary
            }
            StyledText {
                text: Translation.tr("NOTEPAD")
                font.pixelSize: Appearance.font.pixelSize.smallest
                font.weight: Font.DemiBold
                font.letterSpacing: 1.4
                color: Appearance.colors.colSubtext
            }
            Item {
                Layout.fillWidth: true
            }
            StyledText {
                text: saveDebounce.running
                    ? Translation.tr("saving…")
                    : `${root.wordCount} ${root.wordCount === 1 ? Translation.tr("word") : Translation.tr("words")}`
                font.pixelSize: Appearance.font.pixelSize.smallest
                color: Appearance.colors.colSubtext
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: Appearance.rounding.small + 2
            color: ColorUtils.applyAlpha(Appearance.colors.colOnLayer0, 0.04)
            border.width: 1
            border.color: ColorUtils.applyAlpha(Appearance.colors.colOnLayer0, noteArea.activeFocus ? 0.22 : 0.09)

            Behavior on border.color {
                animation: Appearance.animation.elementMoveFast.colorAnimation.createObject(this)
            }

            ScrollView {
                anchors {
                    fill: parent
                    margins: 10
                }
                clip: true

                StyledTextArea {
                    id: noteArea
                    wrapMode: TextEdit.Wrap
                    selectByMouse: true
                    persistentSelection: true
                    placeholderText: Translation.tr("Write anything, it saves itself…")
                    placeholderTextColor: Appearance.colors.colSubtext
                    font.pixelSize: Appearance.font.pixelSize.small
                    onTextChanged: if (root.loaded) saveDebounce.restart()
                }
            }
        }
    }

    Timer {
        id: saveDebounce
        interval: 600
        repeat: false
        onTriggered: root.save()
    }

    Process { // Make sure the state directory exists before touching the file
        id: mkdirProc
        running: true
        command: ["mkdir", "-p", root.noteDir]
        onExited: (exitCode, exitStatus) => {
            root.dirReady = true;
        }
    }

    FileView {
        id: noteFile
        path: root.dirReady ? Qt.resolvedUrl(root.notePath) : ""
        watchChanges: false
        onLoaded: {
            if (String(noteFile.path) === "")
                return; // the state folder is not ready yet
            noteArea.text = noteFile.text();
            root.loaded = true;
        }
        onLoadFailed: error => {
            if (error === FileViewError.FileNotFound) {
                noteFile.setText("");
                root.loaded = true;
                return;
            }
            console.log("[Notepad] Could not load notes: " + error);
            root.loaded = true;
        }
    }
}
