import QtQuick
import qs.services
import "../../components/Spring.js" as Spring

// SpringValue — one damped spring (the sandbox core/motion.js Spring: stiffness 240, damping 22, scaled by k/c).
// Steps on a FrameAnimation only while it is moving and enabled; reduced motion or a motion speed of 0 lands at once.
QtObject {
    id: s
    property real value: 0
    property real target: 0
    property real velocity: 0
    property real k: 1
    property real c: 1
    property real eps: 0.02
    property bool enabled: true
    readonly property bool moving: s.value !== s.target || s.velocity !== 0

    function set(t) {
        s.target = t
        if (Theme.reducedMotion || !(Theme.motionSpeed > 0) || !s.enabled) s.snap(t)
    }
    function snap(v) { s.value = v; s.target = v; s.velocity = 0 }

    property Connections _rmConn: Connections {
        target: Theme
        function onReducedMotionChanged() { if (Theme.reducedMotion && s.moving) s.snap(s.target) }
    }

    readonly property FrameAnimation driver: FrameAnimation {
        running: s.enabled && s.moving && !Theme.reducedMotion
        onTriggered: {
            const dt = Math.min(0.05, frameTime) / Math.max(0.1, Theme.motionSpeed)
            const r = Spring.step(s.value, s.velocity, s.target, 240 * s.k, 22 * s.c, dt)
            if (Math.abs(r.v) < s.eps && Math.abs(r.x - s.target) < s.eps) s.snap(s.target)
            else { s.value = r.x; s.velocity = r.v }
        }
    }
}
