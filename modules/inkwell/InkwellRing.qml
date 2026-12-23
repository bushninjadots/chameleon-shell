import QtQuick
import qs.services
import "Inkwell.js" as I

// InkwellRing — the ring round the well: the song so far in ink, the rest as a dotted track (shaders/inkwell-ring.vert).
ShaderEffect {
    id: ring
    required property var host
    blending: true
    mesh: GridMesh { resolution: Qt.size(ring.cols - 1, 1) }
    vertexShader: Qt.resolvedUrl("../../components/shaders/inkwell-ring.vert.qsb")
    fragmentShader: Qt.resolvedUrl("../../components/shaders/inkwell-dot.frag.qsb")
    Accessible.ignored: true

    readonly property real cols: 2 * 7100
    readonly property real rad: ring.host.r
    readonly property real track: Math.max(40, Math.min(700, Math.round(ring.host.r * 4.2)))
    readonly property vector2d centre: Qt.vector2d(ring.host.cx, ring.host.cy)
    readonly property real from: I.mix(-Math.PI / 2, I.ringFrom(ring.host.hand, ring.host.vs), ring.host.cut)
    readonly property real span: I.mix(Math.PI * 2, I.SPAN, ring.host.cut)
    readonly property real fit: I.mix(1, 0.53, ring.host.cut)         // the rim is thin: the strands lie closer
    property real prog: 0
    readonly property real live: MprisService.live ? 1 : 0
    readonly property real idle: MprisService.hasPlayer ? 0 : 1
    property real flow: 0
    readonly property real time: ring.host.ink.time
    readonly property real sway: Theme.reducedMotion ? 0 : ring.host.ink.sway
    readonly property real calm: AudioService.muted ? 0.25 : 1
    property real energy: 0
    property real race: -1
    readonly property real share: Math.max(0.06, Math.min(1, ring.host.r / 135))
    readonly property real scale: Math.max(0.72, Math.min(1.4, ring.host.r / 105))
    property matrix4x4 specA
    property matrix4x4 specB
    property var _spec: []
    readonly property color inkA: Theme.prismPrimary
    readonly property color inkB: Theme.prismTertiary
    readonly property color textCol: Theme.text

    function set(p) { ring.prog = p }
    function step(dt, spec) {
        const to = ring.host.media.prog, d = to - ring.prog
        ring.prog = ring.host.media.scrubbing || Math.abs(d) < 0.004 ? to : I.approach(ring.prog, to, 12, dt)
        ring.flow = (ring.flow + dt * ring.sway / (0.15 + (ring.live ? 1 : ring.prog))) % 20000
        ring.energy = I.approach(ring.energy, I.energy(spec), 8, dt)
        if (ring.race >= 0) { ring.race += dt / 0.9; if (ring.race > 1) ring.race = -1 }
        // up at once, down slowly
        const s = []
        for (let i = 0; i < 32; i++) { const a = ring._spec[i] || 0, b = Number((spec || [])[i]) || 0; s.push(I.approach(a, b, b > a ? 26 : 8, dt)) }
        ring._spec = s
        ring.specA = Qt.matrix4x4(...I.slice16(s, 0)); ring.specB = Qt.matrix4x4(...I.slice16(s, 16))
    }
    readonly property bool busy: ring.race >= 0 || Math.abs(ring.host.media.prog - ring.prog) > 0.0005 || ring.energy > 0.01
}
