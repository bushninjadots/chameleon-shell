import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services
import "../PenBar.js" as PenBar

// CyberBar — Neon Noir HUD rail window (layout.barStyle === "cyber"): a PanelWindow on the top or bottom edge
// (PenBar.resolve(layout, "cyber"): thickness, inset, centred length) that reserves thickness + inset and hosts
// CyberBarContent. The surface is tall enough for the telemetry deck (it opens away from the edge); the input mask
// follows the rail + the open part of the deck, so the rest stays click-through.
PanelWindow {
    id: win
    required property var modelData
    readonly property var pb: PenBar.resolve(ShellState.layout, "cyber")
    readonly property bool bottom: pb.edge === "bottom"
    screen: modelData
    anchors { top: !win.bottom; bottom: win.bottom; left: true; right: true }
    color: "transparent"
    implicitHeight: content.implicitHeight + pb.inset
    exclusiveZone: pb.height + pb.inset
    exclusionMode: ExclusionMode.Normal
    WlrLayershell.namespace: "chameleon-cyber-bar"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: content.deckOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    mask: Region { item: content.hitArea }

    CyberBarContent {
        id: content
        readonly property real len: Math.round(win.width * win.pb.length)
        x: Math.round((win.width - len) / 2)
        y: win.bottom ? 0 : win.pb.inset
        width: len
        height: implicitHeight
        thick: win.pb.height
        atBottom: win.bottom
        screen: win.screen
        active: win.visible
    }
}
