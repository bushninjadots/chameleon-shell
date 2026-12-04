import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services
import "../PenBar.js" as PenBar

// RelayBar — Overcast Relay console bar (pen.dev sandbox, layout.barStyle = "relay") on any edge:
// PenBar.resolve(layout, "relay") gives thickness (72..130, default 94), inset (gap to the edge, default 8), length
// (fraction of the edge, centred) and the edge. Top / bottom: the horizontal console (bottom mirrors it, holo cards
// hang upward); left / right: RelayRail, the console as a vertical column. The window reserves thickness + inset and
// is deeper than that so the holo cards can project off the bar; the input mask keeps only the bar strip and an open
// card clickable, everything else passes through to the windows beneath.
// The console needs room: the length never goes below 760 px across (horizontal) or 720 px along (vertical).
PanelWindow {
    id: win
    required property var modelData
    screen: win.modelData

    readonly property var pb: PenBar.resolve(ShellState.layout, "relay")
    readonly property real inset: pb.inset
    readonly property real cardRoom: 260
    readonly property real thick: pb.height
    readonly property real span: Math.max(0, (pb.vertical ? win.height : win.width) - inset * 2)
    readonly property real len: Math.round(Math.min(span, Math.max(pb.vertical ? 720 : 760, span * pb.length)))

    anchors {
        top: pb.edge !== "bottom"
        bottom: pb.edge !== "top"
        left: pb.edge !== "right"
        right: pb.edge !== "left"
    }
    implicitHeight: pb.vertical ? 0 : thick + inset + cardRoom
    implicitWidth: pb.vertical ? thick + inset + cardRoom : 0
    exclusionMode: ExclusionMode.Normal
    exclusiveZone: thick + inset
    color: "transparent"
    WlrLayershell.namespace: "chameleon-relay-bar"
    WlrLayershell.layer: WlrLayer.Top
    mask: Region {
        item: content.barHit
        Region { item: content.cardHit }
    }

    RelayBarContent {
        id: content
        screen: win.screen
        edge: win.pb.edge
        barH: win.thick
        x: win.pb.vertical ? (win.pb.edge === "left" ? win.inset : 0) : Math.round((win.width - win.len) / 2)
        y: win.pb.vertical ? Math.round((win.height - win.len) / 2) : (win.pb.edge === "top" ? win.inset : 0)
        width: win.pb.vertical ? Math.max(0, win.width - win.inset) : win.len
        height: win.pb.vertical ? win.len : Math.max(0, win.height - win.inset)
    }
}
