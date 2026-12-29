import QtQuick

// SkullPart — one shader of the Skull look (SkullLook), with what all of them read (components/shaders/visuals-skull.glsl).
VisualsPass {
    required property var look                   // SkullLook
    before: null
    readonly property var s: look.now
    readonly property var m: look.place
    property color ground: look.ground
    property color bone: look.bone
    property color light: look.light
    property vector4d sight: Qt.vector4d(m.broad, m.high, m.middle, m.high / Math.max(1, look.dots))
    property vector4d rings: Qt.vector4d(-s.x * 22, m.ringY - s.y * 16, m.ring, look.stage.calm ? 0.45 : 1)
    property vector4d finger: Qt.vector4d(s.seen < 90 ? s.px : s.x * 420, s.seen < 90 ? s.py : s.y * 420 - 60, s.seen < 7 ? 1 : 0, s.level)
    property vector4d shock: Qt.vector4d(s.waveX, s.waveY, s.wave, s.scream)
    property vector4d pastA: Qt.vector4d(s.past[0], s.past[1], s.past[2], s.past[3])
    property vector4d pastB: Qt.vector4d(s.past[4], s.past[5], s.past[6], s.past[7])
    property vector4d turn: Qt.vector4d(0, 0, 0, 0)
    property vector4d at: Qt.vector4d(0, 0, 1, 1)
    property vector4d pivot: Qt.vector4d(0, 0, 0, 0)
    property vector4d eyes: Qt.vector4d(0, 0, 0, 0)
    property vector4d lamp: Qt.vector4d(0, 0, 1, 0)
    property vector4d cord: Qt.vector4d(0, 0, 0, 0)
    property vector4d pluck: Qt.vector4d(s.pluck[0], s.pluck[1], s.pluck[2], s.pluck[3])
    property vector4d play: Qt.vector4d(0, 0.1, 0.9, 0)
}
