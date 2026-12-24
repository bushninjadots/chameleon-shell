pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.modules.stash
import "../stash/StashPlacement.js" as Placement

// InkFlightItem — one picture as grains, from one box to another (shaders/inkhold.vert). The picture is a StashFace that only
// its texture shows. It waits for the picture to load, then runs once.
Item {
    id: root
    required property var flight
    signal landed()

    readonly property rect from: Placement.fit(face.natural.width, face.natural.height, root.flight.from)
    readonly property rect to: Placement.fit(face.natural.width, face.natural.height, root.flight.to)
    readonly property bool wide: root.from.width * root.from.height > root.to.width * root.to.height
    readonly property rect big: root.wide ? root.from : root.to
    readonly property int part: 9600                        // grains in one mesh (shaders/grain.glsl)
    // as fine as the size asks for, up to five meshes; half as many grains with light ink
    readonly property real step: Math.max(1.7, Math.sqrt(root.big.width * root.big.height / (root.part * 5)) * 1.01) / Math.sqrt(InkLevel.share)
    readonly property vector2d grid: Qt.vector2d(Math.max(1, Math.floor(root.big.width / root.step)), Math.max(1, Math.floor(root.big.height / root.step)))
    readonly property int each: Math.min(root.part, root.grid.x * root.grid.y)
    property real q: 0
    property bool started: false

    function start() {
        if (root.started) return
        root.started = true
        tex.scheduleUpdate()
        run.start()
    }
    SequentialAnimation {
        id: run
        PauseAnimation { duration: Math.max(0, root.flight.wait) }
        NumberAnimation { target: root; property: "q"; from: 0; to: 1; duration: Math.max(1, Theme.animMs(root.flight.ms)) }
        onFinished: root.landed()
    }
    Timer { interval: 700; running: !root.started; onTriggered: root.landed() }     // no picture: show the real thing

    Rectangle {     // the place a screenshot was taken from dims and clears as the grains leave
        visible: root.flight.hole && root.started
        x: root.flight.from.x; y: root.flight.from.y
        width: root.flight.from.width; height: root.flight.from.height
        color: Theme.base
        opacity: 0.8 * Math.max(0, 1 - root.q / 0.75)
    }
    StashFace {
        id: face
        // the size asked for, not the fitted one: a new size would load the picture again
        readonly property rect box: root.flight.from.width * root.flight.from.height > root.flight.to.width * root.flight.to.height ? root.flight.from : root.flight.to
        width: box.width; height: box.height
        entry: root.flight.face
        sharp: true
        onReadyChanged: if (face.ready) Qt.callLater(root.start)
        Component.onCompleted: if (face.ready) Qt.callLater(root.start)
    }
    ShaderEffectSource {
        id: tex
        width: 1; height: 1
        visible: false
        sourceItem: face
        hideSource: true
        live: false
        smooth: true
        mipmap: true
    }
    Repeater {
        model: Math.min(5, Math.ceil(root.grid.x * root.grid.y / root.part))
        ShaderEffect {
            required property int index
            anchors.fill: parent
            visible: root.started && (root.q > 0 || root.flight.startA > 0) && !(root.flight.back && root.q === 0)
            blending: true
            mesh: GridMesh { resolution: Qt.size(3 * root.each - 1, 1) }
            vertexShader: Qt.resolvedUrl("../../components/shaders/inkhold.vert.qsb")
            fragmentShader: Qt.resolvedUrl("../../components/shaders/inkhold.frag.qsb")
            Accessible.ignored: true
            readonly property var pic: tex
            readonly property vector4d from: Qt.vector4d(root.from.x, root.from.y, root.from.width, root.from.height)
            readonly property vector4d to: Qt.vector4d(root.to.x, root.to.y, root.to.width, root.to.height)
            readonly property color ink: root.flight.fault ? Theme.warning : Theme.prismPrimary
            readonly property vector2d grid: root.grid
            readonly property real cols: 3 * root.each
            readonly property real first: index * root.part
            readonly property real q: root.flight.back ? 1 - root.q : root.q
            readonly property real fall: root.flight.fall ? 1 : 0
            readonly property real startA: root.flight.startA
            readonly property real endA: root.flight.endA
            readonly property real fault: root.flight.fault ? 1 : 0
            readonly property real floorY: root.height
            readonly property real radFrom: root.flight.radFrom
            readonly property real radTo: root.flight.radTo
        }
    }
}
