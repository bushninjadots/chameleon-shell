pragma Singleton
import QtQuick
import Quickshell
import qs.services

// DaybreakState — what the Daybreak / Faultline bars and their event rail share across screens (pen sandbox daybreak.js).
// NotificationService keeps no read flag, so the inbox's read/unread split lives here as a set of notification ids,
// pruned to the live history whenever it is rewritten. The bell toggles Ui.notificationsOpen; a click that closed the
// rail through the focus grab must not reopen it on the same press, hence closedAt.
Singleton {
    id: root

    property var readIds: ({})
    property real closedAt: 0
    readonly property var entries: NotificationService.activeNotifications
    readonly property int unread: {
        const ids = root.readIds
        let n = 0
        for (const e of root.entries) if (ids[String(e.id)] !== true) n++
        return n
    }

    function isRead(id) { return root.readIds[String(id)] === true }
    function prunedIds() {
        const m = ({})
        for (const e of root.entries) if (root.readIds[String(e.id)] === true) m[String(e.id)] = true
        return m
    }
    function markRead(id) {
        const m = root.prunedIds()
        m[String(id)] = true
        root.readIds = m
    }
    function markAllRead() {
        const m = ({})
        for (const e of root.entries) m[String(e.id)] = true
        root.readIds = m
    }
    function clearAll() {
        NotificationService.dismissAll()
        root.readIds = ({})
    }

    function openInbox() {
        // sandbox show(true): the rail replaces the other transient surfaces
        Ui.launcherOpen = false
        Ui.workspaceOverviewOpen = false
        Ui.wallpaperOpen = false
        Ui.controlHubOpen = false
        Ui.notificationsOpen = true
    }
    function closeInbox() {
        if (!Ui.notificationsOpen) return
        Ui.notificationsOpen = false
        root.closedAt = Date.now()
    }
    function toggleInbox() {
        if (Ui.notificationsOpen) root.closeInbox()
        else if (Date.now() - root.closedAt > 300) root.openInbox()
    }

    // sandbox station names for workspaces 1-6
    readonly property var stations: ["", "Main", "Code", "Media", "Comms", "Scratch", "Float"]
    function station(id) { return id >= 1 && id <= 6 ? root.stations[id] : "WS " + id }
    function pad2(n) { return String(n).padStart(2, "0") }
}
