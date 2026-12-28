pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services
import qs.components
import qs.modules.notif
import "../services/notify/NotifKeep.js" as Keep

// NotificationsDrawer — floating live toast stack (WlrLayer.Overlay) + slide-out history drawer.
// Reuses HudFrame, HazardBar, TacticalToggle, and Theme tokens exclusively (zero hardcoded hex).
Scope {
    id: root

    readonly property var screenNow: {
        const m = Hyprland.focusedMonitor
        return Quickshell.screens.find(s => m && s.name === m.name) || Quickshell.screens[0]
    }
    readonly property bool cockpit: (ShellState.bar("top").shape || "") === "notch"
    // Overlay layers already start below the reserved top bar (its height and notch dip): only leave the gap.
    readonly property real topClearance: Ui.panelGap

    // Active notifications grouped by appName (newest app first), for the history. Every change rebuilds its cards, so
    // the list is empty while the history is closed and is read again at most every 120 ms while it is open.
    property var appGroups: []
    property string query: ""               // the words in the history's search field
    onQueryChanged: regroup()
    readonly property var foundIds: appGroups.reduce((ids, g) => ids.concat(g.items.map(n => n.id)), [])
    function regroup() { appGroups = Ui.notificationsOpen ? grouped() : [] }
    Timer { id: regroupGap; property bool again: false; interval: 120; onTriggered: if (again) { again = false; root.regroup(); start() } }
    Connections { target: Ui; function onNotificationsOpenChanged() { root.regroup() } }
    Connections {
        target: NotificationService
        enabled: Ui.notificationsOpen
        function onActiveNotificationsChanged() { if (regroupGap.running) regroupGap.again = true; else { root.regroup(); regroupGap.start() } }
    }
    Component.onCompleted: regroup()
    function grouped() {
        const list = (NotificationService.activeNotifications || []).filter(n => Keep.matches(n, root.query))
        const order = []
        const map = {}
        for (let i = 0; i < list.length; i++) {
            const n = list[i]
            const key = n.appName || "SYSTEM"
            if (!map[key]) {
                map[key] = { appName: key, items: [] }
                order.push(map[key])
            }
            map[key].items.push(n)
        }
        return order
    }

    // ── 1. Floating Live Toast Stack (top-right WlrLayer.Overlay, hidden when DND or drawer open) ───
    NotifToasts { id: toastWin; drawer: root }

    // ── 2. Slide-Out Notification History Drawer (toggled by NotificationsModule) ───────────────────
    NotifHistory { id: drawerWin; drawer: root }
}
