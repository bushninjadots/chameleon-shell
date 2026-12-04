import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services

// CrtOverlay — Neon Noir CRT skin (layout.skin === "cyber"): a full-screen overlay layer that never takes input
// (empty mask, no exclusive zone, no keyboard) and draws CrtLayer at ShellState.layout.crt (0..1, default 0.55).
PanelWindow {
    id: win
    required property var modelData
    screen: modelData
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "chameleon-crt"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region {}

    readonly property var crtValue: (ShellState.layout || {}).crt
    CrtLayer {
        anchors.fill: parent
        active: win.visible
        intensity: typeof win.crtValue === "number" ? Math.max(0, Math.min(1, win.crtValue)) : 0.55
    }
}
