import QtQuick
import QtQuick.Shapes
import qs.services

// ChamferBox — a rectangle with 45° cut corners (GPU path), 1px stroke. Used by the Command Deck caps and leaf.
Shape {
    id: box
    property real cut: 6
    property color fill: Theme.surface
    property color stroke: Theme.hairline
    property real strokeWidth: 1
    readonly property real c: Math.max(0, Math.min(cut, width * 0.45, height * 0.45))
    preferredRendererType: Shape.CurveRenderer
    ShapePath {
        fillColor: box.fill
        strokeColor: box.stroke
        strokeWidth: box.strokeWidth
        joinStyle: ShapePath.MiterJoin
        PathSvg {
            readonly property real h: box.strokeWidth / 2
            readonly property real w0: box.width - h
            readonly property real h0: box.height - h
            path: "M " + (box.c + h) + " " + h + " L " + (w0 - box.c) + " " + h + " L " + w0 + " " + (h + box.c)
                + " L " + w0 + " " + (h0 - box.c) + " L " + (w0 - box.c) + " " + h0 + " L " + (box.c + h) + " " + h0
                + " L " + h + " " + (h0 - box.c) + " L " + h + " " + (h + box.c) + " Z"
        }
    }
}
