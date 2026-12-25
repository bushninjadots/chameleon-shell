pragma ComponentBehavior: Bound
import QtQuick
import qs.services

// RadioGrains — the host's portrait as loose ink. A clear station holds still, only the mouth moves; another host swings into
// place grain by grain, and off a station the face falls apart into static. At rest nothing runs.
Item {
    id: grains
    property var frames: []
    property int cols: 56
    property int rows: 50
    property real cell: 5
    property real level: 0               // how loud the host is right now, 0..1
    property real loose: 0
    property color ink: Theme.text
    property color edge: Theme.muted
    property int front: 0                // which sheet holds the host you see
    property real turn: 1
    property real time: 0
    property real drift: loose
    property real mouth: Math.min(2, level * 2.6)
    width: cols * cell
    height: rows * cell
    Behavior on drift { NumberAnimation { duration: Theme.animMs(320); easing.type: Easing.OutCubic } }
    Behavior on mouth { NumberAnimation { duration: Theme.animMs(80) } }

    onFramesChanged: {
        const idle = front === 0 ? b : a
        // the host from before is still on the other sheet: nothing to paint, so nothing would call show()
        if (idle.frames === frames) show(1 - front)
        else idle.frames = frames
    }
    Component.onCompleted: a.frames = frames
    function show(which) {
        if (which === front || (which === 0 ? a : b).frames !== frames) return
        front = which
        swing.restart()
    }
    NumberAnimation { id: swing; target: grains; property: "turn"; from: 0; to: 1; duration: Theme.animMs(620); easing.type: Easing.InOutSine }
    FrameAnimation { running: grains.visible && grains.drift > 0.01; onTriggered: grains.time = (grains.time + Math.min(0.1, frameTime)) % 600 }

    RadioSheet { id: a; cols: grains.cols; rows: grains.rows; onReady: grains.show(0) }
    RadioSheet { id: b; cols: grains.cols; rows: grains.rows; onReady: grains.show(1) }
    ShaderEffectSource { id: aTex; width: 1; height: 1; visible: false; sourceItem: a; hideSource: true; smooth: false; textureSize: Qt.size(a.width, a.height) }
    ShaderEffectSource { id: bTex; width: 1; height: 1; visible: false; sourceItem: b; hideSource: true; smooth: false; textureSize: Qt.size(b.width, b.height) }
    ShaderEffect {
        anchors.fill: parent
        blending: true
        Accessible.ignored: true
        mesh: GridMesh { resolution: Qt.size(3 * grains.cols * grains.rows - 1, 1) }
        readonly property real cols: grains.cols
        readonly property real rows: grains.rows
        readonly property real cell: grains.cell
        readonly property real mouth: grains.mouth
        readonly property real turn: grains.turn
        readonly property real loose: grains.drift
        readonly property real time: grains.time
        readonly property color ink: grains.ink
        readonly property color edge: grains.edge
        readonly property var was: grains.front === 0 ? bTex : aTex
        readonly property var now: grains.front === 0 ? aTex : bTex
        vertexShader: Qt.resolvedUrl("../../components/shaders/radio-grains.vert.qsb")
        fragmentShader: Qt.resolvedUrl("../../components/shaders/inkwell-dot.frag.qsb")
    }
}
