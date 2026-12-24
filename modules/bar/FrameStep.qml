pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import qs.services
import qs.components
import "../../components/Geometry.js" as G
import "../../components/StepShape.js" as S

// FrameStep — the stepped border of a bar that is part of the screen frame. The frame draws the step in its own edge
// (Ui.frameSteps); this draws its fill, and what comes out (music, a song, a timer, a warning) as a piece of the
// frame above the windows, because the frame itself lies under them.
Item {
    id: root
    required property var bar                    // DynamicBar or SideRailBar
    required property Item box                   // the bar's one-piece box: its span along the edge
    required property real rim                   // how thick the frame is on this edge
    property var groups: []
    property bool quiet: false
    function val(key, fallback) { const v = ShellState.barValue(bar.barId, key); return v === undefined || v === "" ? fallback : v }
    readonly property bool on: bar.bezelMerged === true && bar.visible && val("border", "") === "stepped" && rim >= 24
    readonly property bool far: bar.edge === "right" || bar.edge === "bottom"
    readonly property bool upright: bar.vertical === true
    readonly property string key: (bar.outputName || "") + ":" + bar.barId
    x: upright ? (far ? bar.width - rim : 0) : box.x
    y: upright ? box.y : far ? bar.height - rim : 0
    width: upright ? rim : box.width
    height: upright ? box.height : rim

    // the frame draws the steps at rest; the one that comes out is drawn here
    readonly property StepHost host: loader.item as StepHost
    readonly property real offset: upright ? bar.screenOriginY + y : (bar.screenOriginX || 0) + x
    readonly property var steps: on && host && host.plan ? host.plan.lead.filter(s => !(s.main && host.out > 0)).map(s => Object.assign({}, s, { c: s.c + offset })) : []
    onStepsChanged: Ui.setFrameSteps(key, steps)
    Component.onDestruction: Ui.setFrameSteps(key, [])

    readonly property var finish: ShellState.bezelFinish
    readonly property color accentInk: Theme.namedColor(finish.accent, Theme.decor)
    readonly property color fillInk: Theme.namedColor(finish.fillColor, Theme.base)
    readonly property var line: Theme.barPopoutStroke(bar, null)

    Repeater {
        model: root.on && root.host && root.host.out > 0 && root.host.acts ? root.host.mains.length : 0
        Shape {
            id: patch
            required property int index
            readonly property var m: root.host ? root.host.mains[index] || null : null
            readonly property real deep: root.host ? root.host.depth : 0
            visible: m !== null && root.host.out > 0 && deep > 1
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            // [along, out] in the bar's own direction; it starts inside the frame, so no line is left across its mouth
            function outline(closed) {
                if (!visible) return ""
                const n = m.base > 0 ? root.host.drawn[m.notch] : null, inside = closed ? 5 : 0
                // in a notch the whole notch grows, from the frame's edge down
                const run = n ? Math.max(4, n.slope !== undefined ? n.slope : n.depth) : deep * (root.upright ? 0.1 : 0.6)
                const c = n ? (n.pos > 1 ? n.pos : n.pos * (root.upright ? height : width)) : m.c
                const half = n ? n.width / 2 : S.flat(m) / 2 + run, out = m.base + deep, r = n ? Math.max(4, n.radius || 0) : 4
                const pts = [[c - half, -inside, 0], [c - half, 0, r], [c - half + run, out, r], [c + half - run, out, r], [c + half, 0, r], [c + half, -inside, 0]].map(p => {
                    const o = root.far ? -p[1] : (root.upright ? width : height) + p[1]
                    return root.upright ? { x: o, y: p[0], r: p[2] } : { x: p[0], y: o, r: p[2] }
                })
                if (!closed) { pts.shift(); pts.pop(); pts[0].r = pts[3].r = 0 }
                const d = G.filleted(pts)
                return closed ? d : d.replace(/ Z$/, "")
            }
            ShapePath {
                strokeWidth: -1; strokeColor: "transparent"
                fillColor: Qt.rgba(root.fillInk.r, root.fillInk.g, root.fillInk.b, Math.max(0.97, root.finish.opacity))
                PathSvg { path: patch.outline(true) }
            }
            ShapePath {
                fillColor: "transparent"; strokeColor: root.line.color; strokeWidth: root.line.on ? root.line.width : -1; joinStyle: ShapePath.MiterJoin
                PathSvg { path: patch.outline(false) }
            }
        }
    }
    Loader {
        id: loader
        anchors.fill: parent
        active: root.on
        sourceComponent: StepHost {
            edge: root.bar.edge; shape: root.val("stepShape", "original"); show: root.val("stepShow", "line")
            notches: root.bar.notchList || []; groups: root.groups; margin: 8
            quiet: root.quiet; insists: Boolean((ShellState.geometry.bars || {})[root.bar.barId]?.stepShow); barKey: root.key; screen: root.bar.screen
            lineColor: root.line.on ? root.line.color : Theme.rim
        }
    }
}
