import QtQuick
import qs.services
import qs.components

// InkOrb — the search's living C-ring (inkform-ring shader) at (cx, cy), radius orbR × orbScale. Used by InkFx effects.
// Natively mouse-reactive with zero idle frames: HoverHandler + FrameAnimation run only while hovered or easing out.
Item {
    id: orb
    property real cx: 0
    property real cy: 0
    property real orbR: 22
    property real orbScale: 1
    property real time: 0
    property var wallTex: null                     // a WallpaperTex, shared by all orbs of one layer
    property bool coveredCenter: false
    property int fixedGlyph: -1
    property bool listening: true
    property bool wheelPreview: false
    property bool interactive: true
    property real press: 0                         // the owner's press spring (see ArrivalRing)
    function splash() { ring.splash() }
    property bool pressable: true                  // false: presses go to whatever sits under the ring
    property bool useExternalPointer: false
    property vector2d extMousePos: Qt.vector2d(-999, -999)
    property vector2d extMouseVel: Qt.vector2d(0, 0)
    property real extMouseStrength: 0
    property real haloFloor: 0                     // a halo cut off at this small square shows as a grey box behind the ring

    property real _ms: 0
    property real _hoverTime: 0
    property vector2d _mp: Qt.vector2d(-999, -999)
    property vector2d _mv: Qt.vector2d(0, 0)

    x: Math.round(cx - 48); y: Math.round(cy - 48); width: 96; height: 96
    scale: orbR / 36.0 * orbScale
    visible: orbScale > 0.01
    Accessible.ignored: true
    onVisibleChanged: if (!visible) { _ms = 0; _mp = Qt.vector2d(-999, -999); _mv = Qt.vector2d(0, 0) }

    HoverHandler {
        id: hh
        enabled: orb.interactive && !orb.useExternalPointer && orb.visible && !Theme.reducedMotion
        blocking: false
        onPointChanged: if (hovered) {
            if (orb._mp.x > -500) {
                const vx = Math.max(-24, Math.min(24, point.position.x - orb._mp.x))
                const vy = Math.max(-24, Math.min(24, point.position.y - orb._mp.y))
                orb._mv = Qt.vector2d(orb._mv.x * 0.5 + vx * 0.5, orb._mv.y * 0.5 + vy * 0.5)
            }
            orb._mp = Qt.vector2d(point.position.x, point.position.y)
        }
        onHoveredChanged: { if (hovered) orb._mp = Qt.vector2d(point.position.x, point.position.y); else orb._mv = Qt.vector2d(0, 0) }
    }

    FrameAnimation {
        running: orb.interactive && !orb.useExternalPointer && orb.visible && !Theme.reducedMotion && (hh.hovered || orb._ms > 0.005 || Math.hypot(orb._mv.x, orb._mv.y) > 0.05)
        onTriggered: {
            const dt = Math.min(0.05, frameTime), target = hh.hovered ? 1.0 : 0.0
            const s = orb._ms + (target - orb._ms) * Math.min(1, dt * 10)
            orb._ms = Math.abs(target - s) < 0.004 ? target : s
            const dk = Math.pow(0.84, dt * 60), nvx = orb._mv.x * dk, nvy = orb._mv.y * dk
            orb._mv = Math.hypot(nvx, nvy) < 0.05 ? Qt.vector2d(0, 0) : Qt.vector2d(nvx, nvy)
            orb._hoverTime += dt
        }
    }

    ArrivalRing {
        id: ring
        press: orb.press
        wheelPreview: orb.wheelPreview
        pressable: orb.pressable
        coveredCenter: orb.coveredCenter
        haloFloor: orb.haloFloor
        fixedGlyph: orb.fixedGlyph
        compact: orb.orbR * orb.orbScale < 20
        listening: orb.listening
        anchors.fill: parent
        readonly property vector2d res: Qt.vector2d(width, height)
        ringCenter: Qt.vector2d(48, 48)
        ringRadius: 36.0
        sourceTime: orb.time + orb._hoverTime
        readonly property real ringAlpha: 0.95
        readonly property real mouseStrength: orb.useExternalPointer ? orb.extMouseStrength : orb._ms
        readonly property vector2d mousePos: orb.useExternalPointer ? orb.extMousePos : orb._mp
        readonly property color baseColor: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.0)
        readonly property color inkColor: Theme.text
        readonly property color primaryColor: Theme.prismPrimary
        readonly property color secondaryColor: Theme.prismSecondary
        readonly property color tertiaryColor: Theme.prismTertiary
        readonly property real hasBgTex: orb.wallTex && orb.wallTex.ready ? 1.0 : 0.0
        readonly property var bgTex: orb.wallTex
        readonly property vector2d mouseVel: orb.useExternalPointer ? orb.extMouseVel : orb._mv
    }
}
