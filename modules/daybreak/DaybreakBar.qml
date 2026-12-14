import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.components
import qs.modules.daybreak
import "../PenBar.js" as PenBar

// DaybreakBar — the Faultline bar (pen sandbox, layout.barStyle = "faultline"). A layer-shell
// strip on the edge PenBar.resolve(layout, variant) names (top | bottom | left | right): it reserves thickness + inset,
// and hosts DaybreakBarContent inset from the screen edge, spanning layout.penBar.length of the edge, centred. The
// input mask keeps only faultline's three islands clickable; the rest passes through to the
// windows beneath. DaybreakPeek hangs the workspace peek off the bar while a station is hovered.
// Enable from shell.qml with: LazyLoader { active: barStyle is faultline; Variants { … DaybreakBar } }
PanelWindow {
    id: win
    required property var modelData
    screen: win.modelData

    readonly property var geo: PenBar.resolve(ShellState.layout, content.variant)
    readonly property var edges: PenBar.anchors(win.geo.edge)
    readonly property real mainLen: Math.max(1, (win.geo.vertical ? win.height : win.width) - win.geo.inset * 2)
    readonly property real barLen: Math.round(win.mainLen * win.geo.length)
    readonly property real start: Math.round(win.geo.inset + (win.mainLen - win.barLen) / 2)

    anchors { top: win.edges.top; bottom: win.edges.bottom; left: win.edges.left; right: win.edges.right }
    implicitHeight: win.geo.vertical ? 0 : win.geo.height + win.geo.inset
    implicitWidth: win.geo.vertical ? win.geo.height + win.geo.inset : 0
    exclusionMode: ExclusionMode.Normal
    exclusiveZone: win.geo.height + win.geo.inset
    color: "transparent"
    WlrLayershell.namespace: "chameleon-daybreak-bar"
    WlrLayershell.layer: WlrLayer.Top
    mask: Region {
        item: content.hitA
        Region { item: content.hitB }
        Region { item: content.hitC }
    }

    DaybreakBarContent {
        id: content
        screen: win.screen
        edge: win.geo.edge
        thickness: win.geo.height
        x: win.geo.vertical ? (win.geo.edge === "left" ? win.geo.inset : 0) : win.start
        y: win.geo.vertical ? win.start : (win.geo.edge === "top" ? win.geo.inset : 0)
        width: win.geo.vertical ? win.geo.height : win.barLen
        height: win.geo.vertical ? win.barLen : win.geo.height
    }

    DaybreakPeek { host: content }
    PointerInkLayer { anchors.fill: content; z: 55; barMode: true; vertical: win.geo.vertical; active: win.visible }   // pointer ink wake (layout.pointerInk)
}
