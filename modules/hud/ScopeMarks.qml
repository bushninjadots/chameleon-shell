import QtQuick
import QtQuick.Shapes
import qs.services

// ScopeMarks — static calibration grid (4 rows × 6 columns) and right-edge reference ticks of OpticalGaugeWidget's
// oscilloscope, drawn once by the scene graph under the live trace Canvas.
Shape {
    id: m
    preferredRendererType: Shape.CurveRenderer
    readonly property int w: Math.round(width)
    readonly property int h: Math.round(height)
    function alpha(c, a) { return Qt.rgba(c.r, c.g, c.b, c.a * a) }   // like Canvas globalAlpha: multiplies the token's own alpha

    ShapePath {
        strokeColor: m.alpha(Theme.hairline, 0.28); strokeWidth: 1; fillColor: "transparent"
        PathSvg { path: {
            let d = ""
            for (let g = 1; g < 4; g++) { const y = Math.round((m.h * g) / 4) + 0.5; d += "M 0 " + y + " L " + m.w + " " + y + " " }
            for (let g = 1; g < 6; g++) { const x = Math.round((m.w * g) / 6) + 0.5; d += "M " + x + " 0 L " + x + " " + m.h + " " }
            return d
        } }
    }
    ShapePath {
        strokeColor: m.alpha(Theme.hairline, 0.55); strokeWidth: 1; fillColor: "transparent"
        PathSvg { path: {
            let d = ""
            for (let ty = 4; ty < m.h; ty += 8) { const len = (ty % 16 === 4) ? 5 : 2.5; d += "M " + (m.w - len) + " " + (ty + 0.5) + " L " + m.w + " " + (ty + 0.5) + " " }
            return d
        } }
    }
}
