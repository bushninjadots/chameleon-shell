import QtQuick
import qs.services
import "Inkwell.js" as I

// InkwellTurnInk — what the shaders of InkwellTurn read: the picture that goes, the one that comes, and how far along they are.
ShaderEffect {
    id: ink
    required property var host
    anchors.fill: parent
    blending: true
    Accessible.ignored: true
    property vector2d offset
    property real block: 0
    property real first: 0
    property real grain: 1
    readonly property var was: ink.host.song ? ink.host.host.face.texture : ink.host.kind === "open" ? ink.host.restTexture : ink.host.openTexture
    readonly property var next: ink.host.song ? (ink.host.host.face === ink.host.host.art ? ink.host.host.spare : ink.host.host.face).texture : ink.host.kind === "open" ? ink.host.openTexture : ink.host.restTexture
    readonly property vector4d win: Qt.vector4d(ink.host.t.win[0], ink.host.t.win[1], ink.host.t.win[2], ink.host.t.win[3])
    readonly property vector2d res: Qt.vector2d(ink.host.width, ink.host.height)
    readonly property vector2d origin: ink.host.origin
    readonly property real far: ink.host.far
    readonly property real q: ink.host.q
    readonly property real amp: ink.host.song ? ink.host.cr * 0.2 : ink.host.t.amp
    readonly property real spin: ink.host.t.spin
    readonly property real time: ink.host.time
    readonly property real disc: ink.host.song ? 1 : 0
    readonly property real eye: I.smooth(0.24, 0.40, ink.host.q) * (1 - I.smooth(0.58, 0.70, ink.host.q))
    readonly property real lit: Theme.base.hslLightness > 0.5 ? 0 : 1
}
