import QtQuick
import qs.services
import "ReactorGeom.js" as G

// ReactorFlow — the tendril bar's GPU layer (components/shaders/reactor-flow.frag): the particle ribbons and orbit halo,
// then the bar body with its rippling edges, droplet end, audio edge dots and the dot visualiser. It covers
// only what it draws (the dial while closed; the bar and the shelf while out) and takes window coordinates (origin). Every
// input comes from the host (ReactorContent), so the shader only re-renders when a value moves.
ShaderEffect {
    id: fx
    required property var host
    Accessible.ignored: true

    // ShaderEffect maps no arrays: 16 bins per mat4, transposed so the shader reads bin k as column k / 4, row k % 4
    function mat(spec, from) {
        const v = G.slice16(spec, from), a = new Array(16)
        for (let k = 0; k < 16; k++) a[(k % 4) * 4 + (k >> 2)] = v[k]
        return Qt.matrix4x4(a[0], a[1], a[2], a[3], a[4], a[5], a[6], a[7], a[8], a[9], a[10], a[11], a[12], a[13], a[14], a[15])
    }

    readonly property bool out: fx.host.bar > 0.004 || fx.host.reach > 0.004
    readonly property real halo: Math.ceil(fx.host.r0 * 1.7)
    readonly property real side: Math.max(fx.halo, 116)          // the ribbons' reach above and below the bar's centre line
    readonly property real grown: fx.host.shelf > 0.002 ? Math.max(0, fx.host.shelfMax * 1.08 + 76 - fx.side) : 0
    x: fx.out ? 0 : Math.max(0, Math.floor(fx.host.cx - fx.halo))
    y: Math.max(0, Math.floor(fx.host.cy - (fx.out ? fx.side + (fx.host.atTop ? 0 : fx.grown) : fx.halo)))
    width: (fx.out ? fx.host.width : Math.min(fx.host.width, Math.ceil(fx.host.cx + fx.halo))) - fx.x
    height: Math.min(fx.host.height, Math.ceil(fx.host.cy + (fx.out ? fx.side + (fx.host.atTop ? fx.grown : 0) : fx.halo))) - fx.y

    readonly property size res: Qt.size(fx.width, fx.height)
    readonly property point origin: Qt.point(fx.x, fx.y)
    readonly property real time: fx.host.clock
    readonly property real dir: fx.host.atLeft ? 1 : -1
    readonly property vector3d dial: Qt.vector3d(fx.host.cx + fx.host.leanX, fx.host.cy + fx.host.leanY, fx.host.r0)
    readonly property rect barRect: Qt.rect(fx.host.bx, fx.host.by, fx.host.bw, fx.host.bh)
    readonly property real reach: fx.host.reach
    readonly property real barLen: fx.host.bar
    readonly property real barVel: fx.host.barV
    readonly property real curl: fx.host.want ? 0 : 1
    readonly property real flowPhase: fx.host.flowPhase
    readonly property real swirlPhase: fx.host.swirlPhase
    readonly property real flowOn: fx.host.animate ? 1 : 0
    readonly property real barAlpha: Math.max(0, Math.min(1, fx.host.bar * fx.host.bw / 48))   // the first 48 px fade in with it
    readonly property vector4d audio: Qt.vector4d(fx.host.bass, 0, 0, fx.host.energy)
    readonly property vector4d mouse: Qt.vector4d(fx.host.mouseX, fx.host.mouseY, fx.host.mouseVX, fx.host.mouseVY)
    readonly property real mouseStrength: fx.host.pointerIn ? 1 : 0
    readonly property vector4d plume: Qt.vector4d(fx.host.plumeX, fx.host.plumeA, fx.host.plumeSide, 0)
    readonly property rect visRect: fx.host.visRect
    readonly property real visAlpha: fx.host.visV
    readonly property real visMode: G.visIndex(fx.host.visStyle)
    readonly property vector4d shelfBox: fx.host.shelf > 0.002
        ? Qt.vector4d(fx.host.shelfX, fx.host.shelfW, fx.host.shelfH * Math.max(0, fx.host.shelf), fx.host.atTop ? 1 : -1) : Qt.vector4d(0, 0, 0, 0)
    readonly property real playing: MprisService.playing ? 1 : 0
    readonly property matrix4x4 specA: fx.mat(fx.host.spec, 0)
    readonly property matrix4x4 specB: fx.mat(fx.host.spec, 16)
    readonly property matrix4x4 peakA: fx.mat(fx.host.peaks, 0)
    readonly property matrix4x4 peakB: fx.mat(fx.host.peaks, 16)
    readonly property color inkA: fx.host.accent
    readonly property color inkB: fx.host.accent2
    readonly property color inkHi: Theme.text
    readonly property color surface: Theme.surface
    readonly property color hairline: Theme.hairline

    fragmentShader: Qt.resolvedUrl("../../components/shaders/reactor-flow.frag.qsb")
}
