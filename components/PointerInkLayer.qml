pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import "PointerInkLogic.js" as L

// PointerInkLayer — the pointer's ink wake over a bar or panel: mount it as an overlay (anchors.fill, high z). A
// non-blocking HoverHandler watches the pointer (it never takes clicks, drags or keys); every few px of travel sheds a
// handful of PointerInkLogic grains, drawn on one Canvas. layout.pointerInk picks "off" | "subtle" | "lively"
// (intensityOverride wins). pointerPos / pointerStrength keep easing even when the mode is off, for hosts that part a
// SilkField around the cursor. Zero idle cost: the FrameAnimation runs only while grains live or the strength eases, the
// Canvas shows only while it holds grains. burst(x, y, n) / burstAt(item, n) puff a click micro-burst.
Item {
    id: root
    property bool active: true
    property bool barMode: false
    property bool vertical: false
    property string intensityOverride: ""
    readonly property string mode: intensityOverride || (ContextProfile.pointerInkOverride !== "" ? ContextProfile.pointerInkOverride : ((ShellState.layout || {}).pointerInk || "subtle"))
    readonly property bool enabledMode: mode !== "off" && !Theme.reducedMotion
    readonly property bool live: active && visible && !!Window.window && Window.window.visible
    readonly property bool particlesOn: live && enabledMode
    readonly property bool hovered: hh.hovered
    readonly property vector2d pointerPos: hh.hovered ? Qt.vector2d(hh.point.position.x, hh.point.position.y) : _lastPos
    property vector2d pointerVel: Qt.vector2d(0, 0)
    property real pointerStrength: 0
    readonly property bool running: _count > 0
    readonly property int count: _count
    property alias clock: clock
    property alias canvas: canvas

    property int _count: 0
    property var _ps: []
    property int _seed: 1
    property vector2d _lastPos: Qt.vector2d(-999, -999)
    property vector2d _lastSpawn: Qt.vector2d(-999, -999)
    property double _lastT: 0
    property double _lastPtrT: 0
    readonly property real _k: Theme.animMs(1000) / 1000       // lives follow the motion speed; 0 = reduced motion
    function _rampOf(c) {
        const pre = "rgba(" + Math.round(c.r * 255) + "," + Math.round(c.g * 255) + "," + Math.round(c.b * 255) + ","
        const out = []
        for (let i = 0; i <= 100; i++) out.push(pre + (i / 100) + ")")
        return out
    }
    readonly property var _ramp: _rampOf(Theme.text)            // built once per theme
    readonly property var _prismRamp: _rampOf(Theme.prismPrimary)
    Accessible.ignored: true

    function _add(fresh) {
        if (!fresh.length) return
        _ps = L.merge(_ps, fresh, L.capFor(mode))
        _count = _ps.length
    }
    function clear() { _ps = []; _count = 0; canvas.requestPaint() }
    function burst(x, y, n) { if (particlesOn) _add(L.spawnBurst(x, y, n === undefined ? 14 : n, _seed++, _k)) }
    function burstAt(item, n) {
        if (!item || !particlesOn) return
        const p = item.mapToItem(root, item.width / 2, item.height / 2)
        burst(p.x, p.y, n)
    }
    // pointer travel: a wake every gap px (the first point after entering only seeds the start: no jump from afar)
    function _moved() {
        if (!hh.hovered) return
        const p = hh.point.position, now = Date.now()
        if (_lastPos.x > -500 && _lastPtrT > 0) {
            const kDt = 0.016 / Math.max(0.008, (now - _lastPtrT) / 1000)
            const vx = Math.max(-28, Math.min(28, (p.x - _lastPos.x) * kDt))
            const vy = Math.max(-28, Math.min(28, (p.y - _lastPos.y) * kDt))
            pointerVel = Qt.vector2d(pointerVel.x * 0.55 + vx * 0.45, pointerVel.y * 0.55 + vy * 0.45)
        }
        _lastPos = Qt.vector2d(p.x, p.y)
        _lastPtrT = now
        if (!particlesOn) return
        const dx = p.x - _lastSpawn.x, dy = p.y - _lastSpawn.y
        if (Math.hypot(dx, dy) < (barMode ? 10 : (mode === "lively" ? 6 : 9))) return
        const dt = Math.max(0.008, (now - _lastT) / 1000)
        _add(L.spawnWake(p.x, p.y, dx / dt, dy / dt, { mode: mode, barMode: barMode, vertical: vertical }, _seed++, _k))
        _lastSpawn = Qt.vector2d(p.x, p.y)
        _lastT = now
    }
    onParticlesOnChanged: if (!particlesOn) clear()
    onLiveChanged: if (!live) { clear(); pointerStrength = 0; pointerVel = Qt.vector2d(0, 0) }

    HoverHandler {
        id: hh
        enabled: root.live && !Theme.reducedMotion
        blocking: false
        onHoveredChanged: if (hovered) {
            root._lastSpawn = Qt.vector2d(point.position.x, point.position.y)
            root._lastPos = root._lastSpawn
            root._lastT = Date.now()
            root._lastPtrT = root._lastT
        }
        onPointChanged: root._moved()
    }

    FrameAnimation {
        id: clock
        running: root.live && (root._count > 0 || (hh.hovered && root.pointerStrength < 0.995) || (!hh.hovered && root.pointerStrength > 0.005) || Math.hypot(root.pointerVel.x, root.pointerVel.y) > 0.08)
        onTriggered: {
            const dt = Math.min(0.05, frameTime), target = hh.hovered ? 1 : 0
            const s = root.pointerStrength + (target - root.pointerStrength) * Math.min(1, dt * 8)
            root.pointerStrength = Math.abs(target - s) < 0.004 ? target : s
            const dk = Math.pow(0.82, dt * 60)
            const nvx = root.pointerVel.x * dk, nvy = root.pointerVel.y * dk
            root.pointerVel = Math.hypot(nvx, nvy) < 0.08 ? Qt.vector2d(0, 0) : Qt.vector2d(nvx, nvy)
            if (root._count > 0 || canvas.stale) {
                L.step(root._ps, dt)
                root._count = root._ps.length
                canvas.requestPaint()   // the last one clears the canvas
            }
        }
    }

    Canvas {
        id: canvas
        property bool stale: false     // grains still drawn on it: shown until a paint clears them
        anchors.fill: parent
        visible: root.running || stale
        renderTarget: Canvas.FramebufferObject
        renderStrategy: Canvas.Cooperative
        onPaint: {
            const c = getContext("2d")
            if (!c) return
            c.clearRect(0, 0, width, height)
            L.paint(c, root._ps, root._ramp, root._prismRamp)
            stale = root._ps.length > 0
        }
    }
}
