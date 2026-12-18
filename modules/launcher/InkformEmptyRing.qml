pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import qs.services
import qs.modules.inkfx

Item {
    id: ring
    required property real radius
    property bool fallbackOnly: false
    width: radius * 2
    height: width
    opacity: fallbackOnly ? 0.84 : 0.32
    Accessible.ignored: true

    InkOrb {
        visible: !ring.fallbackOnly && GraphicsInfo.api !== GraphicsInfo.Software
        cx: ring.radius
        cy: ring.radius
        orbR: ring.radius * 0.88
        interactive: false
        listening: false
        fixedGlyph: ContextProfile.inkGlyphs.indexOf("fracture")
        time: 2
    }
    Repeater {
        model: ring.fallbackOnly || ring.GraphicsInfo.api === GraphicsInfo.Software ? 7 : 0
        Shape {
            id: segment
            required property int index
            anchors.fill: parent
            readonly property real r: ring.radius * (index % 2 ? 0.83 : 0.90)
            ShapePath {
                fillColor: "transparent"
                strokeColor: ring.fallbackOnly && segment.index % 2 ? Theme.prismSecondary : Theme.prismPrimary
                strokeWidth: 1.5
                PathAngleArc {
                    centerX: ring.radius; centerY: ring.radius
                    radiusX: segment.r; radiusY: segment.r
                    startAngle: segment.index * 360 / 7
                    sweepAngle: segment.index % 2 ? 31 : 42
                }
            }
        }
    }
}
