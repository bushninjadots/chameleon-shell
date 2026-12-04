import QtQuick
import QtQuick.Shapes
import qs.services

// CutShape — the sandbox corner model with round = 0: a rectangle whose four corners are cut at 45° by tl/tr/br/bl px
// (each clamped to 0.45 of the short side). GPU path; dashed outlines fall back to the geometry renderer.
Shape {
    id: box
    property real tl: 0
    property real tr: 0
    property real br: 0
    property real bl: 0
    property color fill: Theme.surface
    property color stroke: Theme.hairline
    property real strokeWidth: 1
    property bool dashed: false
    readonly property real lim: Math.max(0, Math.min(width, height) * 0.45)
    function cl(v) { return Math.max(0, Math.min(v, box.lim)) }
    preferredRendererType: box.dashed ? Shape.GeometryRenderer : Shape.CurveRenderer

    ShapePath {
        fillColor: box.fill
        strokeColor: box.strokeWidth > 0 ? box.stroke : "transparent"
        strokeWidth: box.strokeWidth
        strokeStyle: box.dashed ? ShapePath.DashLine : ShapePath.SolidLine
        dashPattern: [3, 3]
        joinStyle: ShapePath.MiterJoin
        PathSvg {
            readonly property real h: box.strokeWidth / 2
            readonly property real r: box.width - h
            readonly property real b: box.height - h
            readonly property real a: box.cl(box.tl)
            readonly property real c2: box.cl(box.tr)
            readonly property real d: box.cl(box.br)
            readonly property real e: box.cl(box.bl)
            path: "M " + (h + a) + " " + h + " L " + (r - c2) + " " + h + " L " + r + " " + (h + c2)
                + " L " + r + " " + (b - d) + " L " + (r - d) + " " + b + " L " + (h + e) + " " + b
                + " L " + h + " " + (b - e) + " L " + h + " " + (h + a) + " Z"
        }
    }
}
