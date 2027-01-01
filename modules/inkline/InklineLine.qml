import QtQuick
import qs.services
import "Inkline.js" as I

// InklineLine — draws the line (shaders/inkline-line.vert). It holds no clock: every property below is moved by an animation
// or a service, so a line where nothing changes is not drawn again. Without a graphics card it is plain strokes.
Item {
    id: line
    required property var pieces
    property real outward: 1
    property real lit: 0
    property real amp: 0
    property real ptrX: 0
    property real ptrK: 0
    property real fault: 0
    property real bead: 0
    property real pulseX: 0
    property real pulseK: 0
    property real pulseW: 40
    property vector4d skip: Qt.vector4d(0, 0, 0, 0)   // from, to, 1: a panel lies over the line there
    property matrix4x4 specA: Qt.matrix4x4(0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0)
    property matrix4x4 specB: Qt.matrix4x4(0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0)
    readonly property bool plain: GraphicsInfo.api === GraphicsInfo.Software
    readonly property var drawn: I.fit(line.pieces)
    readonly property real total: I.total(line.drawn)

    ShaderEffect {
        anchors.fill: parent
        visible: !line.plain && line.total > 1
        blending: true
        mesh: GridMesh { resolution: Qt.size(3 * 6000 - 1, 1) }
        vertexShader: Qt.resolvedUrl("../../components/shaders/inkline-line.vert.qsb")
        fragmentShader: Qt.resolvedUrl("../../components/shaders/inkwell-dot.frag.qsb")
        Accessible.ignored: true
        readonly property matrix4x4 segA: Qt.matrix4x4(...I.pack(line.drawn, 0))
        readonly property matrix4x4 segB: Qt.matrix4x4(...I.pack(line.drawn, 4))
        readonly property matrix4x4 segC: Qt.matrix4x4(...I.pack(line.drawn, 8))
        readonly property matrix4x4 specA: line.specA
        readonly property matrix4x4 specB: line.specB
        readonly property vector4d pulse: Qt.vector4d(line.pulseX, line.pulseK, line.pulseW, line.ptrX)
        readonly property color inkA: Theme.prismPrimary
        readonly property color inkB: Theme.prismTertiary
        readonly property color restCol: Theme.muted
        readonly property color textCol: Theme.text
        readonly property color warnCol: Theme.warning
        readonly property vector4d skip: line.skip
        readonly property real cols: 3 * 6000
        readonly property real count: Math.min(6000, line.total * 2.1)
        readonly property real total: line.total
        readonly property real outward: line.outward
        readonly property real lit: line.lit
        readonly property real amp: line.amp
        readonly property real ptrK: line.ptrK
        readonly property real fault: line.fault
        readonly property real grain: 1.15
        readonly property real bead: line.bead
    }
    Repeater {
        model: line.plain ? line.drawn : []
        Item {
            id: bit
            required property var modelData
            required property int index
            readonly property real before: I.total(line.drawn.slice(0, bit.index))
            visible: Math.abs(bit.modelData[3] - bit.modelData[1]) < 1
            x: bit.modelData[0]; y: bit.modelData[1] - 1
            width: bit.modelData[2] - bit.modelData[0]; height: 2
            Rectangle { anchors.fill: parent; color: Theme.muted; opacity: 0.55 }
            Rectangle {
                height: parent.height
                width: I.clamp(line.lit * line.total - bit.before, 0, bit.width)
                color: line.fault > 0.5 ? Theme.warning : Theme.prismPrimary
            }
        }
    }
}
