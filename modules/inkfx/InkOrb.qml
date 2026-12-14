import QtQuick
import qs.services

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
    property bool interactive: true
    property bool useExternalPointer: false
    property vector2d extMousePos: Qt.vector2d(-999, -999)
    property real extMouseStrength: 0

    property real _ms: 0
    property real _hoverTime: 0
    property vector2d _mp: Qt.vector2d(-999, -999)

    x: Math.round(cx - 48); y: Math.round(cy - 48); width: 96; height: 96
    scale: orbR / 36.0 * orbScale
    visible: orbScale > 0.01
    Accessible.ignored: true
    onVisibleChanged: if (!visible) { _ms = 0; _mp = Qt.vector2d(-999, -999) }

    HoverHandler {
        id: hh
        enabled: orb.interactive && !orb.useExternalPointer && orb.visible && !Theme.reducedMotion
        blocking: false
        onPointChanged: if (hovered) orb._mp = Qt.vector2d(point.position.x, point.position.y)
        onHoveredChanged: if (hovered) orb._mp = Qt.vector2d(point.position.x, point.position.y)
    }

    FrameAnimation {
        running: orb.interactive && !orb.useExternalPointer && orb.visible && !Theme.reducedMotion && (hh.hovered || orb._ms > 0.005)
        onTriggered: {
            const dt = Math.min(0.05, frameTime), target = hh.hovered ? 1.0 : 0.0
            const s = orb._ms + (target - orb._ms) * Math.min(1, dt * 10)
            orb._ms = Math.abs(target - s) < 0.004 ? target : s
            orb._hoverTime += dt
        }
    }

    ShaderEffect {
        anchors.fill: parent
        fragmentShader: Qt.resolvedUrl("../../components/shaders/inkform-ring.frag.qsb")
        readonly property vector2d res: Qt.vector2d(width, height)
        readonly property vector2d ringCenter: Qt.vector2d(48, 48)
        readonly property real ringRadius: 36.0
        readonly property real time: orb.time + orb._hoverTime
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
    }
}
