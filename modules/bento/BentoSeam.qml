pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components
import "../../components/Geometry.js" as G

// BentoSeam — the Bento slab's join with its bar, repainted on the bar's chassis under the modules (z 0.5 below
// AdaptiveContainer's body at z 1): covers the bar's edge and double-bevel inner line across the mouth, runs the
// slab's inner line up to meet the bar's, and never paints over a module.
Item {
    id: seam
    required property var pop
    required property Item slab
    required property QtObject grow          // the drawn box (BentoGrow)
    FrameLinkReporter {
        bar: seam.pop.bar; part: "bento"
        value: seam.pop.bar && seam.pop.morph && seam.pop.visible && seam.pop.openT > 0.01
            ? { x0: seam.winX + seam.grow.x - seam.grow.s, x1: seam.winX + seam.grow.x + seam.grow.width + seam.grow.s,
                edge: seam.pop.opensUp ? seam.pop.bar.height - seam.pop.hostT : seam.pop.hostT, reach: seam.slab.height, amount: Math.min(1, seam.pop.openT) } : null
    }
    readonly property Item hostChassis: pop.bar && pop.bar.chassis ? pop.bar.chassis : (pop.host && pop.host.item ? pop.host.item : null)
    readonly property bool islandMode: Boolean(hostChassis && !(pop.bar && pop.bar.chassis))
    readonly property real rise: islandMode ? Math.max(pop.st.s, pop.st.hr) : 0      // where the outline leaves the island's wall (Geom.paths)
    readonly property point hostOff: {
        if (!hostChassis || !pop.bar || !pop.bar.contentItem) return Qt.point(0, 0)
        pop.bar.width; hostChassis.width
        for (let cur = hostChassis, k = 0; k < 4 && cur; k++, cur = cur.parent) { cur.x; cur.y }
        return hostChassis.mapToItem(pop.bar.contentItem, 0, 0)
    }
    parent: pop.morph && pop.visible && pop.openT > 0.02 && pop.bar && pop.bar.contentItem ? (hostChassis ? hostChassis : pop.bar.contentItem) : null
    z: hostChassis ? 0.5 : 1000
    visible: pop.morph && pop.visible && pop.openT > 0.02 && slab.height > 0
    // the chassis leaves its lines (and its fill below the edge) out across the mouth: the join keeps the bar's exact
    // colour, and this band only adds the slab's own lines
    readonly property bool cutOpen: hostChassis !== null
    // the opening is ours only while this seam shows: cleared on hide and on destruction (a Binding destroyed with
    // its popup would leave the bar cut open)
    readonly property var cutValue: {
        if (!seam.visible || !seam.cutOpen) return null
        const cx = seam.hostOff.x, cy = seam.hostOff.y
        const T = Math.round(seam.pop.host ? seam.pop.hostT : 0) - cy
        const mid = seam.winX + seam.pop.growAnchorX - cx, k = seam.pop.growXScale      // pop / zoom: the drawn mouth is scaled
        const x0 = mid + (seam.grow.x - seam.pop.growAnchorX) * k, x1 = x0 + seam.grow.width * k, s = seam.grow.s * k, i = seam.bevel
        if (seam.islandMode) {
            const top = Math.ceil(T - seam.pop.strokeHalf - seam.rise)
            const L = x0 < -0.5 ? -24 : x0 - s
            const R = x1 > seam.hostChassis.width + 0.5 ? seam.hostChassis.width + 24 : x1 + s
            const fillCut = Math.floor(T - seam.pop.strokeHalf - seam.rise)
            return { x1: L, x2: R, fillTop: fillCut, edgeTop: top, ix1: L, ix2: R, lineTop: top }
        }
        return { x1: x0 - s, x2: x1 + s, fillTop: T, edgeTop: Math.floor(T - seam.bw - 1.5),
                 ix1: i > 0 ? x0 + i + 0.5 : x0 - s, ix2: i > 0 ? x1 - i - 0.5 : x1 + s, lineTop: i > 0 ? Math.floor(T - i - 1) : Math.floor(T - seam.bw - 1.5) }
    }
    property var appliedCut: null
    property Item cutTarget: null
    function applyCut() {
        if (seam.cutTarget && seam.cutTarget !== seam.hostChassis && seam.cutTarget.cut === seam.appliedCut) seam.cutTarget.cut = null
        seam.cutTarget = seam.hostChassis
        if (!seam.hostChassis) { seam.appliedCut = null; return }
        if (seam.cutValue === null && seam.hostChassis.cut !== seam.appliedCut) { seam.appliedCut = null; return }   // someone else's opening
        if (seam.hostChassis.cut === seam.appliedCut && G.sameCut(seam.appliedCut, seam.cutValue)) return   // every reveal frame: same opening
        seam.hostChassis.cut = seam.cutValue
        seam.appliedCut = seam.cutValue
    }
    onCutValueChanged: applyCut()
    onHostChassisChanged: applyCut()
    Component.onDestruction: if (seam.cutTarget && seam.appliedCut !== null && seam.cutTarget.cut === seam.appliedCut) seam.cutTarget.cut = null
    readonly property real bw: pop.line.on ? Math.max(1, pop.line.width) : 0
    // the bar's double-bevel inner line (AdaptiveContainer.bevelInset): lifted out of the mouth, met by the slab's own
    readonly property real bevel: hostChassis && pop.line.on && pop.line.doubleBevel ? Math.max(1, pop.line.width) + (((pop.bar.barSurfaceH ?? pop.bar.barH ?? 34)) < 32 ? 1.5 : 3.5) : 0
    readonly property real lift: Math.max(bw, bevel) + 1
    // while the screen frame swells, the slab's shoulders hang lower (PanelSwell): up here there is nothing left to join
    readonly property bool lowered: Boolean(pop.swell && pop.swell.mouth > 0 && pop.swell.source.presence > 0.002)
    readonly property real bandLift: islandMode ? Math.max(lift, rise + 2) : lift
    readonly property real dip: Math.max(0, Number(pop.bar ? pop.bar.notchDepth : 0) || 0)
    readonly property real winX: Math.round(pop.x0)
    readonly property real winY: Math.round(pop.host ? pop.hostT : 0) - bandLift
    readonly property var seamSpec: { const s = pop.fillSpec, f = c => Qt.rgba(c.r, c.g, c.b, Math.max(c.a, 0.97)); return s ? Object.assign({}, s, { start: f(s.start), end: f(s.end) }) : null }
    x: winX - hostOff.x; y: winY - hostOff.y
    width: pop.implicitWidth; height: seam.cutOpen ? (bandLift + 1) : (bandLift + Math.max(dip, 2)); clip: true; opacity: pop.revealAlpha
    Item {
        y: pop.anchor.rect.y - seam.winY; width: pop.implicitWidth; height: pop.implicitHeight
        transform: Scale { origin.x: pop.growAnchorX; origin.y: pop.growAnchorY; xScale: pop.growXScale; yScale: pop.growYScale }
        Rectangle {
            visible: seam.bevel > 0 && seam.seamSpec !== null && !seam.cutOpen
            x: seam.grow.x + seam.bevel + 0.5; width: Math.max(0, seam.grow.width - 2 * seam.bevel - 1)
            y: pop.topPad - seam.bevel - 1.5; height: seam.bevel + 2
            color: seam.seamSpec ? seam.seamSpec.start : "transparent"
        }
        Rectangle {   // the bar's fill ends half a pixel short of its edge: top that row up to the bar's own opacity
            readonly property color c: seam.hostChassis ? seam.hostChassis.fillColor : "transparent"
            visible: seam.cutOpen && !seam.islandMode && seam.hostChassis !== null
            x: seam.grow.x; width: seam.grow.width
            y: pop.topPad - 1; height: 1
            color: Qt.rgba(c.r, c.g, c.b, Math.max(0, 1 - (1 - c.a) / Math.max(0.001, 1 - c.a / 2)))
        }
        Rectangle {   // the one row between the bar edge and the slab window's clip (module wells overhang it): slab fill, exact
            visible: seam.cutOpen && !seam.islandMode && seam.pop.fillSpec !== null
            readonly property real reach: Math.round(seam.grow.s / 2)      // this row also runs under the start of both shoulders
            x: seam.grow.x - reach; width: seam.grow.width + 2 * reach
            y: pop.topPad; height: 1
            color: seam.pop.fillSpec ? seam.pop.fillSpec.start : "transparent"
        }
        PopoutOutline {   // the same finish repainted over the bar at the join (glow + bevel stay continuous)
            anchors.fill: parent
            line: pop.line; fillSpec: seam.islandMode ? pop.fillSpec : seam.seamSpec
            fillPath: (seam.islandMode || !seam.cutOpen) && pop.outline ? pop.outline.fill : ""
            strokePath: seam.bw > 0 && !seam.lowered && pop.outline ? pop.outline.stroke : ""
            swell: seam.bevel > 0 ? pop.swell : null; swellNear: pop.topPad - pop.strokeHalf
            innerX1: seam.bevel > 0 ? seam.grow.x : NaN; innerX2: seam.grow.x + seam.grow.width
            innerNear: pop.topPad - seam.bevel; innerFar: pop.topPad + seam.grow.height
            innerCorner: pop.st.bst === "square" ? 0 : seam.grow.br; innerChamfer: pop.st.bst !== "round"; innerInset: seam.bevel
            gradTop: pop.topPad - pop.strokeHalf; gradBottom: pop.topPad + seam.grow.height
        }
        PrismRim {
            visible: Boolean(pop.bar && pop.bar.prismRimOn && seam.bw > 0 && !seam.lowered); active: seam.visible && visible
            width: pop.implicitWidth; height: pop.implicitHeight; path: pop.outline ? pop.outline.stroke : ""; rimWidth: Math.max(1.25, seam.bw); windowOrigin: pop.prismOrigin
        }
    }
}
