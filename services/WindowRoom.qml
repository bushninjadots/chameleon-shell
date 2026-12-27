pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland

// WindowRoom — where the windows are on every display, for widgets that make room for them (modules/widgets/frame/FramePanels.qml).
// Hyprland tells when a window opens, closes or changes workspace (Hypr.windowsUpdated); it says nothing while one is dragged or
// resized, so the focused one is followed through FrameSense. Not read at all without a user.
Singleton {
    id: root
    property int users: 0
    readonly property bool wanted: users > 0
    property bool _held: false
    onWantedChanged: {
        if (wanted === _held) return
        _held = wanted
        Hypr.windowUsers = Math.max(0, Hypr.windowUsers + (wanted ? 1 : -1))
        FrameSense.watchers += wanted ? 1 : -1
        if (wanted) Hypr.refreshWindows()
    }
    // the focused window while it is newer than the list of all of them. A tiled one that changes its size changes its neighbours' too
    property var front: null
    Connections {
        target: FrameSense
        enabled: root.wanted
        function onFrontChanged() { root.front = FrameSense.front; if (root.front && !root.front.floating) again.restart() }
    }
    Connections { target: Hyprland; enabled: root.wanted; function onRawEvent(e) { if (e.name.indexOf("activespecial") === 0) Hyprland.refreshMonitors() } }
    Connections { target: Hypr; enabled: root.wanted; function onWindowsUpdated() { root.front = null } }
    Timer { id: again; interval: 160; onTriggered: Hypr.refreshWindows() }

    // the windows seen on a display now: [{ x, y, w, h }], px on that display
    function on(screen) { return seen(screen).map(c => {
        const now = front && front.address === c.address ? front : { x: c.at[0], y: c.at[1], w: c.size[0], h: c.size[1] }
        return { x: now.x - screen.x, y: now.y - screen.y, w: now.w, h: now.h }
    }) }
    // the same ones as Hyprland tells them. Without a pinned one, and none at all while a special workspace lies over the rest: for WindowFill
    function own(screen) {
        const name = (screen ? Hyprland.monitorFor(screen) : null)?.lastIpcObject?.specialWorkspace?.name
        return name ? [] : seen(screen).filter(c => c.pinned !== true)
    }
    function seen(screen) {
        const mon = screen ? Hyprland.monitorFor(screen) : null
        if (!wanted || !mon) return []
        const here = mon.activeWorkspace?.id, special = mon.lastIpcObject?.specialWorkspace?.name || ""
        const out = []
        for (const c of Hypr.clients || []) {
            if (!c || c.mapped === false || c.hidden === true || !c.at || !c.size || c.monitor !== mon.id) continue
            if (c.workspace?.id !== here && !(special && c.workspace?.name === special) && c.pinned !== true) continue
            out.push(c)
        }
        return out
    }
}
