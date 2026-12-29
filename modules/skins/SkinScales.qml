import QtQuick
import qs.services

// SkinScales — a picture of the desktop that changes into the next one in small scales (skin-scales.frag), like a
// chameleon. show(spec, from) turns to another SkinPicture; asked for again halfway, what is on the screen is what turns.
// Frames are drawn only while something turns.
Item {
    id: root
    property color light: Theme.signal
    property real cell: root.width / 74
    readonly property bool canDraw: one.canDraw
    readonly property bool turning: turn.running || root._stage !== ""
    property real progress: 1
    property int _at: 0                       // the slot whose picture is on the screen, or coming
    property string _stage: ""                // "" | loading | holding
    property var _next: null
    property point _from: Qt.point(0.5, 0.5)
    property int _ms: 1300
    signal arrived()

    // from: where the wave begins, 0..1 in the picture; ms: how long it takes (0: at once)
    function show(spec, from, ms) {
        turn.stop()
        root._next = { spec: spec }
        root._from = from || Qt.point(0.5, 0.5)
        root._ms = ms === undefined ? 1300 : ms
        const idle = root._at === 0 ? two : one
        idle.spec = spec
        root._stage = "loading"
        root._go()
    }
    function _go() {
        if (root._stage !== "loading" || !(root._at === 0 ? two : one).ready) return
        if (!root.canDraw || root._ms <= 0) { root._flip(); root.progress = 1; root.arrived(); return }
        root._stage = "holding"
        held.scheduleUpdate()
        slow.restart()
    }
    function _flip() { root._at = 1 - root._at; root._stage = ""; root._next = null }
    function _held() {
        if (root._stage !== "holding") return
        slow.stop()
        root.progress = 0
        root._flip()
        turn.duration = root._ms
        turn.start()
    }
    Timer { id: slow; interval: 250; onTriggered: root._held() }      // a window that draws no frames now

    // on, yet drawn only into their textures: inside a hidden item the mix's own shader draws nothing
    SkinPicture { id: one; width: root.width; height: root.height; visible: root.canDraw || root._at === 0; onReadyChanged: root._go() }
    SkinPicture { id: two; width: root.width; height: root.height; visible: root.canDraw || root._at === 1; onReadyChanged: root._go() }
    ShaderEffectSource { id: oneTex; sourceItem: root.canDraw ? one : null; hideSource: true; visible: false; textureSize: held.textureSize }
    ShaderEffectSource { id: twoTex; sourceItem: root.canDraw ? two : null; hideSource: true; visible: false; textureSize: held.textureSize }
    // what is on the screen, kept the moment something new begins
    ShaderEffectSource {
        id: held
        sourceItem: root.canDraw ? scalesLoader.item : null
        visible: false; live: false; recursive: true
        textureSize: { const s = Math.min(1, 2560 / Math.max(1, root.width * ratio)); return Qt.size(Math.round(root.width * ratio * s), Math.round(root.height * ratio * s)) }
        readonly property real ratio: Math.max(1, root.Window.window ? root.Window.window.devicePixelRatio : 1)
        onScheduledUpdateCompleted: root._held()
    }
    Loader {
        id: scalesLoader
        anchors.fill: parent
        active: root.canDraw
        sourceComponent: ShaderEffect {
            property var a: held
            property var b: root._at === 0 ? oneTex : twoTex
            property real progress: root.progress
            property real cell: Math.max(8, root.cell)
            property vector2d size: Qt.vector2d(width, height)
            property vector2d origin: Qt.vector2d(root._from.x * width, root._from.y * height)
            property color hot: root.light
            fragmentShader: Qt.resolvedUrl("../../components/shaders/skin-scales.frag.qsb")
        }
    }
    NumberAnimation {
        id: turn
        target: root; property: "progress"; from: 0; to: 1
        easing.type: Easing.OutSine
        onFinished: root.arrived()
    }
}
