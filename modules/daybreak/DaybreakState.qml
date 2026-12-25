pragma Singleton
import QtQuick
import Quickshell
import qs.services
import "../../services/state/StateHelpers.js" as StateHelpers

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
        root.closeGames()
        Ui.launcherOpen = false
        Ui.workspaceOverviewOpen = false
        Ui.wallpaperOpen = false
        Ui.notificationsOpen = true
    }
    // the gamepad (StateHelpers.gamesOnPen) and its panel, DaybreakGames: one at a time, like every popup of a bar
    readonly property bool gamepad: StateHelpers.gamesOnPen(ShellState.layout)
    readonly property bool radio: RadioService.enabled && StateHelpers.onPen(ShellState.layout, "radio")   // its panel is modules/radio/RadioPanel
    function gamesId(screenName) { return "faultline/" + screenName + "/games" }
    function gamesOpen(screenName) { return root.gamepad && Ui.islandPopup === root.gamesId(screenName) }
    function closeGames() { if (Ui.islandPopup.startsWith("faultline/")) Ui.islandPopup = "" }
    function toggleGames(screenName) {
        const was = root.gamesOpen(screenName)
        root.closeInbox()
        if (!was && root.gamepad && !Ui.editMode) Ui.islandPopup = root.gamesId(screenName)
    }
    function closeInbox() {   // every action of the bar comes through here first
        root.closeGames()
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
