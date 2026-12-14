pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components
import "BarPopoutMath.js" as M

// BarPopoutSeam — the join between DynamicBar and the shared popout panel. The panel sits behind the bar, so the bar's
// own lines (bottom hairline, double-bevel inner line, a notch dip) would cross its mouth and read as a box cut off by
// the bar. Above the bar, repaint the panel inside a thin band at the join: the mouth fill (near-opaque, so the bar's
// lines do not ghost through), then the outline, with the panel's inner bevel line running up to meet the bar's.
Item {
    id: seam
    required property var popouts
    required property Item panel
    property real stageOpacity: 1

    readonly property var p: popouts
    readonly property real bw: p.line.on ? Math.max(1, p.line.width) : 0
    readonly property real lift: (chassis ? Math.max(bw, p.barBevel) : bw) + 1.5   // how far above the bar edge the band reaches
    readonly property real dip: p.notchHosted ? Math.max(0, Number(p.bar ? p.bar.notchDepth : 0) || 0) : 0

    // on the bar's chassis, stacked just under its module layer: it covers the chassis' lines, never the modules
    // (bars without one chassis fall back to the window, above the strips, with a band no taller than the edge line)
    readonly property Item chassis: p.bar && p.bar.chassis ? p.bar.chassis : null
    parent: chassis ? chassis : (p.bar && p.bar.contentItem ? p.bar.contentItem : p)
    z: chassis ? 0.5 : 1000   // AdaptiveContainer keeps its body (the modules) at z 1
    readonly property bool slideMode: Theme.motionStyle === "slide" && !Theme.reducedMotion
    visible: p.reveal > 0 && p.hostCoversPanel && panel.width > 0
    // top bars: the chassis leaves its lines (and its fill below the edge) out across the mouth, so nothing is painted
    // over the bar and the join keeps the bar's exact colour; this band only adds the panel's own lines
    readonly property bool cutOpen: chassis !== null && !p.isBottom
    // islands mode, panel wider than its island: the island's lines (bottom edge, lower corners) open below the
    // shoulder tops, so its walls run straight into the panel's stepped shoulders
    readonly property Item islandHost: !chassis && !p.isBottom && p.reveal > 0 && panel.width > 0 && !p.hostCoversPanel
        && p.hostBounds.item ? p.hostBounds.item : null
    readonly property Item cutHost: chassis ? chassis : islandHost
    // the opening is ours only while this seam shows: cleared on hide and on destruction (a Binding destroyed with
    // its popup would leave the bar cut open)
    readonly property var cutValue: {
        if (seam.islandHost) {
            const o = seam.islandHost.mapToItem(seam.p.bar.contentItem, 0, 0), fl0 = seam.p.flares
            const s = Math.max(1.5, fl0.leftShoulder ? Math.max(fl0.leftShoulder.s, fl0.leftShoulder.rise || 0) : 0, fl0.rightShoulder ? Math.max(fl0.rightShoulder.s, fl0.rightShoulder.rise || 0) : 0)
            const top = Math.floor(seam.p.edgeLine - o.y - s), px = seam.panel.x - o.x
            const L = fl0.leftShoulder ? -24 : px - Math.max(0, fl0.left), R = fl0.rightShoulder ? seam.islandHost.width + 24 : px + seam.panel.width + Math.max(0, fl0.right)
            return { x1: L, x2: R, fillTop: seam.islandHost.height + 24, edgeTop: top, ix1: L, ix2: R, lineTop: top }
        }
        if (!seam.visible || !seam.cutOpen || (seam.slideMode && p.reveal <= 0.08)) return null

        const cx = seam.chassis ? seam.chassis.x : 0, cy = seam.chassis ? seam.chassis.y : 0, T = seam.p.barEdge - cy
        const x0 = seam.panel.x - cx, x1 = x0 + seam.panel.width, fl = seam.p.flares, i = seam.p.barBevel
        return { x1: x0 - Math.max(0, fl.left), x2: x1 + Math.max(0, fl.right), fillTop: T, edgeTop: Math.floor(T - seam.bw - 1.5),
                 ix1: i > 0 ? x0 + i + 0.5 : x0 - Math.max(0, fl.left), ix2: i > 0 ? x1 - i - 0.5 : x1 + Math.max(0, fl.right),
                 lineTop: i > 0 ? Math.floor(T - i - 1) : Math.floor(T - seam.bw - 1.5) }
    }
    property var appliedCut: null
    property Item cutTarget: null
    function applyCut() {
        if (seam.cutTarget && seam.cutTarget !== seam.cutHost && seam.cutTarget.cut === seam.appliedCut) seam.cutTarget.cut = null
        seam.cutTarget = seam.cutHost
        if (!seam.cutHost) { seam.appliedCut = null; return }
        if (seam.cutValue === null && seam.cutHost.cut !== seam.appliedCut) { seam.appliedCut = null; return }   // someone else's opening
        seam.cutHost.cut = seam.cutValue
        seam.appliedCut = seam.cutValue
    }
    onCutValueChanged: applyCut()
    onCutHostChanged: applyCut()
    Component.onDestruction: if (seam.cutTarget && seam.appliedCut !== null && seam.cutTarget.cut === seam.appliedCut) seam.cutTarget.cut = null
    width: p.width
    x: chassis ? -chassis.x : 0
    y: (p.isBottom ? p.barEdge - dip : p.barEdge - lift) - (chassis ? chassis.y : 0)
    height: lift + Math.max(dip, 2)
    clip: true
    opacity: slideMode ? Math.min(1, Math.max(0, (p.reveal - 0.06) * 3.5)) * stageOpacity : stageOpacity

    Item {
        x: 0; y: -(seam.y + (seam.chassis ? seam.chassis.y : 0)); width: seam.p.width; height: seam.p.height   // window coordinates
        transform: Scale {
            origin.x: seam.panel.x + seam.panel.width / 2
            origin.y: seam.p.barEdge
            xScale: M.revealScale(seam.p.revealRaw, Theme.motionStyle, Theme.reducedMotion)
            yScale: xScale
        }
        Rectangle {   // the bar's double-bevel inner line stops at the panel's inner line and turns down with it
            visible: seam.p.barBevel > 0 && seam.chassis !== null && !seam.cutOpen
            x: seam.panel.x + seam.p.barBevel + 0.5
            width: Math.max(0, seam.panel.width - 2 * seam.p.barBevel - 1)
            y: seam.p.isBottom ? seam.p.barEdge - 0.5 : seam.p.barEdge - seam.p.barBevel - 1.5
            height: seam.p.barBevel + 2
            color: seam.p.seamSpec.start
        }
        PopoutOutline {   // the same finish repainted over the bar at the join (glow + bevel stay continuous)
            anchors.fill: parent
            line: seam.p.line; fillSpec: seam.p.seamSpec; solidFill: seam.p.seamSpec.start
            fillPath: seam.cutOpen ? "" : seam.p.outlineSvg.fill
            strokePath: seam.bw > 0 ? seam.p.outlineSvg.stroke : ""
            innerX1: seam.panel.x; innerX2: seam.panel.x + seam.panel.width
            innerNear: seam.p.isBottom ? seam.p.edgeLine + seam.p.barBevel : seam.p.edgeLine - seam.p.barBevel
            innerFar: seam.p.isBottom ? seam.panel.y : seam.panel.y + seam.panel.height
            innerCorner: seam.p.corner; innerChamfer: seam.p.chamfered; innerInset: seam.p.barBevel
            gradTop: seam.p.edgeLine; gradBottom: seam.p.isBottom ? seam.panel.y : (seam.panel.y + seam.panel.height)
        }
        BarPopoutChrome { popouts: seam.p; panel: seam.panel; showDots: false }
    }
}
