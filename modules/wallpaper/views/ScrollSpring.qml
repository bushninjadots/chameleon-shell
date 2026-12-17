import QtQuick
import qs.services

// ScrollSpring — zero-idle critically-damped momentum spring for silky 60fps wallpaper scrolling.
Item {
    id: root
    property real pos: 0
    property real target: 0
    property real velocity: 0
    property bool active: false
    property bool dragging: false
    property bool clamped: false
    property real minPos: 0
    property real maxPos: 0
    property bool snapToInt: true
    readonly property bool moving: active || dragging

    signal positionChanged(real pos)
    signal settled(int index)

    function bound(v) {
        return clamped ? Math.max(minPos, Math.min(maxPos, v)) : v
    }

    function snap(v) {
        const b = bound(v)
        active = false
        snapTimer.stop()
        velocity = 0
        pos = b
        target = b
        positionChanged(b)
    }

    function aim(nextTarget, instant) {
        const b = bound(nextTarget)
        snapTimer.stop()
        if (instant || Theme.reducedMotion) {
            snap(b)
            settled(Math.round(b))
            return
        }
        target = b
        active = true
    }

    function wheel(pixelDelta, angleDelta, sensitivity) {
        const s = sensitivity || 1.0
        const px = Number(pixelDelta) || 0
        const ang = Number(angleDelta) || 0
        // QtWayland/Hyprland sends a physical mouse wheel as angleDelta ±120 plus a synthesized
        // pixelDelta of angle/8 (15 px). Treating that as a finger drag moved 0.14 card per notch
        // and rounded back to the same card, so scrolling felt dead. One full notch = one card;
        // touchpad and high-resolution wheels keep their continuous pixel/angle delta.
        let delta
        if (Math.abs(ang) >= 120) delta = -Math.round(ang / 120) * s
        else if (px !== 0) delta = (-px / 110.0) * s
        else delta = (-ang / 120.0) * s
        if (delta === 0) return
        if (Theme.reducedMotion) {
            snap(pos + (snapToInt ? Math.round(delta) : delta))
            settled(Math.round(pos))
            return
        }
        target = bound(target + delta)
        velocity = Math.max(-28, Math.min(28, velocity + delta * 9.0))
        active = true
        if (snapToInt) snapTimer.restart()
    }

    function dragStart() {
        snapTimer.stop()
        active = false
        dragging = true
        velocity = 0
    }

    function dragDelta(deltaCards, dt) {
        const next = bound(pos + deltaCards)
        const d = next - pos
        pos = next
        target = next
        if (dt > 0.001) {
            const inst = d / Math.min(0.05, dt)
            velocity = velocity * 0.55 + Math.max(-32, Math.min(32, inst)) * 0.45
        }
        positionChanged(pos)
    }

    function dragEnd() {
        dragging = false
        const proj = pos + Math.max(-9, Math.min(9, velocity * 0.14))
        aim(snapToInt ? Math.round(proj) : proj, false)
    }

    Timer {
        id: snapTimer
        interval: 130
        onTriggered: if (root.snapToInt && !root.dragging) root.aim(Math.round(root.target), false)
    }

    FrameAnimation {
        running: root.active && !root.dragging && !Theme.reducedMotion
        onTriggered: {
            const dt = Math.min(0.04, Math.max(0.001, frameTime))
            const diff = root.target - root.pos
            const k = 210.0
            const damp = 27.5
            const acc = diff * k - root.velocity * damp
            root.velocity += acc * dt
            const next = root.bound(root.pos + root.velocity * dt)
            root.pos = next
            root.positionChanged(next)
            if (Math.abs(root.target - next) < 0.002 && Math.abs(root.velocity) < 0.025) {
                root.pos = root.bound(root.target)
                root.velocity = 0
                root.active = false
                root.positionChanged(root.pos)
                root.settled(Math.round(root.pos))
            }
        }
    }
}
