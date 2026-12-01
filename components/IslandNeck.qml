import QtQuick
import QtQuick.Shapes
import qs.services
import "Geometry.js" as G

// IslandNeck — joins a bar island to the popup that grows out of it (G.neckPath): fill in the panel's colour,
// side lines in its border colour, so island, neck and panel read as one surface. Place it in the gap between
// the island edge (y 0) and the panel (y height); flip: the panel opens upwards (neck drawn from the bottom).
Shape {
    id: root
    property real x1: 0
    property real x2: 48
    property real radius: 6
    property bool flip: false
    property color fillColor: Theme.base
    property color strokeColor: Theme.hairline
    property real strokeWidth: 1
    readonly property var paths: G.neckPath(root.x1, root.x2, root.height, root.radius, 2)

    preferredRendererType: Shape.CurveRenderer
    transform: Scale { origin.y: root.height / 2; yScale: root.flip ? -1 : 1 }
    Accessible.ignored: true

    ShapePath {
        fillColor: root.fillColor
        strokeColor: "transparent"
        PathSvg { path: root.paths.fill }
    }
    ShapePath {
        fillColor: "transparent"
        strokeColor: root.strokeWidth > 0 ? root.strokeColor : "transparent"
        strokeWidth: Math.max(1, root.strokeWidth)
        capStyle: ShapePath.FlatCap
        PathSvg { path: root.paths.stroke }
    }
}
