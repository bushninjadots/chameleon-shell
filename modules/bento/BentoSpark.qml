import QtQuick
import QtQuick.Shapes
import qs.services
import "../../services/stats/StatsParse.js" as P

// BentoSpark — a 2-minute history as a thin line over a faint fill (SystemStats histories). Redrawn only when a new
// sample lands (every 2 s); nothing animates. `max` > 0 fixes the scale (0..1 loads); 0 scales to the peak.
Item {
    id: spark
    property var values: []
    property bool fitHistory: false
    property real max: 1
    property real floor: 1
    property color color: Theme.text
    readonly property var pts: P.spark(spark.values, spark.width, spark.height, spark.max, spark.floor, spark.fitHistory).map(p => Qt.point(p.x, p.y))
    implicitHeight: 24
    Accessible.ignored: true

    Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: 1; color: Theme.hairline; opacity: 0.55 }
    Shape {
        anchors.fill: parent
        visible: spark.pts.length > 1
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: "transparent"
            fillColor: Qt.rgba(spark.color.r, spark.color.g, spark.color.b, 0.18)
            // PathPolyline starts at its own first point, so the two floor corners belong in the list (else the fill is a wedge)
            PathPolyline { path: spark.pts.length > 1 ? [Qt.point(spark.pts[0].x, spark.height)].concat(spark.pts, [Qt.point(spark.pts[spark.pts.length - 1].x, spark.height)]) : [] }
        }
        ShapePath {
            strokeColor: spark.color
            strokeWidth: 1.5
            fillColor: "transparent"
            PathPolyline { path: spark.pts }
        }
    }
}
