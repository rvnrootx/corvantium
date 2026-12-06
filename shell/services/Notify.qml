pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications

// Notification host and history.
//
// Quickshell implements org.freedesktop.Notifications itself. If another daemon
// already owns that name the server simply does not register, and the UI says so
// instead of competing with it.
Scope {
    id: root

    property bool doNotDisturb: false
    property var items: []
    property int unread: 0
    property bool registered: false
    property bool daemonConflict: false

    property var toast: null
    property bool toastVisible: false
    property bool toastHovered: false
    property int counter: 0

    readonly property bool hasItems: items.length > 0

    function capture(notification) {
        if (!notification)
            return;
        root.counter = root.counter + 1;
        const record = {
            "uid": root.counter,
            "notification": notification,
            "appName": notification.appName || "System",
            "appIcon": notification.appIcon || "",
            "summary": notification.summary || "",
            "body": notification.body || "",
            "urgency": notification.urgency || 1,
            "time": Date.now(),
            "read": false,
            "actions": notification.actions ? notification.actions.slice() : []
        };
        const next = [record];
        for (let i = 0; i < root.items.length && i < 79; i++)
            next.push(root.items[i]);
        root.items = next;
        root.unread = root.unread + 1;

        if (!root.doNotDisturb && record.urgency >= 0) {
            root.toast = record;
            root.toastVisible = true;
            toastTimer.restart();
        }
    }

    function dismiss(record) {
        if (!record)
            return;
        try {
            if (record.notification && typeof record.notification.dismiss === "function")
                record.notification.dismiss();
        } catch (error) {
            // The notification may already have expired.
        }
        root.items = root.items.filter(item => item.uid !== record.uid);
        if (root.toast && root.toast.uid === record.uid)
            root.hideToast();
        root.recount();
    }

    function invoke(record, action) {
        if (!record || !action)
            return;
        try {
            if (typeof action.invoke === "function")
                action.invoke();
        } catch (error) {
            // Ignore actions the client no longer supports.
        }
        root.dismiss(record);
    }

    function clearAll() {
        const current = root.items;
        for (let i = 0; i < current.length; i++) {
            try {
                if (current[i].notification && typeof current[i].notification.dismiss === "function")
                    current[i].notification.dismiss();
            } catch (error) {
                // Already gone.
            }
        }
        root.items = [];
        root.unread = 0;
        root.hideToast();
    }

    function markAllRead() {
        root.items = root.items.map(item => {
            item.read = true;
            return item;
        });
        root.unread = 0;
    }

    function recount() {
        let count = 0;
        for (let i = 0; i < root.items.length; i++) {
            if (!root.items[i].read)
                count++;
        }
        root.unread = count;
    }

    function hideToast() {
        root.toastVisible = false;
        toastClear.restart();
    }

    function toggleDoNotDisturb() {
        root.doNotDisturb = !root.doNotDisturb;
    }

    // Groups notifications by application for the centre's list.
    function grouped() {
        const groups = [];
        const index = {};
        for (let i = 0; i < root.items.length; i++) {
            const item = root.items[i];
            const key = item.appName;
            if (index[key] === undefined) {
                index[key] = groups.length;
                groups.push({ "appName": item.appName, "appIcon": item.appIcon, "entries": [item] });
            } else {
                groups[index[key]].entries.push(item);
            }
        }
        return groups;
    }

    NotificationServer {
        id: server
        keepOnReload: true
        actionsSupported: true
        bodyMarkupSupported: true
        imageSupported: true
        onNotification: notification => root.capture(notification)
    }

    onDoNotDisturbChanged: {
        server.doNotDisturb = root.doNotDisturb;
        if (root.doNotDisturb)
            root.hideToast();
    }

    // Detect an existing org.freedesktop.Notifications owner for an honest
    // "another daemon is active" state.
    Process {
        id: ownerProbe
        command: ["gdbus", "call", "--session",
                  "--dest", "org.freedesktop.DBus",
                  "--object-path", "/org/freedesktop/DBus",
                  "--method", "org.freedesktop.DBus.NameHasOwner",
                  "org.freedesktop.Notifications"]
        stdout: StdioCollector {
            onStreamFinished: root.daemonConflict = text.indexOf("true") !== -1
        }
    }

    Timer {
        interval: 4000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: ownerProbe.running = true
    }

    Timer {
        id: toastTimer
        interval: 6500
        onTriggered: {
            if (root.toastHovered)
                toastTimer.restart();
            else
                root.hideToast();
        }
    }

    Timer {
        id: toastClear
        interval: 320
        onTriggered: {
            if (!root.toastVisible)
                root.toast = null;
        }
    }
}
