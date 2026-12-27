pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import "../../../services/herdr/HeartBeat.js" as HB

// HeartTrace — one agent's pulse. It beats while the agent works, races while it needs you and is a flat line when it is
// done. "sweep" (0..1) is where the bright point is; above 1 the whole line stands still.
Item {
    id: trace
    property string beat: "working"            // the agent's state (needs, working, done, fault)
    property string address: ""
    property color ink: Theme.nominal
    property color tip: Theme.text
    property real sweep: 2
    property real weight: 2
    readonly property var pace: HB.pace(trace.beat)
    readonly property real seed: HB.seed(trace.address)
    readonly property bool plain: GraphicsInfo.api === GraphicsInfo.Software
    readonly property bool still: trace.sweep > 1 || trace.pace.high === 0
    readonly property color line: Qt.rgba(ink.r, ink.g, ink.b, ink.a * (trace.pace.high === 0 ? 0.7 : 1))
    Accessible.ignored: true

    Loader { anchors.fill: parent; active: trace.width > 8 && trace.height > 4; sourceComponent: trace.plain ? drawn : shaded }
    Component {
        id: shaded
        ShaderEffect {
            fragmentShader: Qt.resolvedUrl("../../../components/shaders/heart-trace.frag.qsb")
            property vector4d box: Qt.vector4d(width, height, trace.weight, trace.pace.gap)
            property vector4d pulse: Qt.vector4d(trace.still ? 2 : (trace.sweep + trace.seed) % 1, trace.pace.high, trace.pace.uneven, trace.seed)
            property vector4d ink: Qt.vector4d(trace.line.r, trace.line.g, trace.line.b, trace.line.a)
            property vector4d tip: Qt.vector4d(trace.tip.r * trace.tip.a, trace.tip.g * trace.tip.a, trace.tip.b * trace.tip.a, trace.tip.a)
        }
    }
    Component {                                    // without shaders: the same line, standing still
        id: drawn
        Canvas {
            id: canvas
            readonly property string look: [trace.beat, trace.line, trace.weight, trace.seed].join()
            onLookChanged: requestPaint()
            onPaint: {
                const c = getContext("2d"), h = height, w = width, seed = trace.seed, pace = trace.pace
                c.clearRect(0, 0, w, h); c.beginPath()
                for (let x = 1; x < w; x++) {
                    const t = x / pace.gap + seed
                    c.lineTo(x, h * 0.66 - pace.high * HB.beat(t - Math.floor(t)) * h * 0.56)
                }
                c.strokeStyle = String(trace.line); c.lineWidth = trace.weight; c.lineJoin = "round"; c.stroke()
            }
        }
    }
}
