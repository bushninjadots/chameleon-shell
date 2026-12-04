pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services

// ControlHub — the full control centre (pen.dev sandbox control-hub.js) on Ui.controlHubOpen. A full-screen Overlay
// layer window on the focused monitor that takes the keyboard exclusively while open; Escape, the close button or a
// click outside every block closes it. Opening it closes the other shell surfaces (the sandbox emits launcher /
// switcher / wallswitch / inbox :close). The visuals live in ControlHubContent (a plain Item, smoke-tested offscreen
// by tools/pen-hub-check.mjs). Host from shell.qml with a bare `ControlHub {}`: the window only maps while open.
Scope {
    id: root

    readonly property var screenNow: {
        const m = Hyprland.focusedMonitor
        return Quickshell.screens.find(s => m && s.name === m.name) || Quickshell.screens[0]
    }

    Connections {
        target: Ui
        function onControlHubOpenChanged() {
            if (!Ui.controlHubOpen) { Ui.controlHubView = ""; return }     // next plain open starts on the grid
            Ui.launcherOpen = false
            Ui.workspaceOverviewOpen = false
            Ui.wallpaperOpen = false
            Ui.notificationsOpen = false
            NetworkService.refreshStatus()
        }
    }

    PanelWindow {
        id: win
        visible: Ui.controlHubOpen || content.reveal > 0
        screen: root.screenNow
        anchors { top: true; bottom: true; left: true; right: true }
        exclusiveZone: 0
        color: "transparent"
        mask: Ui.controlHubOpen ? null : noInput     // closing: clicks pass through while it fades
        WlrLayershell.namespace: "chameleon-control-hub"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: Ui.controlHubOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        Region { id: noInput }
        HyprlandFocusGrab { windows: [win]; active: Ui.controlHubOpen; onCleared: Ui.controlHubOpen = false }

        ControlHubContent {
            id: content
            anchors.fill: parent
            open: Ui.controlHubOpen
            onCloseRequested: Ui.controlHubOpen = false
        }
    }
}
