import QtQuick
import qs.services

// NewsGlow — what the lights of the news pop-up read (shaders/news-light.glsl): the voice in eight bands, the clock and the inks.
ShaderEffect {
    property real open: 1
    property bool upturned: false
    function rgba(c) { return Qt.vector4d(c.r, c.g, c.b, c.a) }
    blending: true
    Accessible.ignored: true
    property real flip: upturned ? 1 : 0
    property vector2d box: Qt.vector2d(width, height)
    property vector4d mood: Qt.vector4d(visible ? NewsVoice.loud : 0, visible ? NewsVoice.time : 0, open, Theme.isLight ? 1 : 0)
    property vector4d more: Qt.vector4d(width / 2, 0, 0, 0)
    property vector4d bandsA: visible ? Qt.vector4d(NewsVoice.level(0), NewsVoice.level(1), NewsVoice.level(2), NewsVoice.level(3)) : Qt.vector4d(0, 0, 0, 0)
    property vector4d bandsB: visible ? Qt.vector4d(NewsVoice.level(4), NewsVoice.level(5), NewsVoice.level(6), NewsVoice.level(7)) : Qt.vector4d(0, 0, 0, 0)
    property vector4d inkA: rgba(Theme.prismPrimary)
    property vector4d inkB: rgba(Theme.prismSecondary)
    property vector4d glass: rgba(Theme.base)
}
