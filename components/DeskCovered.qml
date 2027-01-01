import QtQuick
import Quickshell.Hyprland

// DeskCovered — whether tiled windows fill a display, so that of the desktop only the gaps show: what moves down there can rest.
// Hyprland says that a window began or stopped floating, but not in the list of windows, which is read again then.
QtObject {
    id: root
    property var screen: null
    readonly property bool covered: root.screen !== null
        && (Hyprland.monitorFor(root.screen)?.activeWorkspace?.toplevels?.values ?? []).some(t => t.lastIpcObject?.floating !== true)
    property Timer ask: Timer { interval: 80; onTriggered: Hyprland.refreshToplevels() }
    property Connections heard: Connections {
        target: Hyprland
        function onRawEvent(e) { if (e.name === "changefloatingmode" || e.name === "openwindow") root.ask.restart() }
    }
}
