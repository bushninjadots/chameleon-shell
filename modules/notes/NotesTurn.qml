import QtQuick
import qs.services

// NotesTurn — the page's big moments, in ink (Inkwell's shaders, inkwell-turn.*): it comes out of a point and goes back into it
// (come, go), and what it shows turns into something else (swap: the old picture is frozen, the change is made, and its grains
// settle into the new one). With less motion, or without a GPU, everything happens at once. At rest nothing is drawn here.
Item {
    id: turn
    property Item view: null                     // what changes; it fills the window, as this does
    property string kind: ""                     // "" | come | go | hold (waiting for the frozen picture) | swap
    property var change: null
    property rect box: Qt.rect(0, 0, 1, 1)
    property point origin: Qt.point(0, 0)        // in the window
    property vector4d win: Qt.vector4d(0, 0.5, 0.2, 1)
    property real du: 1
    property real amp: 20
    property real spin: 0.3
    property real q: 0
    property real time: 0
    readonly property bool busy: turn.kind !== ""
    readonly property bool plain: InkLevel.plain || GraphicsInfo.api === GraphicsInfo.Software
    readonly property int grains: 16000          // in one block
    readonly property int blocks: Math.max(1, Math.ceil(InkLevel.share * Math.min(20, turn.box.width * turn.box.height * 1.2 / turn.grains)))
    signal ended(string kind)

    function _start(kind, view, box, origin, du, amp, spin, win) {
        turn.finish()
        turn.view = view; turn.box = box; turn.origin = origin
        turn.du = du * Math.max(0.4, Theme.motionSpeed); turn.amp = amp; turn.spin = spin; turn.win = win
        turn.q = 0; turn.time = Math.random() * 40
        turn.kind = kind
    }
    function come(view, box, origin) {
        if (turn.plain) { turn.finish(); turn.ended("come"); return }
        turn._start("come", view, box, origin, 0.95, 26, 0.5, Qt.vector4d(-2, -1, 0, 1))
    }
    function go(view, box, origin) {
        if (turn.plain) { turn.finish(); turn.ended("go"); return }
        turn._start("go", view, box, origin, 0.7, 26, 0.3, Qt.vector4d(0, 1, 2, 3))
    }
    // change(): makes the change. big: the whole page moves, smoke and all; otherwise only words do
    function swap(view, box, origin, big, change) {
        if (turn.plain) { turn.finish(); change(); return }
        turn._start("hold", view, box, origin, big ? 1.05 : 0.9, big ? 30 : 17, big ? 0.3 : 0.2, big ? Qt.vector4d(0, 0.5, 0.25, 1) : Qt.vector4d(0, 0.6, 0.12, 1))
        turn.change = change
        wasTex.scheduleUpdate()
    }
    function _held() {
        if (turn.kind !== "hold") return
        const f = turn.change
        turn.change = null
        turn.kind = "swap"
        if (f) f()
    }
    function finish() {
        if (turn.kind === "hold") turn._held()
        const k = turn.kind
        turn.kind = ""
        if (k) turn.ended(k)
    }
    Timer { interval: 150; running: turn.kind === "hold"; onTriggered: turn._held() }      // the frozen picture never came
    FrameAnimation {
        running: turn.busy && turn.kind !== "hold"
        onTriggered: {
            const dt = Math.min(0.1, frameTime)
            turn.time += dt
            turn.q += dt / turn.du
            if (turn.q >= 1) turn.finish()
        }
    }

    ShaderEffectSource { id: nowTex; width: 1; height: 1; visible: false; sourceItem: turn.busy ? turn.view : null; sourceRect: turn.box; hideSource: turn.busy }
    ShaderEffectSource {
        id: wasTex
        width: 1; height: 1
        visible: false
        live: false
        sourceItem: turn.busy ? turn.view : null
        sourceRect: turn.box
        onScheduledUpdateCompleted: turn._held()
    }

    NotesInk { from: turn; now: nowTex; frozen: wasTex; visible: turn.busy; fragmentShader: Qt.resolvedUrl("../../components/shaders/inkwell-turn.frag.qsb") }
    Repeater {
        model: turn.busy ? turn.blocks * 2 : 0
        NotesInk {
            required property int index
            readonly property int part: Math.floor(index / 2)          // a mesh holds half a block (shaders/grain.glsl)
            from: turn; now: nowTex; frozen: wasTex
            mesh: GridMesh { resolution: Qt.size(3 * turn.grains / 2 - 1, 1) }
            vertexShader: Qt.resolvedUrl("../../components/shaders/inkwell-turn.vert.qsb")
            fragmentShader: Qt.resolvedUrl("../../components/shaders/inkwell-dot.frag.qsb")
            offset: Qt.vector2d((part * turn.grains * 0.7548776662) % 1, (part * turn.grains * 0.5698402910) % 1)
            block: part
            first: index % 2 * turn.grains / 2
            grain: Math.max(1.1, Math.min(3 / Math.sqrt(InkLevel.share), Math.sqrt(width * height / (turn.blocks * turn.grains)) * 1.15))
        }
    }
}
