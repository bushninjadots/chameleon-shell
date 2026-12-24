// SleeperBreath — a whole picture drawn into the Sleeper's mouth grain by grain ("in"), or let out of it again ("out").
// `picture` is a texture: the frozen desktop when locking, the lock's own background when unlocking.
import QtQuick
import "Sleeper.js" as S

Item {
    id: root
    property var picture: null
    property string mode: ""
    property real q: 0
    property point mouth: Qt.point(width / 2, height / 2)
    property vector4d glint                 // the sparks' colour (SleeperFigure.glint)
    readonly property real dir: mode === "out" ? 2 : 1
    readonly property int blocks: Math.max(1, Math.min(6, Math.ceil(width * height * 1.6 / S.BLOCK)))
    visible: mode !== "" && picture !== null

    ShaderEffect {
        anchors.fill: parent
        fragmentShader: Qt.resolvedUrl("sleeper-cover.frag.qsb")
        readonly property var picture: root.picture
        readonly property vector2d res: Qt.vector2d(width, height)
        readonly property vector2d mouth: Qt.vector2d(root.mouth.x, root.mouth.y)
        readonly property real q: root.q
        readonly property real dir: root.dir
    }
    Repeater {
        model: root.visible ? root.blocks : 0
        ShaderEffect {
            required property int index
            anchors.fill: parent
            blending: true
            mesh: GridMesh { resolution: Qt.size(2 * S.BLOCK - 1, 1) }
            vertexShader: Qt.resolvedUrl("sleeper-breath.vert.qsb")
            fragmentShader: Qt.resolvedUrl("inkwell-dot.frag.qsb")
            readonly property var picture: root.picture
            readonly property vector2d res: Qt.vector2d(width, height)
            readonly property vector2d mouth: Qt.vector2d(root.mouth.x, root.mouth.y)
            readonly property vector2d offset: Qt.vector2d((index * S.BLOCK * 0.7548776662) % 1, (index * S.BLOCK * 0.5698402910) % 1)
            readonly property real block: index
            readonly property real q: root.q
            readonly property real dir: root.dir
            readonly property real grain: Math.max(1.1, Math.min(6, Math.sqrt(width * height / (root.blocks * S.BLOCK)) * 1.15))
            readonly property real time: root.q * 4
            readonly property vector4d glint: root.glint
        }
    }
}
