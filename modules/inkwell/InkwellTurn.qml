import QtQuick
import qs.services
import "Inkwell.js" as I

// InkwellTurn — Inkwell's two big moments, in ink: opening or closing the lists, and the next song. What is there goes
// grain by grain into a point and the new picture comes out of it (shaders/inkwell-turn.*). Between two songs an eye looks
// out of the empty cover, and stays until the next cover has loaded. InkwellPlayer steps it; at rest nothing exists here.
Item {
    id: turn
    required property var host
    required property Item restView
    required property Item openView
    property string kind: ""                    // "" | open | close | song
    property real q: 0
    property real time: 0
    property real _wait: 0
    readonly property bool busy: turn.kind !== ""
    readonly property bool song: turn.kind === "song"
    readonly property bool view: turn.kind === "open" || turn.kind === "close"
    readonly property bool early: turn.q < 0.58              // the next picture isn't seen yet
    readonly property var t: I.turns[turn.kind] || I.turns.song
    signal ended(string kind)

    function begin(kind) { turn.q = 0; turn._wait = 0; turn.time = Math.random() * 40; turn.kind = kind }
    function finish() { const k = turn.kind; turn.kind = ""; if (k) turn.ended(k) }
    function step(dt, back) {                   // back: turned round half-way, so get this one over with
        if (!turn.busy) return
        turn.time += dt
        const to = turn.q + dt / turn.t.du * (back ? 3 : 1)
        if (turn.song && turn.early && to >= 0.58 && !turn.host.spare.ready && turn._wait < 1.2) { turn._wait += dt; return }
        turn.q = to
        if (to >= 1) turn.finish()
    }

    // ── the two pictures, and where they lie ──
    readonly property var lay: turn.host.lay
    readonly property bool large: turn.host.listed
    readonly property real cx: turn.large ? turn.lay.ox : turn.lay.x
    readonly property real cy: turn.large ? turn.lay.oy : turn.lay.y
    readonly property real cr: turn.song ? turn.host.coverRadius(turn.large) : 0
    x: turn.song ? turn.cx - turn.cr : 0
    y: turn.song ? turn.cy - turn.cr : 0
    width: turn.song ? turn.cr * 2 : turn.host.width
    height: turn.song ? turn.cr * 2 : turn.host.height
    visible: turn.busy
    readonly property vector2d origin: turn.song ? Qt.vector2d(turn.cr, turn.cr)
        : turn.kind === "open" ? Qt.vector2d(turn.lay.x, turn.lay.y) : Qt.vector2d(turn.lay.ox, turn.lay.oy)
    readonly property real far: Math.max(1, turn.song ? turn.cr * 1.05 : I.reach(turn.origin.x, turn.origin.y, turn.width, turn.height))
    readonly property int grains: 16000                      // in one draw (a mesh has at most 65535 corners)
    readonly property int blocks: Math.max(1, Math.min(12, Math.ceil(turn.width * turn.height * 1.6 / turn.grains)))

    ShaderEffectSource { id: restTex; width: 1; height: 1; visible: false; sourceItem: turn.view ? turn.restView : null; hideSource: turn.view }
    ShaderEffectSource { id: openTex; width: 1; height: 1; visible: false; sourceItem: turn.view ? turn.openView : null; hideSource: turn.view }

    component Ink: ShaderEffect {
        anchors.fill: parent
        blending: true
        Accessible.ignored: true
        property vector2d offset
        property real block: 0
        property real grain: 1
        readonly property var was: turn.song ? turn.host.art.texture : turn.kind === "open" ? restTex : openTex
        readonly property var next: turn.song ? turn.host.spare.texture : turn.kind === "open" ? openTex : restTex
        readonly property vector4d win: Qt.vector4d(turn.t.win[0], turn.t.win[1], turn.t.win[2], turn.t.win[3])
        readonly property vector2d res: Qt.vector2d(turn.width, turn.height)
        readonly property vector2d origin: turn.origin
        readonly property real far: turn.far
        readonly property real q: turn.q
        readonly property real amp: turn.song ? turn.cr * 0.2 : turn.t.amp
        readonly property real spin: turn.t.spin
        readonly property real time: turn.time
        readonly property real disc: turn.song ? 1 : 0
        readonly property real eye: I.smooth(0.24, 0.40, turn.q) * (1 - I.smooth(0.58, 0.70, turn.q))
        readonly property real lit: Theme.base.hslLightness > 0.5 ? 0 : 1
    }
    Ink { fragmentShader: Qt.resolvedUrl("../../components/shaders/inkwell-turn.frag.qsb") }
    Repeater {
        model: turn.busy ? turn.blocks : 0
        Ink {
            required property int index
            mesh: GridMesh { resolution: Qt.size(2 * turn.grains - 1, 1) }
            vertexShader: Qt.resolvedUrl("../../components/shaders/inkwell-turn.vert.qsb")
            fragmentShader: Qt.resolvedUrl("../../components/shaders/inkwell-dot.frag.qsb")
            offset: Qt.vector2d((index * turn.grains * 0.7548776662) % 1, (index * turn.grains * 0.5698402910) % 1)
            block: index
            grain: Math.max(1.1, Math.min(3, Math.sqrt(turn.width * turn.height / (turn.blocks * turn.grains)) * 1.15))
        }
    }
}
