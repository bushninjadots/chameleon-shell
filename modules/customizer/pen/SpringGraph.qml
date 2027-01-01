pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import qs.services
import "../../../components/Spring.js" as Spring

// SpringGraph — the sandbox's "Spring response (1 s)" plot, drawn from the exact springs the shell runs
// (components/Spring.js): the open curve 0 → 1 and the close curve 1 → 0, stretched by the motion preset's speed.
// Static geometry: recomputed only when the style, speed or size changes.
Item {
    id: graph
    property string style: Theme.motionSpring
    property real speed: Theme.motionPreset.speed || 1
    property bool instant: Theme.reducedMotion
    property real seconds: 1
    readonly property int samples: 160
    readonly property real lo: -0.12
    readonly property real hi: 1.16

    function yOf(v) { return graph.height - 3 - (v - graph.lo) / (graph.hi - graph.lo) * (graph.height - 6) }
    // run a reveal the way Spring.travel does (a close stops the moment it reaches 0); returns { pts, t90 }
    function run(open) {
        const w = graph.width, k = Spring.preset(graph.style)[open ? "open" : "close"]
        const target = open ? 1 : 0, dt = graph.seconds / graph.samples
        let x = open ? 0 : 1, v = 0, t90 = -1
        const pts = [Qt.point(0, graph.yOf(x))]
        for (let i = 1; i <= graph.samples; i++) {
            if (graph.instant || !(graph.speed > 0)) { x = target; if (t90 < 0) t90 = 0 }   // lands at once: 0, not one sample
            else if (!open && x <= 0.001) { x = 0; v = 0 }
            else { const s = Spring.step(x, v, target, k[0], k[1], dt / graph.speed); x = s.x; v = s.v }
            if (t90 < 0 && Math.abs(x - (open ? 0 : 1)) >= 0.9) t90 = i * dt
            pts.push(Qt.point(i / graph.samples * w, graph.yOf(x)))
        }
        return { pts: pts, t90: t90 }
    }
    readonly property var openRun: width > 0 && height > 0 ? run(true) : ({ pts: [Qt.point(0, 0)], t90: -1 })
    readonly property var closeRun: width > 0 && height > 0 ? run(false) : ({ pts: [Qt.point(0, 0)], t90: -1 })
    readonly property int open90Ms: Math.round(openRun.t90 * 1000)    // -1: never reaches 90% within seconds
    readonly property int close90Ms: Math.round(closeRun.t90 * 1000)
    function msText(ms) { return ms < 0 ? "> " + Math.round(graph.seconds * 1000) : String(ms) }
    // the card's readout: "INSTANT" under reduced motion (or speed 0), else "N MS"
    function readout(ms) { return ms === 0 ? "INSTANT" : graph.msText(ms) + " MS" }

    implicitHeight: 90
    Accessible.role: Accessible.Graphic
    Accessible.name: graph.open90Ms === 0 ? "Spring response: instant (reduced motion)"
                     : "Spring response over " + graph.seconds + " second: open reaches 90 percent in " + graph.msText(graph.open90Ms)
                       + " ms, close in " + graph.msText(graph.close90Ms) + " ms"

    Rectangle { anchors.fill: parent; radius: Theme.corner(6); color: Theme.surface; border.width: 1; border.color: Theme.hairline }
    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {   // targets: closed (0) and open (1)
            strokeColor: Theme.hairline; strokeWidth: 1; fillColor: "transparent"
            startX: 0; startY: graph.yOf(1)
            PathLine { x: graph.width; y: graph.yOf(1) }
            PathMove { x: 0; y: graph.yOf(0) }
            PathLine { x: graph.width; y: graph.yOf(0) }
        }
        ShapePath {
            strokeColor: Theme.textSecondary; strokeWidth: 1; fillColor: "transparent"
            PathPolyline { path: graph.closeRun.pts }
        }
        ShapePath {
            strokeColor: Theme.signal; strokeWidth: 1.5; fillColor: "transparent"
            PathPolyline { path: graph.openRun.pts }
        }
    }
    Text {
        anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: 4
        text: graph.seconds + " S"
        color: Theme.textSecondary
        font.family: Theme.fontMono
        font.pixelSize: Theme.sizeRead
        Accessible.ignored: true
    }
}
