pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import qs.services
import qs.modules.overview
import "../overview/OverviewMath.js" as OM

// OverviewBody — shared body for the bar's workspace overview popout (BarPopoutStage & standalone OverviewPopup).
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
    readonly property string style: root.module && root.module.overviewStyle === "pins" ? "pins" : "strip"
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
    readonly property var wsList: {
        const all = (Hyprland.workspaces.values || []).filter(w => w && w.id > 0)
        const mid = root.monitor ? root.monitor.id : -1
        const onMon = mid < 0 ? all : all.filter(w => {
            const wid = w.monitor && typeof w.monitor === "object" ? w.monitor.id : w.monitor
            return wid === undefined || wid === mid
        })
        const list = (onMon.length ? onMon : all).slice().sort((a, b) => a.id - b.id)
        if (!list.length) return [1, 2, 3, 4].map(id => ({ id: id, name: String(id) }))
        // Fill gaps up to the active workspace so empty workspace numbers stay visible (ArchEclipse shows all pins).
        const byId = new Map(list.map(w => [w.id, String(w.name || "")]))
        const maxId = Math.max(root.activeId, ...list.map(w => w.id), 1)
        for (let id = 1; id <= maxId; id++) if (!byId.has(id)) byId.set(id, "")
        return Array.from(byId.keys()).sort((a, b) => a - b).slice(0, 12).map(id => ({ id: id, name: byId.get(id) }))
    }
    readonly property var reserved: {
        const o = root.monitor && root.monitor.lastIpcObject ? root.monitor.lastIpcObject : null
        return o && Array.isArray(o.reserved) ? o.reserved : [0, 0, 0, 0]
    }
    readonly property var slots: OM.barSlots(root.wsList)
    readonly property int windowCount: {
        let n = 0
        for (const s of root.slots) if (!s.fresh) n += OM.windowsOn(Hypr.clients || [], s.id).length
        return n
    }
    readonly property int gap: root.pins ? 12 : 8
    readonly property int rowW: OM.rowWidth(root.slots.length, root.screenRectNow, 8)
    readonly property real maxPanelW: Math.max(520, Math.min(1680, (root.screenNow ? root.screenNow.width : 1920) * 0.9))
    readonly property int pinCols: OM.gridCols(root.slots.length, root.screenRectNow, root.maxPanelW - 48, root.gap)
    readonly property int contentW: root.pins ? OM.gridWidth(root.pinCols, root.screenRectNow, root.gap) : root.rowW
    readonly property real availableH: root.maxBodyH > 0 ? root.maxBodyH
        : root.popouts && root.popouts.maxBodyH ? root.popouts.maxBodyH
        : Math.max(220, (root.screenNow ? root.screenNow.height : 900) * 0.62 - 60)
    property real panelW: Math.min(root.maxPanelW, Math.max(root.pins ? 860 : 520, root.contentW + 48))
    readonly property string title: root.pins ? qsTr("WORKSPACES // PINS") : qsTr("WORKSPACES // LIVE PREVIEW")
    readonly property string meta: root.slots.length + (root.pins ? qsTr(" PINS · ") : qsTr(" WORKSPACES · "))
        + root.windowCount + (root.windowCount === 1 ? qsTr(" WINDOW · ") : qsTr(" WINDOWS · "))
        + (root.pins ? qsTr("DRAG TO MOVE") : qsTr("ONE ROW"))
    readonly property color metaColor: Theme.textSecondary
    signal changed()
    spacing: 0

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
        Layout.fillWidth: true
        open: root.active
        live: root.active
        workspaces: root.wsList
        clients: Hypr.clients || []
        activeId: root.activeId
        focusedAddress: Hypr.activeWindow && Hypr.activeWindow.address ? Hypr.activeWindow.address : ""
        screenRect: root.screenRectNow
        reserved: root.reserved
        wallpaper: WallpaperService.current
        style: root.style
        maxHeight: root.availableH
        leaveCloses: true
        onCloseRequested: root.closePanel()
        onGoWorkspace: id => { Hypr.focusWorkspace(id); root.closePanel() }
        onFocusWindow: addr => root.focusWindow(addr)
        onMoveWindow: (addr, ws) => { Hypr.moveWindowToWorkspace(addr, ws, false); refreshTimer.restart() }
        onCloseWindowRequested: addr => { Hypr.closeWindow(addr); refreshTimer.restart() }
    }
}
