import QtQuick
import qs.services

// InkOrb — the search's living C-ring (inkform-ring shader) at (cx, cy), radius orbR × orbScale. Used by InkFx effects.
ShaderEffect {
    id: orb
    property real cx: 0
    property real cy: 0
    property real orbR: 22
    property real orbScale: 1
    property real time: 0
    property var wallTex: null                     // a WallpaperTex, shared by all orbs of one layer

    x: Math.round(cx - 48); y: Math.round(cy - 48); width: 96; height: 96
    scale: orbR / 36.0 * orbScale
    visible: orbScale > 0.01
    fragmentShader: Qt.resolvedUrl("../../components/shaders/inkform-ring.frag.qsb")
    readonly property vector2d res: Qt.vector2d(width, height)
    readonly property vector2d ringCenter: Qt.vector2d(48, 48)
    readonly property real ringRadius: 36.0
    readonly property real ringAlpha: 0.95
    readonly property real mouseStrength: 0
    readonly property vector2d mousePos: Qt.vector2d(-999, -999)
    readonly property color baseColor: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.0)
    readonly property color inkColor: Theme.text
    readonly property color primaryColor: Theme.prismPrimary
    readonly property color secondaryColor: Theme.prismSecondary
    readonly property color tertiaryColor: Theme.prismTertiary
    readonly property real hasBgTex: wallTex && wallTex.ready ? 1.0 : 0.0
    readonly property var bgTex: wallTex
}
