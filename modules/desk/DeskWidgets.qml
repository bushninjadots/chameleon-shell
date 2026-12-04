pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services

// DeskWidgets — the plain desktop clock / date / telemetry of the pen.dev sandbox (widgets.js) on one screen.
// modules/PenSurfaces.qml creates one per screen while layout.deskWidgets.enabled is true and layout.deskHud is not
// (the Relay desk replaces it, as in the sandbox). Bottom layer: over the wallpaper (Background), under windows and
// bars. The surface is only as big as the widget and fully click-through (empty input mask). Position:
// layout.deskWidgets.x / .y (default 64, 120). Hidden while a fullscreen window covers the screen, so nothing ticks.
PanelWindow {
    id: win
    required property var modelData
    readonly property var cfg: ShellState.layout.deskWidgets || ({})
    readonly property bool covered: (Hyprland.monitorFor(win.screen)?.activeWorkspace?.hasFullscreen ?? false) === true

    screen: win.modelData
    anchors { top: true; left: true }
    margins { top: Math.round(Number(win.cfg.y ?? 120)); left: Math.round(Number(win.cfg.x ?? 64)) }
    implicitWidth: Math.max(1, content.implicitWidth)
    implicitHeight: Math.max(1, content.implicitHeight)
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    mask: Region {}
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.namespace: "chameleon-desk-widgets"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    DeskWidgetsContent { id: content; visible: !win.covered }
}
