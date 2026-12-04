pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services
import qs.modules.overview

// WorkspaceOverview — Super+Tab workspace switcher (IPC `workspaces` toggles Ui.workspaceOverviewOpen). Port of the
// pen.dev sandbox switcher: a stage with the selected workspace's real window layout over a strip of live miniatures
// with a spring selection frame. Drag a window onto another thumbnail to move it there; arrows / Tab / wheel / hover
// select, Shift+arrows carry the focused window, Enter or a click switches, 1-9 jump, middle-click closes, Esc closes.
// The visuals live in modules/overview/ (OverviewContent is a plain Item); this file wires them to Hyprland.
Scope {
    id: root

    readonly property var screenNow: {
        const m = Hyprland.focusedMonitor
        return Quickshell.screens.find(s => m && s.name === m.name) || Quickshell.screens[0]
    }
    readonly property int activeId: {
        const m = Hyprland.focusedMonitor
        if (m && m.activeWorkspace) return m.activeWorkspace.id
        return Hypr.activeWorkspace ? Hypr.activeWorkspace.id : -1
    }
    readonly property var wsList: {
        const all = (Hyprland.workspaces.values || []).filter(w => w && w.id > 0)
        const mon = Hyprland.focusedMonitor
        const mid = mon ? mon.id : -1
        const onMon = mid < 0 ? all : all.filter(w => {
            const wid = w.monitor && typeof w.monitor === "object" ? w.monitor.id : w.monitor
            return wid === undefined || wid === mid
        })
        const list = (onMon.length ? onMon : all).slice().sort((a, b) => a.id - b.id)
        if (!list.length) return [1, 2, 3, 4].map(id => ({ id: id, name: String(id) }))
        return list.slice(0, 12).map(w => ({ id: w.id, name: String(w.name || "") }))
    }
    readonly property var reserved: {
        const o = Hyprland.focusedMonitor ? Hyprland.focusedMonitor.lastIpcObject : null
        return o && Array.isArray(o.reserved) ? o.reserved : [0, 0, 0, 0]
    }

    function focusWindow(addr) {
        if (!/^0x[0-9a-f]+$/i.test(addr)) return
        Ui.workspaceOverviewOpen = false
        const sel = "address:" + addr
        // same dispatch as WindowSwitcher.activate(); move into Hypr.focusWindow() once that exists
        Hyprland.dispatch(Hypr.lua ? "hl.dsp.focus({ window = " + JSON.stringify(sel) + " })" : "focuswindow " + sel)
    }
    Timer { id: refreshTimer; interval: 160; onTriggered: Hypr.refreshWindows() }

    // Hypr.clients is demand-driven; hold the feed only while the switcher is open.
    property bool _held: false
    function _hold(on) {
        if (on === _held) return
        _held = on
        Hypr.windowUsers = Math.max(0, Hypr.windowUsers + (on ? 1 : -1))
        if (on) Hypr.refreshWindows()
    }
    Connections {
        target: Ui
        function onWorkspaceOverviewOpenChanged() {
            root._hold(Ui.workspaceOverviewOpen)
            if (Ui.workspaceOverviewOpen) {
                Hypr.refreshWindows()
                if (Hyprland.focusedMonitor) Hyprland.refreshMonitors()
            }
        }
    }
    Component.onCompleted: _hold(Ui.workspaceOverviewOpen)
    Component.onDestruction: _hold(false)

    PanelWindow {
        id: win
        visible: Ui.workspaceOverviewOpen || content.clock > 0
        screen: root.screenNow
        anchors { top: true; bottom: true; left: true; right: true }
        exclusiveZone: 0
        color: "transparent"
        mask: Ui.workspaceOverviewOpen ? null : noInput   // closing: let clicks through while it fades
        WlrLayershell.namespace: "chameleon-workspaces"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: Ui.workspaceOverviewOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        Region { id: noInput }
        HyprlandFocusGrab { windows: [win]; active: Ui.workspaceOverviewOpen; onCleared: Ui.workspaceOverviewOpen = false }

        OverviewContent {
            id: content
            anchors.fill: parent
            open: Ui.workspaceOverviewOpen
            live: win.visible
            workspaces: root.wsList
            clients: Hypr.clients || []
            activeId: root.activeId
            focusedAddress: Hypr.activeWindow && Hypr.activeWindow.address ? Hypr.activeWindow.address : ""
            screenRect: win.screen ? ({ x: win.screen.x, y: win.screen.y, w: win.screen.width, h: win.screen.height })
                                   : ({ x: 0, y: 0, w: win.width, h: win.height })
            reserved: root.reserved
            wallpaper: WallpaperService.current
            onCloseRequested: Ui.workspaceOverviewOpen = false
            onGoWorkspace: id => { Hypr.focusWorkspace(id); Ui.workspaceOverviewOpen = false }
            onFocusWindow: addr => root.focusWindow(addr)
            onMoveWindow: (addr, ws) => { Hypr.moveWindowToWorkspace(addr, ws, false); refreshTimer.restart() }
            onPlaceWindow: (addr, ws, x, y) => {
                // floating window dropped on the stage: needs Hypr.moveWindowTo (see report); until then only the workspace moves
                if (typeof Hypr.moveWindowTo === "function") Hypr.moveWindowTo(addr, ws, x, y)
                else Hypr.moveWindowToWorkspace(addr, ws, false)
                refreshTimer.restart()
            }
            onCloseWindowRequested: addr => { Hypr.closeWindow(addr); refreshTimer.restart() }
        }
    }
}
