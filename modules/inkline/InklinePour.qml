import QtQuick
import qs.services

// InklinePour — ink that leaves the line for a target box and goes back (shaders/inkline-pour.vert). Its children are what it draws:
// their clear parts stay empty. pourIn() and pourOut() can be called at any moment; the item is
// invisible once everything is back in the line.
Item {
    id: root
    default property alias face: holder.data
    required property rect box
    property vector4d mouth: Qt.vector4d(0, 0, 60, 1)
    property real cell: 1.65                    // px between grains
    property real gather: 0
    property real clipAt: 1e6                   // no ink past this y, nor outside clipL .. clipR
    property real clipL: -1e6
    property real clipR: 1e6
    property bool live: false                   // the face keeps changing: read it every frame it does
    property int limit: 8100
    property point ptr: Qt.point(-999, -999)
    property real ptrK: 0
    property real amount: 0
    property real run: 0
    property real inkOpacity: 1                 // fades while the real thing is shown
    readonly property bool plain: GraphicsInfo.api === GraphicsInfo.Software
    readonly property bool away: root.amount <= 0 && !going.running
    readonly property bool settled: root.amount >= 1
    signal arrived()
    signal gone()

    function pourIn(ms) {
        going.stop(); root.run = 1
        going.from = root.amount; going.to = 1; going.duration = Theme.animMs(ms)
        tex.scheduleUpdate()
        going.start()
    }
    function pourOut(ms) {
        if (root.away) return
        going.stop(); root.run = 0
        going.from = root.amount; going.to = 0; going.duration = Theme.animMs(ms)
        going.start()
    }
    function drop() { going.stop(); root.amount = 0; root.gone() }
    function refresh() { tex.scheduleUpdate() }
    NumberAnimation {
        id: going
        target: root; property: "amount"
        onFinished: if (root.amount >= 1) root.arrived(); else root.gone()
    }
    Behavior on run { enabled: root.amount > 0.02 && root.amount < 1; NumberAnimation { duration: Theme.animMs(120) } }
    Behavior on ptrK { NumberAnimation { duration: Theme.animMs(180) } }

    Item {
        id: holder
        // the face itself, hidden by its texture; without a graphics card it is simply shown in place
        x: root.box.x; y: root.box.y
        width: root.box.width; height: root.box.height
        opacity: root.plain ? root.amount : 1
    }
    ShaderEffectSource {
        id: tex
        width: 1; height: 1
        visible: false
        sourceItem: root.plain ? null : holder
        hideSource: !root.plain
        live: root.live && !root.away
        textureSize: Qt.size(Math.max(2, Math.round(holder.width * 2)), Math.max(2, Math.round(holder.height * 2)))
        smooth: true
    }
    ShaderEffect {
        anchors.fill: parent
        visible: !root.plain && !root.away && root.inkOpacity > 0.004 && root.box.width > 1
        opacity: root.inkOpacity
        blending: true
        mesh: GridMesh { resolution: Qt.size(3 * root.limit - 1, 1) }
        vertexShader: Qt.resolvedUrl("../../components/shaders/inkline-pour.vert.qsb")
        fragmentShader: Qt.resolvedUrl("../../components/shaders/inkwell-dot.frag.qsb")
        Accessible.ignored: true
        readonly property var pic: tex
        readonly property vector4d box: Qt.vector4d(root.box.x, root.box.y, root.box.width, root.box.height)
        readonly property vector4d mouth: root.mouth
        readonly property color lineCol: Theme.prismPrimary
        // coarser when the box would need more grains than there are
        readonly property real step: Math.max(root.cell, Math.sqrt(root.box.width * root.box.height / root.limit) * 1.01)
        readonly property vector2d grid: Qt.vector2d(Math.floor(root.box.width / step), Math.floor(root.box.height / step))
        readonly property vector2d ptr: Qt.vector2d(root.ptr.x, root.ptr.y)
        readonly property real cols: 3 * root.limit
        readonly property real pour: root.amount
        readonly property real run: root.run
        readonly property vector4d clip: Qt.vector4d(root.clipL, root.clipR, root.clipAt, 0)
        readonly property real ptrK: root.ptrK
        readonly property real grain: step * 1.12
        readonly property real light: Theme.base.hslLightness > 0.5 ? 1 : 0
        readonly property real gather: root.gather
    }
}
