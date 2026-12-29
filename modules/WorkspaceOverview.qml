pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services
import qs.components
import qs.modules.overview.canvas
import qs.modules.overview.room

// WorkspaceOverview — Super+Tab spatial workspace canvas (IPC `workspaces` toggles Ui.workspaceOverviewOpen).
// Two looks (layout.overviewLook): the dark room (modules/overview/room/) and the cards (modules/overview/canvas/), both
// plain Items; this file wires Hyprland and services.
Scope {
    id: root
    readonly property bool dark: (ShellState.layout || {}).overviewLook !== "canvas"
    // a full-screen window hides the frame: the room then takes the whole screen
    property int openedOn: -1
    readonly property bool covered: (Hypr.clients || []).some(c => c && c.workspace && c.workspace.id === root.openedOn && Number(c.fullscreen) >= 2)
    // the agent that has waited longest, if its window is open
    readonly property var agentWindow: _held && dark ? (Hypr.clients || []).find(c => c && c["class"] === "herdr-app") || null : null
    readonly property var waiting: {
        const q = agentWindow ? HerdrService.queue[0] : null
        return q ? { addr: agentWindow.address, app: q.app || q.spaceName, text: q.summary || "" } : null
    }
    property bool _agents: false
    readonly property bool wantAgents: agentWindow !== null
    onWantAgentsChanged: if (wantAgents !== _agents) { _agents = wantAgents; HerdrService.watchers += wantAgents ? 1 : -1 }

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
        if (Ui.workspaceOverviewOpen) root.openedOn = root.activeId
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
        const want = _readings && MprisService.playing && !Theme.reducedMotion
        if (want === _specHeld) return
        _specHeld = want
        AudioService.spectrumUsers = Math.max(0, AudioService.spectrumUsers + (want ? 1 : -1))
    }
    property bool _readings: false           // the cards show system readings and the spectrum; the dark room shows neither
    function _hold(on) {
        if (on === _held) return
        _held = on
        const delta = on ? 1 : -1
        Hypr.windowUsers = Math.max(0, Hypr.windowUsers + delta)
        if (on ? !root.dark : _readings) {
            _readings = on
            SystemStats.users = Math.max(0, SystemStats.users + delta)
            MprisService.users = Math.max(0, MprisService.users + delta)
            BrightnessService.users = Math.max(0, BrightnessService.users + delta)
        }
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
    Component.onDestruction: { _hold(false); if (_agents) HerdrService.watchers-- }

    // once the room stands: the frame's own layer then moves over it (the last to arrive lies on top)
    Binding { target: Ui; property: "darkRoom"; value: root.dark && view.item && view.item.clock > 0.5 && ShellState.bezelWidth > 0 && !root.covered ? feed.outputName : "" }

    PanelWindow {
        id: win
        visible: root.shownOpen || view.item !== null && view.item.clock > 0
        screen: root.screenNow
        anchors { top: true; bottom: true; left: true; right: true }
        // the cards keep to the room the bars leave; the dark room lines its windows up with the real ones, so it takes the screen
        exclusionMode: root.dark ? ExclusionMode.Ignore : ExclusionMode.Normal
        color: "transparent"
        mask: root.shownOpen ? null : noInput   // closing: let clicks through while it fades
        WlrLayershell.namespace: "chameleon-workspaces"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: root.shownOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        Region { id: noInput }
        HyprlandFocusGrab { windows: [win]; active: root.shownOpen; onCleared: Ui.workspaceOverviewOpen = false }

        Loader {
            id: view
            anchors.fill: parent
            sourceComponent: root.dark ? room : canvas
            // both looks take the same inputs and give the same signals
            onLoaded: {
                for (const name of ["open", "live", "workspaces", "takenIds", "clients", "activeId", "focusedAddress", "screenRect", "reserved", "wallpaper", "outputName", "appsList"])
                    item[name] = Qt.binding(() => feed[name])
            }
        }
        Component { id: canvas; CanvasOverview {} }
        Component { id: room; RoomOverview { frame: ShellState.bezelWidth > 0 && !root.covered ? win.inside : null; asks: root.waiting; rounding: Number(Hypr.decorationValue("rounding", 0)) || 0; tiling: Hypr.placesFreely; splitsFree: Hypr.splitsFree } }
        BezelContour { id: contour; width: win.width; height: win.height; outputName: feed.outputName }
        readonly property var inside: ({ x0: contour.x0, y0: contour.y0, x1: contour.x1, y1: contour.y1, outline: contour.cut(0), below: (contour.bays() || {}).bot || [] })
        QtObject {
            id: feed
            readonly property bool open: root.shownOpen
            readonly property bool live: win.visible
            readonly property var workspaces: root.wsList
            readonly property var takenIds: root.takenIds
            // closed: no window list, so Hyprland client events don't re-run every card's bindings in the background
            readonly property var clients: root.shownOpen || view.item && view.item.shown ? (Hypr.clients || []) : []
            readonly property int activeId: root.activeId
            readonly property string focusedAddress: Hypr.activeWindow && Hypr.activeWindow.address ? Hypr.activeWindow.address : ""
            readonly property var screenRect: win.screen ? ({ x: win.screen.x, y: win.screen.y, w: win.screen.width, h: win.screen.height })
                                                         : ({ x: 0, y: 0, w: win.width, h: win.height })
            readonly property var reserved: root.reserved
            readonly property string wallpaper: WallpaperService.current
            readonly property string outputName: win.screen ? win.screen.name : (Quickshell.screens[0] ? Quickshell.screens[0].name : "")
            readonly property var appsList: DesktopEntries.applications.values || []
        }
        Connections {
            target: view.item
            function onCloseRequested() { Ui.workspaceOverviewOpen = false }
            function onGoWorkspace(id) { Hypr.focusWorkspace(id); Ui.workspaceOverviewOpen = false }
            function onFocusWindow(addr) { root.focusWindow(addr) }
            function onMoveWindow(addr, ws, mode) { Hypr.moveWindowWithLayout(addr, ws, mode) }
            function onCloseWindowRequested(addr) { Hypr.closeWindow(addr) }
            function onLaunchApp(id) { Ui.workspaceOverviewOpen = false; AppCatalog.launch(id) }
            function onRunCapture(kind) {
                Ui.workspaceOverviewOpen = false
                if (kind === "lens") LensService.openLens()
                else CaptureService.shot(kind === "output" ? "output" : "region", root.dark ? 700 : 150)
            }
        }

        PointerInkLayer {
            anchors.fill: parent
            z: 55
            active: root.shownOpen && !root.dark    // the room has its own light
        }
    }
}
