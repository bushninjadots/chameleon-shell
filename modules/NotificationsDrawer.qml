pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services
import qs.components
import qs.modules.notif

// NotificationsDrawer — floating live toast stack (WlrLayer.Overlay) + slide-out history drawer.
// Reuses HudFrame, HazardBar, TacticalToggle, and Theme tokens exclusively (zero hardcoded hex).
Scope {
    id: root

    readonly property var screenNow: {
        const m = Hyprland.focusedMonitor
        return Quickshell.screens.find(s => m && s.name === m.name) || Quickshell.screens[0]
    }
    readonly property bool cockpit: (ShellState.bar("top").shape || "") === "notch"
    // just under the bar's strip on the right: the reserved height also counts a centre notch's dip, which the
    // right-hand drawer and toasts never sit under
    readonly property real topClearance: {
        const L = ShellState.layout, b = ShellState.bar("top") || {}
        const pen = L.barStyle === "faultline" || L.barStyle === "relay"
        const nd = !pen && b.shape === "notch" && b.attach !== "center-flush" && Array.isArray(b.notches)
            ? b.notches.reduce((m, n) => Math.max(m, Number(n.depth) || 0), 0) : 0
        return Math.max(0, ShellState.topBarReservedHeight - nd) + 6
    }

    // Group active notifications by appName (preserving newest-app-first order)
    readonly property var appGroups: {
        const list = NotificationService.activeNotifications || []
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
