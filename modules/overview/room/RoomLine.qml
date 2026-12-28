pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components
import "RoomMath.js" as RM

// RoomLine — the music in the dark room: one thin line lengthways under the windows, with a slower echo and a faint
// reflection (components/shaders/overview-line). The bass lifts its middle, the high notes ripple towards the ends. When
// the music stops it goes flat and fades, and then nothing runs. Drawn with the music's own levels, 30 a second.
ShaderEffect {
    id: line
    required property var ov                    // RoomOverview
    readonly property bool wanted: ov.running && ov.open && ov.ink && !BatteryWatch.discharging
    readonly property bool playing: ears.amount > 0.02
    property var levels: new Array(24).fill(0)          // twelve now, twelve of the echo
    property real time: 0

    // between the front workspace's name and the words at the foot
    readonly property real under: ov.height * 0.75 + (RM.places(ov.wsList.length, ov.frontIdx, ov.width, ov.height)[ov.frontIdx] || { y: 0 }).y / 2 + 48
    readonly property real base: Math.min(ov.hole.y1 - 62, Math.max(ov.height * 0.914, under + 32))
    readonly property real reach: RM.clamp(base - under, 8, 32)
    x: ov.hole.x0 + 24; width: Math.max(1, ov.hole.x1 - ov.hole.x0 - 48)
    y: Math.round(base) - height / 2; height: 120
    z: -99990
    Accessible.ignored: true

    property real shown: wanted && playing ? 1 : 0
    Behavior on shown { NumberAnimation { duration: Theme.animMs(line.playing ? 600 : 1200); easing.type: Easing.InOutQuad } }
    opacity: shown * RM.clamp(1 - 2.4 * ov.motion.n, 0, 1) * (ov.searching ? 0.4 : 1)
    visible: opacity > 0.003

    readonly property vector2d size: Qt.vector2d(width, height)
    readonly property vector2d from: Qt.vector2d(x, y)
    readonly property vector2d box: Qt.vector2d(ov.width, ov.height)
    readonly property var opening: ov.opening
    readonly property color tone: Theme.text
    function four(i) { return Qt.vector4d(levels[i], levels[i + 1], levels[i + 2], levels[i + 3]) }
    readonly property vector4d a0: four(0)
    readonly property vector4d a1: four(4)
    readonly property vector4d a2: four(8)
    readonly property vector4d b0: four(12)
    readonly property vector4d b1: four(16)
    readonly property vector4d b2: four(20)
    fragmentShader: Qt.resolvedUrl("../../../components/shaders/overview-line.frag.qsb")

    MusicBands { id: ears; wanted: line.wanted; output: line.ov.outputName }
    InkClock { live: line.wanted && (line.playing || line.shown > 0); fast: false; onTick: dt => line.step(dt) }
    // quick up, slow down, and the echo slower still: it breathes, it never jumps
    function step(dt) {
        const now = ears.bands, next = levels.slice(), up = 1 - Math.exp(-12 * dt), down = 1 - Math.exp(-3.2 * dt), late = 1 - Math.exp(-2.2 * dt)
        for (let i = 0; i < 12; i++) {
            const to = now && playing ? RM.clamp(Number(now[i]) || 0, 0, 1) : 0
            next[i] += (to - next[i]) * (to > next[i] ? up : down)
            next[i + 12] += (next[i] - next[i + 12]) * late
        }
        levels = next
        time = (time + dt) % 6283
    }
}
