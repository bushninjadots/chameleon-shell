pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services
import qs.components
import qs.modules.overview.canvas

// WorkspaceOverview — Super+Tab spatial workspace canvas (IPC `workspaces` toggles Ui.workspaceOverviewOpen).
// Visuals live in modules/overview/canvas/ (CanvasOverview is a plain Item); this file wires Hyprland and services.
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
        // focus the window's workspace then the window; move into Hypr.focusWindow() once that exists
        Hyprland.dispatch(Hypr.lua ? "hl.dsp.focus({ window = " + JSON.stringify(sel) + " })" : "focuswindow " + sel)
    }
    Timer { id: refreshTimer; interval: 160; onTriggered: Hypr.refreshWindows() }

    // Feed sensors and Hypr.clients only while the canvas is open.
    property bool _held: false
    property bool _specHeld: false
    function _syncSpectrum() {
        // only while a player plays: the spectrum bars and the Silk backdrop are still otherwise
        const want = _held && MprisService.playing && !Theme.reducedMotion
        if (want === _specHeld) return
        _specHeld = want
        AudioService.spectrumUsers = Math.max(0, AudioService.spectrumUsers + (want ? 1 : -1))
    }
    function _hold(on) {
        if (on === _held) return
        _held = on
        const delta = on ? 1 : -1
        Hypr.windowUsers = Math.max(0, Hypr.windowUsers + delta)
        SystemStats.users = Math.max(0, SystemStats.users + delta)
        MprisService.users = Math.max(0, MprisService.users + delta)
        BrightnessService.users = Math.max(0, BrightnessService.users + delta)
        _syncSpectrum()
        if (on) Hypr.refreshWindows()
    }
    Connections {
        target: Theme
        function onReducedMotionChanged() { root._syncSpectrum() }
    }
    Connections {
        target: MprisService
        function onPlayingChanged() { root._syncSpectrum() }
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

        CanvasOverview {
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
            outputName: win.screen ? win.screen.name : "DP-1"
            appsList: DesktopEntries.applications.values || []
            onCloseRequested: Ui.workspaceOverviewOpen = false
            onGoWorkspace: id => { Hypr.focusWorkspace(id); Ui.workspaceOverviewOpen = false }
            onFocusWindow: addr => root.focusWindow(addr)
            onMoveWindow: (addr, ws, mode) => { Hypr.moveWindowWithLayout(addr, ws, mode); refreshTimer.restart() }
            onCloseWindowRequested: addr => { Hypr.closeWindow(addr); refreshTimer.restart() }
            onLaunchApp: id => { Ui.workspaceOverviewOpen = false; AppCatalog.launch(id) }
            onRunCapture: kind => {
                Ui.workspaceOverviewOpen = false
                if (kind === "lens") LensService.openLens()
                else CaptureService.shot(kind === "output" ? "output" : "region", 150)
            }
        }

        PointerInkLayer {
            anchors.fill: parent
            z: 55
            active: Ui.workspaceOverviewOpen
        }
    }
}
