import QtQuick
import qs.services

// NewsEdge — "Talking edge": the edge of the bar that the voice shakes (shaders/news-edge.frag). `edge` is where that edge lies in
// this item, from the bar's side. along: it runs out along the bar on both sides and fades, else it is the floor of the pop-up.
ShaderEffect {
    id: root
    property real edge: 4
    property real from: 0
    property real to: width / 2
    property bool along: false
    property real high: 7.5
    property real open: 1
    property bool upturned: false
    property color skin: "transparent"
    property color stroke: Theme.rimLine
    function rgba(c) { return Qt.vector4d(c.r, c.g, c.b, c.a) }
    function past(first) {
        if (!visible || !NewsVoice.now) return Qt.matrix4x4(0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0)
        const v = [0, 1, 2, 3].map(i => [0, 2, 4, 6].map(k => NewsVoice.level(k, (first + i) * 0.7 / 15)))
        return Qt.matrix4x4(v[0][0], v[1][0], v[2][0], v[3][0], v[0][1], v[1][1], v[2][1], v[3][1], v[0][2], v[1][2], v[2][2], v[3][2], v[0][3], v[1][3], v[2][3], v[3][3])
    }
    blending: true
    Accessible.ignored: true
    property real flip: upturned ? 1 : 0
    property vector2d box: Qt.vector2d(width, height)
    property vector4d mood: Qt.vector4d(NewsVoice.loud, visible ? NewsVoice.time : 0, open, high)
    property vector4d span: Qt.vector4d(edge, from, to, along ? 1 : 0)
    property vector4d glass: rgba(skin)
    property vector4d line: rgba(stroke)
    property vector4d inkA: rgba(Theme.prismPrimary)
    property vector4d inkB: rgba(Theme.prismSecondary)
    property matrix4x4 past0: past(0)
    property matrix4x4 past1: past(4)
    property matrix4x4 past2: past(8)
    property matrix4x4 past3: past(12)
    fragmentShader: Qt.resolvedUrl("../../components/shaders/news-edge.frag.qsb")
}
