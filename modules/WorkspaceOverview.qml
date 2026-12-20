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

    // the monitor the overview opened on: held until the next open so the canvas never jumps screens while it is up or fading
    property string heldMonitor: ""
    property bool shownOpen: false
    readonly property var monitorNow: (Hyprland.monitors.values || []).find(m => m && m.name === root.heldMonitor) || Hyprland.focusedMonitor
    readonly property var screenNow: Quickshell.screens.find(s => s.name === root.heldMonitor) || Quickshell.screens[0]
    readonly property int activeId: {
        const m = root.monitorNow
        if (m && m.activeWorkspace) return m.activeWorkspace.id
        return Hypr.activeWorkspace ? Hypr.activeWorkspace.id : -1
    }
    readonly property var allWorkspaces: (Hyprland.workspaces.values || []).filter(w => w && w.id > 0)
    // this monitor's workspaces; CanvasMath.workspaceList dedupes, sorts, adds the active one and the +NEW card
    readonly property var wsList: {
        const mid = root.monitorNow ? root.monitorNow.id : -1
        return root.allWorkspaces.filter(w => {
            const wid = w.monitor && typeof w.monitor === "object" ? w.monitor.id : w.monitor
            return mid < 0 || wid === undefined || wid === mid
        }).map(w => ({ id: w.id, name: String(w.name || "") }))
    }
    readonly property var takenIds: root.allWorkspaces.map(w => w.id)
    readonly property var reserved: {
        const o = root.monitorNow ? root.monitorNow.lastIpcObject : null
        return o && Array.isArray(o.reserved) ? o.reserved : [0, 0, 0, 0]
    }
    function _syncOpen() {
        if (Ui.workspaceOverviewOpen && Hyprland.focusedMonitor) root.heldMonitor = Hyprland.focusedMonitor.name
        root.shownOpen = Ui.workspaceOverviewOpen
    }

    function focusWindow(addr) {
        if (!/^0x[0-9a-f]+$/i.test(addr)) return
        Ui.workspaceOverviewOpen = false
        Hypr.focusWindow(addr)          // focuses the window's workspace, then the window
    }
    // no refresh timer after move/close: Hypr.qml re-queries on movewindowv2/closewindow and after a placement finishes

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
            root._syncOpen()
            root._hold(Ui.workspaceOverviewOpen)
            // the window list: _hold(true) above already fetched it (and raising Hypr.windowUsers does too)
            if (Ui.workspaceOverviewOpen) Hyprland.refreshMonitors()
        }
    }
    Component.onCompleted: { _syncOpen(); _hold(Ui.workspaceOverviewOpen) }
    Component.onDestruction: _hold(false)

    PanelWindow {
        id: win
        visible: root.shownOpen || content.clock > 0
        screen: root.screenNow
        anchors { top: true; bottom: true; left: true; right: true }
        exclusiveZone: 0
        color: "transparent"
        mask: root.shownOpen ? null : noInput   // closing: let clicks through while it fades
        WlrLayershell.namespace: "chameleon-workspaces"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: root.shownOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        Region { id: noInput }
        HyprlandFocusGrab { windows: [win]; active: root.shownOpen; onCleared: Ui.workspaceOverviewOpen = false }

        CanvasOverview {
            id: content
            anchors.fill: parent
            open: root.shownOpen
            live: win.visible
            workspaces: root.wsList
            takenIds: root.takenIds
            // closed: no window list, so Hyprland client events don't re-run every card's bindings in the background
            clients: root.shownOpen || content.shown ? (Hypr.clients || []) : []
            activeId: root.activeId
            focusedAddress: Hypr.activeWindow && Hypr.activeWindow.address ? Hypr.activeWindow.address : ""
            screenRect: win.screen ? ({ x: win.screen.x, y: win.screen.y, w: win.screen.width, h: win.screen.height })
                                   : ({ x: 0, y: 0, w: win.width, h: win.height })
            reserved: root.reserved
            wallpaper: WallpaperService.current
            outputName: win.screen ? win.screen.name : (Quickshell.screens[0] ? Quickshell.screens[0].name : "")
            appsList: DesktopEntries.applications.values || []
            onCloseRequested: Ui.workspaceOverviewOpen = false
            onGoWorkspace: id => { Hypr.focusWorkspace(id); Ui.workspaceOverviewOpen = false }
            onFocusWindow: addr => root.focusWindow(addr)
            onMoveWindow: (addr, ws, mode) => { Hypr.moveWindowWithLayout(addr, ws, mode) }
            onCloseWindowRequested: addr => { Hypr.closeWindow(addr) }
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
            active: root.shownOpen
        }
    }
}
