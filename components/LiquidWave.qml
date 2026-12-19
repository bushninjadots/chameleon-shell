import QtQuick
import QtQuick.Shapes
import qs.services

// LiquidWave — a liquid waveform: a smooth filled surface through levels (0..1, e.g. AudioService.spectrum) over the
// bottom edge. With no live levels it shows a still liquid at fallbackLevel (track progress), so it never fakes a
// reading; the caller labels which one it is. Data-driven only: nothing animates at rest. Shared by Media and Visualiser.
Item {
    id: w
    property var levels: []
    property real fallbackLevel: -1          // < 0: nothing to show without levels
    property color color: Theme.prismPrimary
    property real fillAlpha: 0.55
    property real gain: 1
    readonly property bool live: Array.isArray(levels) && levels.length > 1 && levels.some(v => Number(v) > 0.015)
    readonly property var pts: {
        const H = height, W = width
        if (W <= 0 || H <= 0) return []
        if (!live) {
            if (fallbackLevel < 0) return []
            const y = H * (1 - Math.max(0.04, Math.min(1, fallbackLevel))), a = Math.max(1, H * 0.03)
            return [[0, y], [W * 0.25, y - a], [W * 0.5, y], [W * 0.75, y + a], [W, y]]
        }
        const n = levels.length, out = []
        for (let i = 0; i < n; i++) {
            const v = Math.max(0, Math.min(1, (Number(levels[i]) || 0) * gain))
            out.push([W * i / (n - 1), H - 2 - v * (H - 4)])
        }
        return out
    }
    // midpoint-quadratic smoothing through the points
    readonly property string surfacePath: {
        const p = pts
        if (p.length < 2) return ""
        let s = "M " + p[0][0].toFixed(1) + " " + p[0][1].toFixed(1)
        for (let i = 1; i < p.length - 1; i++) {
            const mx = (p[i][0] + p[i + 1][0]) / 2, my = (p[i][1] + p[i + 1][1]) / 2
            s += " Q " + p[i][0].toFixed(1) + " " + p[i][1].toFixed(1) + " " + mx.toFixed(1) + " " + my.toFixed(1)
        }
        const l = p[p.length - 1]
        return s + " L " + l[0].toFixed(1) + " " + l[1].toFixed(1)
    }
    Accessible.ignored: true
    // the Shape sits inside a plain Item: a Shape's implicit size follows its path, and the path follows the size
    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: "transparent"
            fillColor: Qt.rgba(w.color.r, w.color.g, w.color.b, w.fillAlpha)
            PathSvg { path: w.surfacePath ? w.surfacePath + " L " + w.width.toFixed(1) + " " + w.height.toFixed(1) + " L 0 " + w.height.toFixed(1) + " Z" : "" }
        }
        ShapePath {
            strokeColor: w.color; strokeWidth: 2; fillColor: "transparent"; capStyle: ShapePath.RoundCap
            PathSvg { path: w.surfacePath }
        }
    }
}
