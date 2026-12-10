pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.modules.common
import qs.modules.common.functions

Singleton {
    id: root

    property string status: ""

    function logout() {
        root.status = "Running…";
        logoutProc.running = true;
    }

    function reboot() {
        root.status = "Running…";
        rebootProc.running = true;
    }

    function poweroff() {
        root.status = "Running…";
        poweroffProc.running = true;
    }

    Process {
        id: logoutProc
        command: ["bash", "-c", "nohup corvantium-logout >/dev/null 2>&1 &"]
        stdout: StdioCollector { onStreamFinished: logoutProc.out = text }
        stderr: StdioCollector { onStreamFinished: logoutProc.err = text }
        property string out: ""
        property string err: ""
        onExited: (code, status) => {
            root.status = code === 0
                ? "Logout started."
                : ("Logout failed: " + (logoutProc.err !== "" ? logoutProc.err : ("exit " + code)));
        }
    }

    Process {
        id: rebootProc
        command: ["systemctl", "reboot"]
        stdout: StdioCollector { onStreamFinished: rebootProc.out = text }
        stderr: StdioCollector { onStreamFinished: rebootProc.err = text }
        property string out: ""
        property string err: ""
        onExited: (code, status) => {
            root.status = code === 0
                ? "Reboot started."
                : ("Reboot failed: " + (rebootProc.err !== "" ? rebootProc.err : ("exit " + code)));
        }
    }

    Process {
        id: poweroffProc
        command: ["systemctl", "poweroff"]
        stdout: StdioCollector { onStreamFinished: poweroffProc.out = text }
        stderr: StdioCollector { onStreamFinished: poweroffProc.err = text }
        property string out: ""
        property string err: ""
        onExited: (code, status) => {
            root.status = code === 0
                ? "Power off started."
                : ("Power off failed: " + (poweroffProc.err !== "" ? poweroffProc.err : ("exit " + code)));
        }
    }
}