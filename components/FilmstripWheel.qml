import QtQuick
import qs.services

// FilmstripWheel — scrolling for a horizontal snap filmstrip (WallpaperSwitcher). It owns the view's position: bind the
// ListView to highlightRangeMode: ListView.NoHighlightRange and let this centre the current card.
//   any currentIndex change (wheel, keys, clicks, ruler): the strip glides there on a critically damped spring driven
//                every frame. The spring keeps its velocity when the target moves, so a run of notches is one
//                continuous glide instead of stop-start hops (an ease restarted per notch pulses)
//   mouse wheel: one card per notch (high-resolution ticks add up, nothing is lost to rounding); a fast spin speeds up
//                (WheelSteps.accel)
//   touchpad:    pixel deltas scroll freely, then the nearest card becomes current and the strip glides it to centre
Item {
    id: scroller
    required property ListView view
    required property real cardWidth
    readonly property real pitch: cardWidth + view.spacing
    // contentX that centres card 0. Card i sits at x = i * pitch whatever the margins; originX is not used because it
    // shifts with highlightRangeMode (the old "originX - leftMargin" landed ~half a strip off and finish() then jumped)
    readonly property real startX: (cardWidth - view.width) / 2
    property bool scrolling: false                       // touchpad free scroll in progress (selection decoration hidden)
    property bool gliding: false
    readonly property bool moving: scrolling || gliding
    property bool _wheelMode: false
    property bool _internalIdx: false
    property real glideX: 0
    property real _vel: 0                                // spring velocity, px/s
    readonly property real omega: _wheelMode ? 14.5 : 20 // responsive silky flywheel for mouse wheel; crisp snap for keys/clicks
    readonly property real bend: Theme.reducedMotion ? 0 : Math.max(-0.045, Math.min(0.045, -_vel * 0.000012))
    property real _lastWheelMs: 0
    property real _wheelRate: 0                          // smoothed angular speed (angle units / ms)
    property real _lastTouchMs: 0

    function centreOf(index) { return (cardWidth - view.width) / 2 + index * pitch }
    function nearestIndex() {
        return Math.max(0, Math.min(view.count - 1, Math.round((view.contentX - startX) / pitch)))
    }
    function _clampX(x) { return Math.max(centreOf(0), Math.min(centreOf(Math.max(0, view.count - 1)), x)) }
    function _syncNearestIndex() {
        const idx = nearestIndex()
        if (view.currentIndex !== idx) { _internalIdx = true; view.currentIndex = idx; _internalIdx = false }
    }

    function cancel() {
        settle.stop()
        wheelSnap.stop()
        gliding = false
        _wheelMode = false
        _vel = 0
        scrolling = false
        _lastWheelMs = 0
        _wheelRate = 0
        _lastTouchMs = 0
    }

    function snapTo(index) {
        cancel()
        if (index >= 0) {
            if (view.currentIndex !== index) { _internalIdx = true; view.currentIndex = index; _internalIdx = false }
            if (view.width > 0) view.contentX = centreOf(index)
        }
    }

    function glideTo(index) {
        if (index < 0) return
        wheelSnap.stop()
        _wheelMode = false
        glideX = centreOf(index)
        if (Theme.reducedMotion || !visible) { view.contentX = glideX; gliding = false; _vel = 0; return }
        // skwd-wall land(): jump near far targets so Home/End/Random/Ruler glide over one viewport instead of 1000 unloaded cards
        const reach = Math.max(view.width * 1.25, pitch * 5), gap = glideX - view.contentX
        if (Math.abs(gap) > reach) view.contentX = glideX - (gap > 0 ? reach : -reach)
        gliding = true
    }

    // end a touchpad scroll: coast smoothly with release velocity before gliding the landing card to centre
    function finish() {
        if (!scrolling) return
        settle.stop()
        scrolling = false
        const savedVel = _vel
        const coast = Math.abs(savedVel) > 200 ? savedVel * 0.1 : 0
        const index = Math.max(0, Math.min(view.count - 1, Math.round((view.contentX + coast - startX) / pitch)))
        if (view.currentIndex !== index) view.currentIndex = index   // glides via onCurrentIndexChanged
        else glideTo(index)
        if (gliding && !Theme.reducedMotion) _vel = savedVel
    }

    function snapWheel() {
        if (!_wheelMode || view.count < 1) return
        const target = Math.max(0, Math.min(view.count - 1, Math.round((glideX - startX) / pitch)))
        glideX = centreOf(target)
        gliding = true
    }

    // touchpad: follow the fingers
    function scroll(pixels) {
        if (view.count < 2 || !pixels) return
        wheelSnap.stop()
        _wheelMode = false
        gliding = false
        const now = Date.now(), dt = _lastTouchMs > 0 ? Math.max(4, Math.min(80, now - _lastTouchMs)) / 1000 : 0.016
        _lastTouchMs = now
        const nextX = _clampX(view.contentX - pixels)
        _vel = _vel * 0.5 + ((nextX - view.contentX) / dt) * 0.5
        scrolling = true
        view.contentX = nextX
        _syncNearestIndex()
        settle.restart()
    }

    // mouse wheel: continuous proportional flywheel glide (no discrete notch brakes or accel cliffs), settling cleanly on a card center
    function step(angle) {
        if (view.count < 2 || !angle) return
        if (scrolling) { settle.stop(); scrolling = false }
        const now = Date.now()
        const dtMs = _lastWheelMs > 0 ? Math.min(400, now - _lastWheelMs) : 250
        _lastWheelMs = now
        const instRate = dtMs > 220 ? 0.5 : Math.min(8, Math.abs(angle) / Math.max(10, dtMs))
        _wheelRate = dtMs > 220 ? 0.5 : (_wheelRate * 0.65 + instRate * 0.35)
        const fast = Math.max(0, Math.min(1, (_wheelRate - 1.5) / 2.8))
        const mult = 1 + fast * fast * 1.8
        // an isolated slow notch moves cleanly by 1 card regardless of compositor scroll_factor; fast spins scale smoothly
        const notches = (dtMs > 200 && Math.abs(angle) >= 120 && Math.abs(angle) <= 240)
            ? (angle > 0 ? 1 : -1)
            : (angle / 120)
        const deltaPx = notches * pitch * mult
        const reversed = gliding && _wheelMode && ((glideX - view.contentX) * (-deltaPx) < -1)
        const baseX = (gliding && _wheelMode)
            ? (reversed ? view.contentX : glideX)
            : centreOf(Math.max(0, view.currentIndex))
        const wasIdle = !gliding
        _wheelMode = true
        glideX = _clampX(baseX - deltaPx)
        if (Theme.reducedMotion || !visible) {
            view.contentX = glideX; gliding = false; _vel = 0; _wheelMode = false; _syncNearestIndex(); return
        }
        const moved = glideX - view.contentX
        if (wasIdle && Math.abs(moved) > 1) _vel += moved * 1.4
        gliding = true
        wheelSnap.restart()
    }

    onVisibleChanged: if (!visible) cancel()
    Connections { target: Theme; function onReducedMotionChanged() { if (Theme.reducedMotion && scroller.gliding) { scroller.view.contentX = scroller.glideX; scroller._vel = 0; scroller.gliding = false; scroller._wheelMode = false; scroller._syncNearestIndex() } } }
    WheelHandler {
        orientation: Qt.Vertical | Qt.Horizontal
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => {
            const px = event.pixelDelta.x || event.pixelDelta.y
            const ang = event.angleDelta.y || event.angleDelta.x
            // Under QtWayland/Hyprland, physical mouse wheels report TouchPad + synthesized pixelDelta (= angle/8).
            // Route discrete/wheel-sized events (|ang| >= 120 when not already in a finger scroll) to the flywheel.
            if (px && (scroller.scrolling || Math.abs(ang) < 120)) scroller.scroll(px)
            else scroller.step(ang || px * 3)
        }
    }

    Connections {
        target: scroller.view
        function onCurrentIndexChanged() { if (!scroller.scrolling && !scroller._internalIdx) scroller.glideTo(scroller.view.currentIndex) }
        // the panel opens before its width settles: re-centre at once (no glide) when the strip is resized
        function onWidthChanged() { if (!scroller.scrolling) { scroller.gliding = false; scroller._wheelMode = false; scroller._vel = 0; scroller.view.contentX = scroller.centreOf(Math.max(0, scroller.view.currentIndex)) } }
    }

    Timer { id: settle; interval: 140; onTriggered: scroller.finish() }
    Timer { id: wheelSnap; interval: 130; onTriggered: scroller.snapWheel() }

    // critically damped spring (x'' = w^2 (target - x) - 2 w x'), stepped in <= 4 ms slices for stability; it keeps its
    // velocity when the target moves, so wheel motion blends into one continuous glide. Runs only while gliding.
    FrameAnimation {
        running: scroller.gliding && scroller.visible && !Theme.reducedMotion
        onTriggered: {
            const w = scroller.omega
            let x = scroller.view.contentX, v = scroller._vel
            let left = Math.min(0.035, Math.max(0.004, frameTime))
            while (left > 0) {
                const h = Math.min(0.004, left)
                v += (w * w * (scroller.glideX - x) - 2 * w * v) * h
                x += v * h
                left -= h
            }
            if (Math.abs(scroller.glideX - x) < 0.4 && Math.abs(v) < 6) {
                scroller.view.contentX = scroller.glideX; scroller._vel = 0; scroller.gliding = false; scroller._wheelMode = false
                scroller._syncNearestIndex(); return
            }
            scroller.view.contentX = x
            scroller._vel = v
            scroller._syncNearestIndex()
        }
    }
}
