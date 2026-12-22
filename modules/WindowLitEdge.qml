pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs.services
import qs.components
import "WindowFocusRules.js" as WFR

// WindowLitEdge — the lit edge of one window (geometry.frame.litEdge), on the line of the window frame it belongs to. In the
// focus overlay's layer: it lives in the gap, under the windows.
Item {
    id: root
    required property var overlay       // WindowFocusOverlay
    required property var w             // one of its wins
    required property var music         // MusicBands
    readonly property var cfg: overlay.litEdge
    readonly property real pad: overlay.activeMode !== "none" ? WFR.effectivePad(overlay.pad, overlay.gapsIn, w.floating === true) : 1
    readonly property bool urgent: overlay.urgent[WFR.bareAddress(w.addr)] === true && !w.focused
    readonly property real clear: cfg.inset + WFR.frameRadius(overlay.hyprRounding, pad, true, 0, 0)

    x: w.x - pad; y: w.y - pad
    width: w.w + 2 * pad; height: w.h + 2 * pad

    Repeater {
        model: ScriptModel { values: root.cfg.edges }     // keeps the lines when another setting changes
        LitEdge {
            required property string modelData
            anchors.fill: parent
            edge: modelData
            lit: root.w.focused || root.urgent || root.cfg.showUnfocused
            urgent: root.urgent
            strength: root.cfg.showUnfocused && !root.w.focused && !root.urgent ? 0.35 : 1
            thickness: root.cfg.thickness; glow: root.cfg.glow; clear: root.clear
            color: Theme.namedColor(root.cfg.color, Theme.windowLine)
            bands: root?.music?.bands ?? null; music: root?.music?.amount ?? 0     // root goes first when a window closes
        }
    }
}
