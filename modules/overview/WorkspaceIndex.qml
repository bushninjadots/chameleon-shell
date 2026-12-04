pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services
import qs.modules.relay

// WorkspaceIndex — the typographic workspace switcher (layout.switcherStyle = "index"; pen.dev sandbox wsindex.js).
// One full-screen Overlay PanelWindow on the focused monitor with exclusive keyboard while open; the visuals live in
// WorkspaceIndexContent (a plain Item). This file wires it to Hyprland: real workspaces, Hypr.clients (refcount held
// only while visible), moves through Hypr.moveWindowToWorkspace, switches through Hypr.focusWorkspace.
Scope {
    id: root

    readonly property bool wanted: Ui.workspaceOverviewOpen && ShellState.layout.switcherStyle === "index"
    readonly property var screenNow: {
        const m = Hyprland.focusedMonitor
        return Quickshell.screens.find(s => m && s.name === m.name) || Quickshell.screens[0]
    }
    readonly property int activeId: {
        const m = Hyprland.focusedMonitor
        if (m && m.activeWorkspace) return m.activeWorkspace.id
        return Hypr.activeWorkspace ? Hypr.activeWorkspace.id : -1
    }
    readonly property var wsIds: (Hyprland.workspaces.values || []).filter(w => w && w.id > 0).map(w => w.id)

    function close() { Ui.workspaceOverviewOpen = false }
    function focusWindow(addr) {
        if (!/^0x[0-9a-f]+$/i.test(addr)) return
        root.close()
        const sel = "address:" + addr
        // same dispatch as WorkspaceOverview / WindowSwitcher; move into Hypr.focusWindow() once that exists
        Hyprland.dispatch(Hypr.lua ? "hl.dsp.focus({ window = " + JSON.stringify(sel) + " })" : "focuswindow " + sel)
    }
    Timer { id: refreshTimer; interval: 160; onTriggered: Hypr.refreshWindows() }

    RelayHold { target: Hypr; key: "windowUsers"; when: win.visible }
    onWantedChanged: if (root.wanted) { Hypr.refreshWindows(); Hyprland.refreshWorkspaces() }

    PanelWindow {
        id: win
        visible: root.wanted || content.clock > 0
        screen: root.screenNow
        anchors { top: true; bottom: true; left: true; right: true }
        exclusiveZone: 0
        color: "transparent"
        mask: root.wanted ? null : noInput     // closing: let clicks through while it fades
        WlrLayershell.namespace: "chameleon-wsindex"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: root.wanted ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        Region { id: noInput }
        HyprlandFocusGrab { windows: [win]; active: root.wanted; onCleared: root.close() }

        WorkspaceIndexContent {
            id: content
            anchors.fill: parent
            open: root.wanted
            live: win.visible
            workspaceIds: root.wsIds
            clients: Hypr.clients || []
            activeId: root.activeId
            focusedAddress: Hypr.activeWindow && Hypr.activeWindow.address ? Hypr.activeWindow.address : ""
            onCloseRequested: root.close()
            onGoWorkspace: id => { Hypr.focusWorkspace(id); root.close() }
            onFocusWindow: addr => root.focusWindow(addr)
            onMoveWindow: (addr, ws) => { Hypr.moveWindowToWorkspace(addr, ws, false); refreshTimer.restart() }
        }
    }
}
