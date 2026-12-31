import QtQuick
import qs.services

// SoftShadow — the shadow of a panel, in one of the looks of services/shadow/ShadowLook.js. Give it the panel's place in its
// parent; it takes the room it needs around it, and leaves the panel itself out, so see-through panels stay clear.
ShaderEffect {
    id: root
    property var spec: null              // ShadowLook.resolve()
    property rect of                     // the panel
    property real radius: 0
    property real chamfer: 0
    property vector2d slant: Qt.vector2d(0, 0)   // how far its left and right sides lean in towards the bottom
    readonly property real room: spec ? Math.max(spec.range * 0.7, spec.near > 0 ? 18 : 0) + Math.max(Math.abs(spec.x), Math.abs(spec.y)) + 2 + 52 * parting : 0
    x: of.x - room; y: of.y - room
    width: of.width + 2 * room; height: of.height + 2 * room
    visible: spec !== null && of.width > 0 && of.height > 0 && GraphicsInfo.api !== GraphicsInfo.Software

    readonly property vector2d size: Qt.vector2d(width, height)
    readonly property vector4d panel: Qt.vector4d(room, room, of.width, of.height)
    readonly property vector4d fall: {
        const k = spec ? spec.scale : 1, w = of.width * k, h = of.height * k
        return Qt.vector4d(room + (of.width - w) / 2 + (spec ? spec.x : 0), room + (of.height - h) / 2 + (spec ? spec.y : 0), w, h)
    }
    property color tone: spec ? Qt.rgba(spec.colour.r, spec.colour.g, spec.colour.b, spec.alpha) : "transparent"
    readonly property vector4d colour: Qt.vector4d(tone.r, tone.g, tone.b, tone.a)
    readonly property real range: spec ? spec.range : 0
    readonly property real hug: spec ? spec.near : 0
    // shadows that part around the mouse (services/ShadowLight.qml): seat is the place of this item's parent in the global layout
    property real parting: 0
    property point seat: Qt.point(0, 0)
    readonly property vector2d at: Qt.vector2d(seat.x + x, seat.y + y)
    property real drift: parting > 0 ? ShadowLight.drift : 0
    property matrix4x4 holesA: parting > 0 ? ShadowLight.holesA : Qt.matrix4x4()
    property matrix4x4 holesB: parting > 0 ? ShadowLight.holesB : Qt.matrix4x4()
    // other pieces it must not show through, up to four: a column each, x, y, width and height in this item (PanelShadows.qml)
    property matrix4x4 keep: Qt.matrix4x4(0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0)
    property vector4d keepRound: Qt.vector4d(0, 0, 0, 0)
    fragmentShader: Qt.resolvedUrl("shaders/soft-shadow.frag.qsb")
    Accessible.ignored: true
}
