pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import qs.services
import qs.modules.overview
import "../overview/OverviewMath.js" as OM

// OverviewBody — shared body for the centered bar overview island and standalone rail popup.
// It owns the Hyprland wiring the big Super+Tab overview also uses: the bar monitor, its workspaces, the live client
// feed (held only while open), reserved work area, wallpaper, and the focus / move / close dispatchers.
ColumnLayout {
    id: root
    property var popouts: null
    property bool active: true
    property bool keyboardOpened: false
    property var module: null
    property bool cockpit: false                    // notch-shaped bar: the panel grows to the notch mouth's width
    property real maxBodyH: 0                       // standalone popup room; the stage supplies its own through popouts
    property var bar: popouts && popouts.bar ? popouts.bar : (module && module.bar ? module.bar : null)
    readonly property string style: root.module && root.module.overviewStyle === "strip" ? "strip" : "pins"
    readonly property bool pins: root.style === "pins"

    readonly property var monitor: {
        Hyprland.monitors.values
        if (root.bar && root.bar.screen) {
            try { return Hyprland.monitorFor(root.bar.screen) || Hyprland.focusedMonitor } catch (e) { return Hyprland.focusedMonitor }
        }
        return Hyprland.focusedMonitor
    }
    readonly property var screenNow: {
        const m = root.monitor
        const s = m ? Quickshell.screens.find(x => x.name === m.name) : null
        return s || Quickshell.screens[0] || null
    }
    readonly property var screenRectNow: root.screenNow
        ? ({ x: root.screenNow.x, y: root.screenNow.y, w: root.screenNow.width, h: root.screenNow.height })
        : ({ x: 0, y: 0, w: 1920, h: 1080 })
    readonly property int activeId: {
        if (root.monitor && root.monitor.activeWorkspace) return root.monitor.activeWorkspace.id
        return Hypr.activeWorkspace ? Hypr.activeWorkspace.id : -1
    }
    readonly property int firstWorkspaceId: Math.max(1, (root.activeId > 0 ? root.activeId : 1) - 2)
    readonly property var wsList: {
        const all = (Hyprland.workspaces.values || []).filter(w => w && w.id > 0)
        const mid = root.monitor ? root.monitor.id : -1
        const onMon = mid < 0 ? all : all.filter(w => {
            const wid = w.monitor && typeof w.monitor === "object" ? w.monitor.id : w.monitor
            return wid === undefined || wid === mid
        })
        const byId = new Map((onMon.length ? onMon : all).map(w => [w.id, String(w.name || "")]))
        return Array.from({ length: 5 }, (_, i) => {
            const id = root.firstWorkspaceId + i
            return { id: id, name: byId.get(id) || String(id) }
        })
    }
    readonly property var reserved: {
        const o = root.monitor && root.monitor.lastIpcObject ? root.monitor.lastIpcObject : null
        return o && Array.isArray(o.reserved) ? o.reserved : [0, 0, 0, 0]
    }
    readonly property var slots: root.wsList
    readonly property int nextWorkspaceId: {
        let next = 6
        for (const workspace of Hyprland.workspaces.values || []) if (workspace.id >= next) next = workspace.id + 1
        return next
    }
    readonly property int windowCount: {
        let n = 0
        for (const s of root.slots) if (!s.fresh) n += OM.windowsOn(Hypr.clients || [], s.id).length
        return n
    }
    readonly property int gap: 12
    readonly property real maxPanelW: Math.max(320, Math.min(1000, (root.screenNow ? root.screenNow.width : 1920) - 24))
    readonly property real availableH: root.maxBodyH > 0 ? root.maxBodyH
        : root.popouts && root.popouts.maxBodyH ? root.popouts.maxBodyH
        : Math.max(220, (root.screenNow ? root.screenNow.height : 900) * 0.62 - 60)
    // The bar chassis grows into a centered island, never a full-width drawer.
    property real panelW: root.maxPanelW
    // Inline like ArchEclipse: no popup header row; the bar itself is the title.
    readonly property string title: ""

    // Hypr.clients is demand-driven: hold the feed only while the bay is open, like WorkspaceOverview does.
    property bool _held: false
    function syncHold(on) {
        if (on === root._held) return
        root._held = on
        Hypr.windowUsers = Math.max(0, Hypr.windowUsers + (on ? 1 : -1))
        if (on) Hypr.refreshWindows()
    }
    onActiveChanged: {
        root.syncHold(root.active)
        if (root.active) { Hypr.refreshWindows(); Hyprland.refreshMonitors() }
    }
    Component.onCompleted: root.syncHold(root.active)
    Component.onDestruction: root.syncHold(false)
    Timer { id: refreshTimer; interval: 180; running: root.active; onTriggered: Hypr.refreshWindows() }

    function focusWindow(addr) {
        if (!/^0x[0-9a-f]+$/i.test(addr)) return
        const sel = "address:" + addr
        Hyprland.dispatch(Hypr.lua ? "hl.dsp.focus({ window = " + JSON.stringify(sel) + " })" : "focuswindow " + sel)
    }
    function closePanel() {
        if (root.popouts && typeof root.popouts.escapeFromKeyboard === "function") {
            root.popouts.escapeFromKeyboard()
            return
        }
        const back = root.keyboardOpened ? root.module : null
        Ui.islandPopup = ""
        if (back && root.bar) Ui.returnKeys(root.bar, back)
    }

    GridOverview {
        id: grid
        Layout.fillWidth: true
        open: root.active
        live: root.active
        workspaces: root.wsList
        showNewSlot: false
        clients: Hypr.clients || []
        activeId: root.activeId
        focusedAddress: Hypr.activeWindow && Hypr.activeWindow.address ? Hypr.activeWindow.address : ""
        screenRect: root.screenRectNow
        reserved: root.reserved
        wallpaper: WallpaperService.current
        style: root.style
        maxHeight: root.availableH
        leaveCloses: false
        onCloseRequested: root.closePanel()
        onGoWorkspace: id => { Hypr.focusWorkspace(id); root.closePanel() }
        onFocusWindow: addr => root.focusWindow(addr)
        onMoveWindow: (addr, ws) => { Hypr.moveWindowToWorkspace(addr, ws, false); refreshTimer.restart() }
        onCloseWindowRequested: addr => { Hypr.closeWindow(addr); refreshTimer.restart() }
    }

    OverviewWorkspaceStrip {
        activeId: root.activeId
        workspaces: root.wsList
        Layout.fillWidth: true
        Layout.leftMargin: 8
        Layout.rightMargin: 8
        onWorkspaceSelected: id => { Hypr.focusWorkspace(id); root.closePanel() }
        onNewWorkspaceRequested: { Hypr.focusWorkspace(root.nextWorkspaceId); root.closePanel() }
    }

    HoverHandler { id: panelHover; blocking: false }
    Timer {
        id: leaveTimer
        interval: 420
        onTriggered: if (root.active && !panelHover.hovered && !grid.dragging) root.closePanel()
    }
    Connections {
        target: panelHover
        function onHoveredChanged() {
            if (panelHover.hovered) leaveTimer.stop()
            else if (root.active && !grid.dragging) leaveTimer.restart()
        }
    }
    Connections {
        target: grid
        function onDraggingChanged() {
            if (grid.dragging) leaveTimer.stop()
            else if (root.active && !panelHover.hovered) leaveTimer.restart()
        }
    }
}
