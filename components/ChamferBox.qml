import QtQuick
import QtQuick.Shapes
import qs.services
import "Geometry.js" as G

// ChamferBox — a 1px-stroked box (GPU path) whose corners follow the look: 45° cuts in chamfered looks, else round or square. Used by the Command Deck caps and leaf.
Shape {
    id: box
    property real cut: 6
    property color fill: Theme.surface
    property color stroke: Theme.hairline
    property real strokeWidth: 1
    preferredRendererType: Shape.CurveRenderer
    ShapePath {
        fillColor: box.fill
        strokeColor: box.stroke
        strokeWidth: box.strokeWidth
        joinStyle: ShapePath.MiterJoin
        PathSvg {
            path: G.path(box.width, box.height, { radius: Theme.corner(8), chamfer: Theme.chamfered ? box.cut : 0, inset: box.strokeWidth / 2 })
        }
    }
}
