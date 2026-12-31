import QtQuick
import qs.services
import qs.components
import "../island"
import "../island/BarPopoutMath.js" as PM

// SideBloom — a panel that grows out of a bar at the side of the screen (SideRailBar): out of the bar's edge or the floor of its bay,
// which widens to hold it, with the same outline, spring and way from button to button as the panels of the top bar. Lies over the
// panel's window (IslandPopup), which reaches along the whole bar and never moves; the page goes in at `at`.
Item {
    id: side
    required property var pop
    readonly property var bar: pop.bar
    readonly property bool atRight: Boolean(bar && bar.isRight)
    readonly property real edge: bar && bar.edgeAt ? bar.edgeAt(pop.module.section) : 0         // from the side of the screen
    readonly property int notch: String(pop.module.section).indexOf("notch") === 0 ? Number(String(pop.module.section).slice(5)) || 0 : -1
    // an island too short to carry it: the panel stands beside it, round all round
    readonly property bool loose: {
        const it = pop.host.item, need = 14
        if (notch >= 0 || !bar || bar.single || !it) return false
        const y = it.mapToItem(null, 0, 0).y
        return restY - need < y || restY + restH + need > y + it.height
    }
    readonly property int overlap: loose ? -6 : 2             // over the bar's line, which stops at the panel's mouth
    readonly property int sill: Math.abs(overlap)       // from there on it is drawn: the window begins that far under the bar, or right at it
    readonly property real cut: Number(ShellState.barValue(bar.barId, "chamferSize")) || 0
    readonly property real corner: cut > 0 ? Math.min(18, Math.max(6, cut)) : PM.panelCorner(ShellState.barValue(bar.barId, "cornerRadius"))
    readonly property real flare: Math.min(cut > 0 ? 18 : 14, box.height * 0.3, box.width)

    // where it belongs: the middle of its button, clear of the ends of the bar
    property real middle: 0
    readonly property real restH: pop.pageH
    readonly property real restY: Math.round(Math.max(26, Math.min(middle - restH / 2, height - restH - 26)))
    property real revealRaw: 0
    property real revealV: 0
    readonly property real reveal: Math.max(0, Math.min(1, revealRaw))
    readonly property alias at: box
    readonly property alias way: way
    property bool drawn: true                    // false: the next panel of this bar draws it now
    property bool dark: true                     // its shadow, which goes first
    property var last: null                      // the panel it takes over from

    function take() {
        const before = bar.sidePanel
        drawn = true; dark = true
        middle = pop.module.mapToItem(null, 0, pop.module.height / 2).y
        bar.sidePanel = side
        if (before && before !== side && before.reveal > 0.3) {
            last = before; before.dark = false
            revealV = before.revealV; revealRaw = before.revealRaw
            way.x0 = before.way.x0; way.x1 = before.way.x1; way.h = before.way.h
            way.go()
        }
        travel.go(1)
    }
    function hide() { if (bar.sidePanel === side) travel.go(0) }
    signal gone()
    Component.onCompleted: take()
    Component.onDestruction: if (bar && bar.sidePanel === side) bar.sidePanel = null
    // the first picture of this window is there: the one before can go
    Connections { target: way; function onTicksChanged() { if (side.last) { side.last.drawn = false; side.last = null } } }

    PopoutTravel { id: way; stage: side; toX: side.restY; toW: side.restH; toH: side.pop.panelW }
    SpringTravel { id: travel; target: side; property: "revealRaw"; velocityProperty: "revealV"; speed: Theme.motionSpeed * 0.78; onFinished: if (side.revealRaw <= 0) side.gone() }

    // what shows of it: grows from the bar's edge, the page slides out from behind it
    Item {
        id: box
        readonly property real slide: Math.round(way.h) - width        // how much of the page is still behind the bar
        width: Math.round(way.h * side.reveal + (side.revealRaw > 1 ? Math.min(12, (side.revealRaw - 1) * way.h * 0.4) : 0)); height: way.w
        x: side.atRight ? side.width - side.sill - width : side.sill; y: way.x
        ShadowCaster { on: side.drawn && side.dark && box.width > 8; radius: side.cut > 0 ? 0 : side.corner; chamfer: side.cut > 0 ? side.corner : 0 }
    }
    // drawn as a panel under a top bar, then turned onto its side
    PopoutOutline {
        id: shape
        readonly property real from: side.atRight ? box.y : side.height - box.y - box.height
        readonly property real half: line.on ? line.width / 2 : 0
        readonly property var svg: PM.panelSvg(from + half, 0, box.height - 2 * half, box.width - half, 0, side.loose ? 0 : side.overlap, side.flare + half, side.flare + half, Math.min(side.corner, box.width / 2), false, side.loose ? { detached: true } : null, side.cut > 0)
        visible: side.drawn && box.width > 1
        width: side.height; height: side.width
        x: side.atRight ? side.width - side.sill : side.sill; y: side.atRight ? 0 : side.height
        transformOrigin: Item.TopLeft; rotation: side.atRight ? 90 : -90
        line: side.pop.line; fillSpec: side.pop.fillSpec
        fillPath: svg.fill; strokePath: svg.stroke
        innerX1: from; innerX2: from + box.height; innerNear: 0; innerFar: box.width
        innerCorner: side.corner; innerChamfer: side.cut > 0
        gradTop: 0; gradBottom: box.width
    }
}
