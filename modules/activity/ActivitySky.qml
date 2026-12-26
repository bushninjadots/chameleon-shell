import QtQuick
import qs.services

// ActivitySky — what the lightning and storm shaders of ActivityVisual read: the twelve bands, the clock and the inks.
ShaderEffect {
    required property var heard          // MusicBands
    property real time: 0
    property real sinceBeat: 9
    function rgba(c) { return Qt.vector4d(c.r, c.g, c.b, 1) }
    function slot(at) {
        const b = visible ? heard.bands : null, v = i => Math.pow((b && b[at + i]) || 0, 1.5)
        return Qt.vector4d(v(0), v(1), v(2), v(3))
    }
    anchors.fill: parent
    blending: true
    property vector2d box: Qt.vector2d(width, height)
    property vector4d mood: Qt.vector4d(heard.amount, time, sinceBeat, Theme.isLight ? 1 : 0)
    property vector4d inkA: rgba(Theme.prismPrimary)
    property vector4d inkB: rgba(Theme.prismSecondary)
    property vector4d inkC: rgba(Theme.prismTertiary)
    property vector4d core: rgba(Theme.text)
    property vector4d bandsA: slot(0)
    property vector4d bandsB: slot(4)
    property vector4d bandsC: slot(8)
}
