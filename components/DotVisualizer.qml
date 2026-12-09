import QtQuick
import qs.services
import "vis/DotField.js" as Field

Canvas {
    id: view
    required property string outline
    property bool aperture: false
    property point outlineOffset: Qt.point(0, 0)
    property bool fromTop: false
    property real pointerX: -1
    property real pointerY: -1
    property bool pointerInside: false
    property real intensity: 0.65
    property real edgeInset: 2
    property real maxLift: 10
    property real skipX1: -1
    property real skipX2: -1
    property real skipFade: 24
    property real sideFade: 0
    property real cascadeStartY: 0
    property real cascadeH: 0
    property bool sandbox: false
    property var levels: []
    // hosts whose own visibility follows lift/audio settling set this to true, so motion never reads that settling
    // value back (the bar dots' binding loop, audit BAR-1)
    property bool hostVisible: visible
    readonly property bool motion: hostVisible && !!Window.window && Window.window.visible && !Theme.reducedMotion
    readonly property real strength: Math.max(0, Math.min(1, intensity)) * (1 - 0.38 * Theme.bgLuma)
    readonly property var inks: {
        const colors = [Theme.prismPrimary, Theme.prismSecondary, Theme.prismTertiary]
        return Array.from({ length: 24 }, (_, i) => {
            const start = Math.floor(i / 8)
            const a = colors[start], b = colors[(start + 1) % colors.length]
            const t = (i % 8) / 8
            return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, 1)
        })
    }

    property real phase: 0
    property real cursorX: 0
    property real cursorY: 0
    property real cursorVx: 0
    property real cursorVy: 0
    property real lift: 0
    property real wakeX: 0
    property var samples: []
    property var cascadeSamples: []
    property var sandboxBounds: null
    property var sandboxPool: ({ list: [] })
    property bool sandboxMoving: false
    property bool dirty: true
    property var smoothed: []
    property bool audioMoving: false
    property bool pointerSettling: false
    property real paintAcc: 0              // music alone repaints at cava's 30 fps; the pointer keeps every frame
    readonly property real pitch: 3

    function invalidate() { dirty = true; requestPaint() }
    onOutlineChanged: invalidate()
    onOutlineOffsetChanged: invalidate()
    onWidthChanged: invalidate()
    onHeightChanged: invalidate()
    onFromTopChanged: invalidate()
    onEdgeInsetChanged: invalidate()
    onInksChanged: requestPaint()
    onStrengthChanged: requestPaint()
    onMaxLiftChanged: requestPaint()
    onSkipX1Changed: requestPaint()
    onSkipX2Changed: requestPaint()
    onSkipFadeChanged: requestPaint()
    onSideFadeChanged: requestPaint()
    onCascadeStartYChanged: invalidate()
    onCascadeHChanged: invalidate()
    onSandboxChanged: invalidate()
    onPointerXChanged: if (pointerInside) pointerSettling = true
    onPointerYChanged: if (pointerInside) pointerSettling = true
    onPointerInsideChanged: pointerSettling = true
    onMotionChanged: {
        if (!motion) {
            lift = 0; sandboxMoving = false; pointerSettling = false
            smoothed = levels.slice()
        }
        requestPaint()
    }
    onLevelsChanged: {
        if (!visible) return
        if (motion) audioMoving = true
        else {
            audioMoving = false
            smoothed = levels.slice()
            requestPaint()
        }
    }

    Accessible.ignored: true
    FrameAnimation {
        running: view.motion && (view.audioMoving || view.pointerSettling || (view.lift > 0.005 && !view.pointerInside) || view.sandboxMoving)
        onTriggered: {
            const dt = Math.min(0.05, frameTime)
            view.phase = (view.phase + dt * 1.8) % (2 * Math.PI)
            const targetY = view.pointerY >= 0 ? view.pointerY : (view.fromTop ? 0 : view.height)
            if (view.pointerInside && view.lift <= 0.005) {
                view.cursorX = view.pointerX; view.cursorY = targetY; view.wakeX = view.cursorX; view.cursorVx = 0; view.cursorVy = 0
            } else if (view.pointerInside && dt > 0.001) {
                const nx = Field.approach(view.cursorX, view.pointerX, dt, 0.05)
                const ny = Field.approach(view.cursorY, targetY, dt, 0.05)
                view.cursorVx = (nx - view.cursorX) / dt; view.cursorVy = (ny - view.cursorY) / dt
                view.cursorX = nx; view.cursorY = ny
                view.wakeX = Field.approach(view.wakeX, view.cursorX, dt, 0.13)
            } else {
                view.cursorVx *= 0.85; view.cursorVy *= 0.85
            }
            view.lift = Field.approach(view.lift, view.pointerInside ? 1 : 0, dt, view.pointerInside ? 0.035 : 0.09)
            const liftGoal = view.pointerInside ? 1 : 0
            const cursorDone = !view.pointerInside || (
                Math.abs(view.cursorX - view.pointerX) < 0.25 &&
                Math.abs(view.cursorY - targetY) < 0.25 &&
                Math.abs(view.wakeX - view.cursorX) < 0.25
            )
            if (Math.abs(view.lift - liftGoal) < 0.005 && cursorDone) {
                view.lift = liftGoal
                view.pointerSettling = false
            }
            if (view.audioMoving) {
                let moving = false
                view.smoothed = view.levels.map((target, i) => {
                    const previous = view.smoothed[i] ?? 0
                    const value = Field.approach(previous, target, dt, target < previous ? 0.14 : 0.075)
                    if (Math.abs(value - target) < 0.01) return target
                    moving = true
                    return value
                })
                view.audioMoving = moving
            }
            if (view.sandbox && view.sandboxBounds) {
                view.sandboxMoving = Field.stepSandbox(view.sandboxPool, view.sandboxBounds, view.smoothed, {
                    fromTop: view.fromTop, cascade: view.cascadeH > 0, strength: view.strength, audioMoving: view.audioMoving,
                    phase: view.phase, cursorX: view.cursorX, cursorY: view.cursorY, cursorVx: view.cursorVx, cursorVy: view.cursorVy, lift: view.lift
                }, dt)
            } else view.sandboxMoving = false
            // chameleon-45p: audio data arrives at 30 fps, so painting every 60 Hz frame for it doubled the
            // main-thread Canvas cost; pointer, lift and sandbox motion still paint every frame
            view.paintAcc += dt
            const fast = view.pointerInside || view.pointerSettling || view.sandboxMoving || (view.lift > 0.005 && view.lift < 0.995)
            if (fast || view.paintAcc >= 1 / 31) { view.paintAcc = 0; view.requestPaint() }
        }
    }

    onPaint: {
        const ctx = getContext("2d")
        ctx.reset()
        ctx.clearRect(0, 0, width, height)
        if (!outline || width <= 0 || height <= 0) return
        if (dirty) {
            Field.trace(ctx, outline, outlineOffset.x, outlineOffset.y)
            samples = Field.edgeSamples(ctx, width, height, fromTop, aperture, pitch, edgeInset)
            cascadeSamples = cascadeH > 0 ? Field.sideSamples(ctx, width, height, cascadeStartY, cascadeH, pitch, edgeInset) : []
            if (sandbox) {
                sandboxBounds = Field.buildSandbox(ctx, width, height, samples, fromTop, cascadeStartY, pitch, edgeInset)
                if (!sandboxPool || !sandboxPool.list || sandboxPool.list.length === 0)
                    sandboxPool = { list: [] }
                if (sandboxBounds) Field.stepSandbox(sandboxPool, sandboxBounds, smoothed, {
                    fromTop: fromTop, cascade: cascadeH > 0, strength: strength, audioMoving: audioMoving,
                    phase: phase, cursorX: cursorX, cursorY: cursorY, cursorVx: 0, cursorVy: 0, lift: lift
                }, 0.016)
            } else sandboxBounds = null
            dirty = false
        }

        ctx.save()
        Field.trace(ctx, outline, outlineOffset.x, outlineOffset.y)
        if (aperture) {
            ctx.fillRule = Qt.OddEvenFill
            ctx.rect(0, 0, width, height)
        }
        ctx.clip()
        const direction = fromTop ? 1 : -1
        const minX = samples.length > 0 ? samples[0].x : 0
        const maxX = samples.length > 0 ? samples[samples.length - 1].x : 0
        const baseFade = sandbox ? 0.34 : 1
        const effSideFade = sandbox ? 0 : sideFade
        const smooth = t => { const c = Math.max(0, Math.min(1, t)); return c * c * (3 - 2 * c) }
        for (const column of samples) {
            const { x, y, depth } = column
            if (skipX2 > skipX1 && x >= skipX1 && x <= skipX2) continue
            let edgeMask = 1
            if (skipX2 > skipX1 && skipFade > 0) {
                if (x < skipX1 && x > skipX1 - skipFade) edgeMask *= smooth((skipX1 - x) / skipFade)
                else if (x > skipX2 && x < skipX2 + skipFade) edgeMask *= smooth((x - skipX2) / skipFade)
            }
            if (effSideFade > 0 && maxX > minX) {
                if (x - minX < effSideFade) edgeMask *= smooth((x - minX) / effSideFade)
                if (maxX - x < effSideFade) edgeMask *= smooth((maxX - x) / effSideFade)
            }
            if (edgeMask <= 0.02) continue
            const amplitude = smoothed.length ? smoothed[Math.min(smoothed.length - 1, Math.floor(x / width * smoothed.length))] : 0
            const hotspot = lift * Field.bell(x - cursorX, 48)
            const plume = 18 * hotspot + 5 * lift * Field.bell(x - wakeX, 65)
            const extent = Math.min(depth, maxLift, (amplitude * 10 * strength + plume * Math.sqrt(strength)) * edgeMask)
            const colorBand = Math.floor((1 + Math.sin(x * 0.018 - phase)) * (inks.length - 1) / 2)
            ctx.fillStyle = inks[colorBand]
            for (let d = 0; d < extent + pitch * 0.55 && d < depth && d <= maxLift; d += pitch) {
                const alpha = Math.max(0, Math.min(1, (extent + 1 - d) / (extent + 1))) * Math.min(1, strength + 0.55 * hotspot) * edgeMask * baseFade
                ctx.globalAlpha = alpha
                ctx.fillRect(Math.round(x - 1), Math.round(y + d * direction - 1), 2, 2)
            }
        }
        if (cascadeSamples.length > 0 && smoothed.length > 0) {
            const lowAvg = smoothed.slice(0, Math.min(6, smoothed.length)).reduce((a, b) => a + b, 0) / Math.min(6, smoothed.length)
            for (const s of cascadeSamples) {
                const bin = s.side < 0 ? smoothed[0] : smoothed[Math.min(smoothed.length - 1, 2)]
                const amp = 0.55 * bin + 0.45 * lowAvg
                const env = smooth(1 - s.frac) * baseFade
                const flow = motion ? (0.62 + 0.38 * Math.sin(s.y * 0.09 - phase * 2.8)) : 1
                const flareCap = s.frac < 0.2 ? 12 : 6
                const hotspot = lift * Field.bell(s.x - cursorX, 72) * (1 - s.frac * 0.4)
                const extent = Math.min(s.depth, flareCap, (amp * 11 * strength * flow + 14 * hotspot * Math.sqrt(strength)) * smooth(1 - s.frac))
                if (extent <= 0.1) continue
                const colorBand = Math.floor((1 + Math.sin((s.x + s.y * 0.6) * 0.018 - phase)) * (inks.length - 1) / 2)
                ctx.fillStyle = inks[colorBand]
                const dir = -s.side
                for (let d = 0; d < extent + pitch * 0.5 && d < s.depth && d <= flareCap; d += pitch) {
                    const alpha = Math.max(0, Math.min(1, (extent + 1 - d) / (extent + 1))) * Math.min(1, strength + 0.55 * hotspot) * env
                    ctx.globalAlpha = alpha
                    ctx.fillRect(Math.round(s.x + d * dir - 1), Math.round(s.y - 1), 2, 2)
                }
            }
        }
        if (sandbox && sandboxPool.list.length > 0) {
            const list = sandboxPool.list
            for (let i = 0; i < list.length; i++) {
                const p = list[i], speed = Math.hypot(p.vx, p.vy)
                const band = Math.max(0, Math.min(inks.length - 1, Math.floor((p.band + phase * 3 + speed * 0.03) % inks.length)))
                ctx.fillStyle = inks[band]
                ctx.globalAlpha = Math.max(0.22, Math.min(1, (0.45 + 0.55 * strength) * (0.65 + Math.min(0.45, speed * 0.003))))
                ctx.fillRect(Math.round(p.x - 1), Math.round(p.y - 1), 2, 2)
            }
        }
        ctx.restore()
    }
}
