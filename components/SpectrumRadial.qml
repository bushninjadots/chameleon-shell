import QtQuick
import QtQuick.Shapes
import qs.services

// SpectrumRadial — a circular spectrum: one radial stroke per level around an inner radius. Without live levels it
// draws the track progress as an arc instead (the caller labels it), never a synthetic reading. Shared by Media and
// the Visualiser. One Shape, one path string per update; static at rest.
Item {
    id: s
    property var levels: []
    property real progress: -1               // fallback arc 0..1 (< 0: none)
    property real innerRadius: Math.min(width, height) * 0.3
    property color color: Theme.prismPrimary
    property color trackColor: Theme.hairline
    property real gain: 1
    readonly property real cx: width / 2
    readonly property real cy: height / 2
    readonly property real maxLen: Math.max(2, Math.min(width, height) / 2 - innerRadius - 2)
    readonly property bool live: Array.isArray(levels) && levels.length > 1 && levels.some(v => Number(v) > 0.015)
    readonly property string bars: {
        if (!live) return ""
        const n = levels.length
        let p = ""
        for (let i = 0; i < n; i++) {
            const a = -Math.PI / 2 + i / n * Math.PI * 2
            const len = 2 + Math.max(0, Math.min(1, (Number(levels[i]) || 0) * gain)) * maxLen
            const c = Math.cos(a), sn = Math.sin(a)
            p += "M " + (cx + c * innerRadius).toFixed(1) + " " + (cy + sn * innerRadius).toFixed(1)
               + " L " + (cx + c * (innerRadius + len)).toFixed(1) + " " + (cy + sn * (innerRadius + len)).toFixed(1) + " "
        }
        return p
    }
    Accessible.ignored: true
    // the Shape sits inside a plain Item: a Shape's implicit size follows its path, and the path follows the size
    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {   // the ring the bars stand on / the progress track
            strokeColor: s.trackColor; strokeWidth: 1; fillColor: "transparent"
            PathAngleArc { centerX: s.cx; centerY: s.cy; radiusX: s.innerRadius; radiusY: s.innerRadius; startAngle: 0; sweepAngle: 360 }
        }
        ShapePath {
            strokeColor: s.color; strokeWidth: Math.max(1.5, s.innerRadius * Math.PI * 2 / Math.max(1, s.levels.length) * 0.45)
            fillColor: "transparent"; capStyle: ShapePath.RoundCap
            PathSvg { path: s.bars }
        }
        ShapePath {
            strokeColor: !s.live && s.progress >= 0 ? s.color : "transparent"
            strokeWidth: 3; fillColor: "transparent"; capStyle: ShapePath.RoundCap
            PathAngleArc { centerX: s.cx; centerY: s.cy; radiusX: s.innerRadius + 4; radiusY: s.innerRadius + 4; startAngle: -90; sweepAngle: Math.max(0, s.progress) * 360 }
        }
    }
}
