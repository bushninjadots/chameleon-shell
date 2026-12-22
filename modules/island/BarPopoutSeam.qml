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
    readonly property real lift: (hostChassis ? Math.max(bw, p.barBevel) : bw) + 1.5   // how far above the bar edge the band reaches
    readonly property real dip: p.notchJoin ? p.notchJoin.depth : 0

    // Unified host chassis (single bar OR floating island) stacked under modules at z: 0.5.
    readonly property Item hostChassis: p.detached ? null : p.bar && p.bar.chassis ? p.bar.chassis : (p.hostBounds && p.hostBounds.item ? p.hostBounds.item : null)
    readonly property bool islandMode: Boolean(hostChassis && !(p.bar && p.bar.chassis) && !p.hostCoversPanel)
    readonly property real rise: islandMode ? M.shoulderRise(p.flares) : 0
    readonly property point hostOff: {
        if (!hostChassis || !p.bar || !p.bar.contentItem) return Qt.point(0, 0)
        p.bar.width; hostChassis.width
        for (let cur = hostChassis, k = 0; k < 4 && cur; k++, cur = cur.parent) { cur.x; cur.y }
        return hostChassis.mapToItem(p.bar.contentItem, 0, 0)
    }
    parent: hostChassis ? hostChassis : (p.bar && p.bar.contentItem ? p.bar.contentItem : p)
    z: hostChassis ? 0.5 : 1000   // AdaptiveContainer keeps its body (the modules) at z 1
    readonly property bool slideMode: Theme.motionStyle === "slide" && !Theme.reducedMotion
    visible: p.reveal > 0 && panel.width > 0 && (p.hostCoversPanel || (islandMode && !p.isBottom && !(slideMode && p.reveal <= 0.08)))
    // top bars: the chassis leaves its lines (and its fill below the edge) out across the mouth, so nothing is painted
    // over the bar and the join keeps the bar's exact colour; this band only adds the panel's own lines
    readonly property bool cutOpen: hostChassis !== null && !p.isBottom
    readonly property Item cutHost: hostChassis
    // the opening is ours only while this seam shows: cleared on hide and on destruction (a Binding destroyed with
    // its popup would leave the bar cut open)
    readonly property var cutValue: {
        if (!seam.cutHost || seam.p.isBottom || p.reveal <= 0 || panel.width <= 0 || (seam.slideMode && p.reveal <= 0.08)) return null
        const cx = seam.hostOff.x, cy = seam.hostOff.y
        if (seam.islandMode) {
            const fl0 = seam.p.flares
            const s = Math.max(1.5, seam.rise)
            const top = Math.ceil(seam.p.edgeLine - cy - s), px = seam.panel.x - cx
            const L = (fl0.leftShoulder || fl0.leftFlush > 0) ? -24 : px - Math.max(0, fl0.left)
            const R = (fl0.rightShoulder || fl0.rightFlush > 0) ? seam.hostChassis.width + 24 : px + seam.panel.width + Math.max(0, fl0.right)
            const fillCut = (seam.p.barFill === "glass" && seam.p.reveal >= 0.96) ? Math.floor(seam.p.edgeLine - cy - s) : seam.hostChassis.height + 24
            return { x1: L, x2: R, fillTop: fillCut, edgeTop: top, ix1: L, ix2: R, lineTop: top }
        }
        if (!seam.visible || !seam.cutOpen) return null
        const T = seam.p.barEdge - cy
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
    readonly property real bandLift: islandMode ? Math.max(lift, rise + 2) : lift
    width: p.width
    x: -hostOff.x
    y: (p.isBottom ? p.barEdge - dip : (islandMode ? p.edgeLine - bandLift : p.barEdge - bandLift)) - hostOff.y
    height: islandMode ? (bandLift + 2) : (bandLift + Math.max(dip, 2))
    clip: true
    opacity: slideMode ? Math.min(1, Math.max(0, (p.reveal - 0.06) * 3.5)) * stageOpacity : stageOpacity

    // the moving screen frame joins the panel's mouth, and flows round a bar that floats off it
    readonly property var barBox: {
        const b = p.bar
        if (!b || !b.visible || b.bezelMerged || b.inset === undefined || b.floatRimY === undefined) return null
        const box = b.pillMode && b.pillHost && b.pillHost.visible ? b.pillHost : b.chassis || null
        const gap = b.attach === "flush" ? 0 : 6, far = b.inset + b.floatRimY + b.barH
        const depth = (box === b.chassis && box ? (p.isBottom ? b.height - box.y : box.y + box.height) : far) + gap
        return { x0: (box ? box.x : b.stripInset) - gap, x1: (box ? box.x + box.width : b.width - b.stripInset) + gap, depth: depth, slope: gap > 0 ? depth * 0.35 : 0 }
    }
    FrameLinkReporter { bar: seam.p.bar; part: "bar"; value: seam.barBox }
    FrameLinkReporter {
        bar: seam.p.bar; part: "popout"
        value: seam.p.bar && seam.p.bar.bezelMerged && seam.p.reveal > 0 && seam.panel.width > 0
            ? { x0: seam.panel.x - seam.p.flare, x1: seam.panel.x + seam.panel.width + seam.p.flare, reach: seam.panel.height, amount: seam.p.reveal } : null
    }

    Item {
        x: 0; y: -(seam.y + seam.hostOff.y); width: seam.p.width; height: seam.p.height   // window coordinates
        transform: Scale {
            origin.x: seam.panel.x + seam.panel.width / 2
            origin.y: seam.p.barEdge
            xScale: M.revealScale(seam.p.revealRaw, Theme.motionStyle, Theme.reducedMotion)
            yScale: xScale
        }
        Rectangle {   // the bar's double-bevel inner line stops at the panel's inner line and turns down with it
            visible: seam.p.barBevel > 0 && seam.hostChassis !== null && !seam.cutOpen
            x: seam.panel.x + seam.p.barBevel + 0.5
            width: Math.max(0, seam.panel.width - 2 * seam.p.barBevel - 1)
            y: seam.p.isBottom ? seam.p.barEdge - 0.5 : seam.p.barEdge - seam.p.barBevel - 1.5
            height: seam.p.barBevel + 2
            color: seam.p.seamSpec.start
        }
        PopoutOutline {   // the same finish repainted over the bar at the join (glow + bevel stay continuous)
            anchors.fill: parent
            line: seam.p.line; fillSpec: seam.p.seamSpec; solidFill: seam.p.seamSpec.start
            swell: seam.p.swell; swellNear: seam.p.edgeLine
            fillPath: seam.cutOpen ? "" : seam.p.outlineSvg.fill
            strokePath: seam.bw > 0 ? seam.p.outlineSvg.stroke : ""
            innerX1: seam.panel.x; innerX2: seam.panel.x + seam.panel.width
            innerNear: seam.p.isBottom ? seam.p.edgeLine + seam.p.barBevel : seam.p.edgeLine - seam.p.barBevel
            innerFar: seam.p.isBottom ? seam.panel.y : seam.panel.y + seam.panel.height
            innerCorner: seam.p.corner; innerChamfer: seam.p.chamfered; innerInset: seam.p.barBevel
            gradTop: seam.p.edgeLine; gradBottom: seam.p.isBottom ? seam.panel.y : (seam.panel.y + seam.panel.height)
        }
        BarPopoutChrome { popouts: seam.p; panel: seam.panel; showDots: false; showInk: false }
    }
}
