pragma Singleton
import QtQuick
import Quickshell
import qs.services

// DaybreakState — what the Faultline bar and its event rail share across screens (pen sandbox daybreak.js).
// The inbox's read/unread split is NotificationService's read flag (chameleon-x3j); these pass through. The bell toggles Ui.notificationsOpen; a click that closed the
// rail through the focus grab must not reopen it on the same press, hence closedAt.
Singleton {
    id: root

    property real closedAt: 0
    readonly property var entries: NotificationService.activeNotifications
    readonly property int unread: NotificationService.newCount

    function isRead(id) { return NotificationService.isRead(id) }
    function markRead(id) { NotificationService.markRead(id) }
    function markAllRead() { NotificationService.markAllRead() }
    function clearAll() { NotificationService.dismissAll() }

    function openInbox() {
        // sandbox show(true): the rail replaces the other transient surfaces
        Ui.launcherOpen = false
        Ui.workspaceOverviewOpen = false
        Ui.wallpaperOpen = false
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
