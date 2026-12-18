pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import qs.services
import qs.components
import qs.modules.overview
import "../overview/OverviewMath.js" as OM

// OverviewBody — shared body for the centered bar overview island and standalone rail popup.
// It owns the Hyprland wiring the big Super+Tab overview also uses: the bar monitor, the five workspaces that monitor
// shows (its own, padded with free ids), the live client feed (held only while open), reserved work area, wallpaper,
// and the focus / move / close dispatchers (all through Hypr). Below the cards: + NEW and FULL VIEW.
ColumnLayout {
    id: root
    spacing: 8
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
    readonly property var allWorkspaces: OM.wsEntries(Hyprland.workspaces.values)
    readonly property var wsList: OM.monitorSlots(root.allWorkspaces, root.monitor ? root.monitor.id : -1, root.activeId, 5)
    readonly property var reserved: {
        const o = root.monitor && root.monitor.lastIpcObject ? root.monitor.lastIpcObject : null
        return o && Array.isArray(o.reserved) ? o.reserved : [0, 0, 0, 0]
    }
    readonly property int nextWorkspaceId: OM.nextFreeId(root.allWorkspaces, root.wsList)
    readonly property int gap: 12
    readonly property real maxPanelW: Math.max(320, Math.min(1000, (root.screenNow ? root.screenNow.width : 1920) - 24))
    readonly property real availableH: root.maxBodyH > 0 ? root.maxBodyH
        : root.popouts && root.popouts.maxBodyH ? root.popouts.maxBodyH
        : Math.max(220, (root.screenNow ? root.screenNow.height : 900) * 0.62 - 60)
    // The bar chassis grows into a centered island, never a full-width drawer.
    property real panelW: root.maxPanelW
    // Inline like ArchEclipse: no popup header row; the bar itself is the title.
    readonly property string title: ""
    readonly property string meta: ""                // BarPopoutPage / IslandPopup header contract
    readonly property color metaColor: Theme.textSecondary
    // a keyboard-opened or pinned panel stays open when the pointer leaves (like BarPopoutStage.leave())
    readonly property bool holdOpen: root.keyboardOpened || Boolean(root.popouts && root.popouts.pinned)

    // Hypr.clients is demand-driven: hold the feed only while the bay is open, like WorkspaceOverview does.
    WindowFeedHold { when: root.active }
    onActiveChanged: if (root.active) Hyprland.refreshMonitors()
    Timer { id: refreshTimer; interval: 180; running: root.active; onTriggered: Hypr.refreshWindows() }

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
        clients: Hypr.clients || []
        activeId: root.activeId
        focusedAddress: Hypr.activeWindow && Hypr.activeWindow.address ? Hypr.activeWindow.address : ""
        screenRect: root.screenRectNow
        reserved: root.reserved
        wallpaper: WallpaperService.current
        style: root.style
        padY: 4
        maxHeight: root.availableH
        leaveCloses: false
        onCloseRequested: root.closePanel()
        onGoWorkspace: id => { Hypr.focusWorkspace(id); root.closePanel() }
        onFocusWindow: addr => Hypr.focusWindow(addr)
        onMoveWindow: (addr, ws, mode) => { Hypr.moveWindowWithLayout(addr, ws, mode); refreshTimer.restart() }
        onCloseWindowRequested: addr => { Hypr.closeWindow(addr); refreshTimer.restart() }
    }

    // the way on: a fresh workspace, or up to the full overview (this button, or Super+Tab again)
    RowLayout {
        Layout.fillWidth: true
        spacing: 8
        KeyHints { Layout.fillWidth: true; hints: [{ k: "Super+Tab", t: qsTr("full view") }, { k: "Esc", t: qsTr("close") }] }
        OverviewBayButton {
            label: qsTr("+ NEW")
            a11yName: qsTr("Create a new workspace")
            onTriggered: { Hypr.focusWorkspace(root.nextWorkspaceId); root.closePanel() }
        }
        OverviewBayButton {
            label: qsTr("FULL VIEW")
            a11yName: qsTr("Open the full workspace overview")
            onTriggered: { root.closePanel(); Ui.workspaceOverviewOpen = true }
        }
    }

    HoverHandler { id: panelHover; blocking: false }
    function armLeave() { if (root.active && !root.holdOpen && !panelHover.hovered && !grid.dragging) leaveTimer.restart() }
    Timer {
        id: leaveTimer
        interval: 420
        onTriggered: if (root.active && !root.holdOpen && !panelHover.hovered && !grid.dragging) root.closePanel()
    }
    onHoldOpenChanged: if (root.holdOpen) leaveTimer.stop()
    Connections {
        target: panelHover
        function onHoveredChanged() { if (panelHover.hovered) leaveTimer.stop(); else root.armLeave() }
    }
    Connections {
        target: grid
        function onDraggingChanged() { if (grid.dragging) leaveTimer.stop(); else root.armLeave() }
    }
}
