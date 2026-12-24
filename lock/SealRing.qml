// SealRing — the ring the keys fill, in ink (inkseal-ring.vert), or a plain arc where nothing can or should move grains.
import QtQuick
import QtQuick.Shapes

Item {
    id: root
    required property InkSeal seal
    required property var look
    required property var place

    Repeater {
        model: 2
        ShaderEffect {
            required property int index
            visible: root.seal.inked
            anchors.fill: parent
            blending: true
            mesh: GridMesh { resolution: Qt.size(3 * 7096 - 1, 1) }      // 14192 grains in two meshes: channel, ink, splashes and wet edge (see the shader)
            vertexShader: Qt.resolvedUrl("inkseal-ring.vert.qsb")
            fragmentShader: Qt.resolvedUrl("inkwell-dot.frag.qsb")
            readonly property var evA: root.seal.evA
            readonly property var evB: root.seal.evB
            readonly property var evC: root.seal.evC
            readonly property color textCol: root.look.cText
            readonly property color subCol: root.look.cTextSecondary
            readonly property color signalCol: root.look.cSignal
            readonly property color onCol: root.look.cNominal
            readonly property color warnCol: root.look.cWarn
            readonly property vector2d res: Qt.vector2d(width, height)
            readonly property vector2d centre: Qt.vector2d(root.place.cx, root.place.cy)
            readonly property real cols: 3 * 7096
            readonly property real first: index * 7096
            readonly property real radius: root.place.r
            readonly property real thick: root.place.thick
            readonly property real digitY: root.place.font * 0.37
            readonly property real level: root.seal.level
            readonly property real lean: root.seal.lean
            readonly property real wet: root.seal.wet
            readonly property real check: root.seal.check
            readonly property real spin: root.seal.spin
            readonly property real ok: root.seal.ok
            readonly property real bad: root.seal.bad
            readonly property real burst: root.seal.burst
            readonly property real burstLevel: root.seal.burstLevel
            readonly property real rest: root.seal.rest
            readonly property real q: root.seal.q
            readonly property real ph: root.seal.ph
            readonly property real kind: root.seal.kind
            readonly property real light: root.look.cBase.hslLightness > 0.5 ? 1 : 0
        }
    }
    Shape {   // no graphics card, or no ink
        visible: !root.seal.inked
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        opacity: 1 - root.seal.rest
        ShapePath {
            fillColor: "transparent"; strokeColor: root.seal.bad > 0.5 ? root.look.cWarn : root.look.cLine
            strokeWidth: root.seal.bad > 0.5 ? 4 : 1; strokeStyle: root.seal.bad > 0.5 ? ShapePath.DashLine : ShapePath.SolidLine; dashPattern: [3, 3]
            PathAngleArc { centerX: root.place.cx; centerY: root.place.cy; radiusX: root.place.r; radiusY: root.place.r; startAngle: 0; sweepAngle: 360 }
        }
        ShapePath {
            fillColor: "transparent"; strokeColor: root.seal.level <= 0 ? "transparent" : root.seal.ok > 0.5 ? root.look.cNominal : root.look.cSignal
            strokeWidth: root.place.thick * 0.6
            PathAngleArc { centerX: root.place.cx; centerY: root.place.cy; radiusX: root.place.r; radiusY: root.place.r
                           startAngle: 90 - 180 * root.seal.level; sweepAngle: 360 * root.seal.level }
        }
    }
}
