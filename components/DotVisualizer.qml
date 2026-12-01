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
    property bool pointerInside: false
    property real intensity: 0.65
    property real edgeInset: 2
    property real maxLift: 10
    property var levels: []
    readonly property bool motion: visible && !Theme.reducedMotion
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
    property real lift: 0
    property real wakeX: 0
    property var samples: []
    property bool dirty: true
    property var smoothed: []
    property bool audioMoving: false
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
    onMotionChanged: {
        if (!motion) {
            lift = 0
            smoothed = levels.slice()
        }
        requestPaint()
    }
    onLevelsChanged: {
        if (motion) audioMoving = true
        else {
            audioMoving = false
            smoothed = levels.slice()
            requestPaint()
        }
    }

    Accessible.ignored: true
    FrameAnimation {
        running: view.motion && (view.audioMoving || view.pointerInside || view.lift > 0.005)
        onTriggered: {
            const dt = Math.min(0.05, frameTime)
            view.phase = (view.phase + dt * 1.8) % (2 * Math.PI)
            if (view.pointerInside && view.lift <= 0.005) {
                view.cursorX = view.pointerX
                view.wakeX = view.cursorX
            }
            if (view.pointerInside) {
                view.cursorX = Field.approach(view.cursorX, view.pointerX, dt, 0.05)
                view.wakeX = Field.approach(view.wakeX, view.cursorX, dt, 0.13)
            }
            view.lift = Field.approach(view.lift, view.pointerInside ? 1 : 0, dt, view.pointerInside ? 0.035 : 0.09)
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
            view.requestPaint()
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
        for (const column of samples) {
            const { x, y, depth } = column
            const amplitude = smoothed.length ? smoothed[Math.min(smoothed.length - 1, Math.floor(x / width * smoothed.length))] : 0
            const hotspot = lift * Field.bell(x - cursorX, 48)
            const plume = 18 * hotspot + 5 * lift * Field.bell(x - wakeX, 65)
            const extent = Math.min(depth, maxLift, amplitude * 10 * strength + plume * Math.sqrt(strength))
            const colorBand = Math.floor((1 + Math.sin(x * 0.018 - phase)) * (inks.length - 1) / 2)
            ctx.fillStyle = inks[colorBand]
            for (let d = 0; d < extent + pitch * 0.55 && d < depth && d <= maxLift; d += pitch) {
                const alpha = Math.max(0, Math.min(1, (extent + 1 - d) / (extent + 1)))
                              * Math.min(1, strength + 0.55 * hotspot)
                ctx.globalAlpha = alpha
                ctx.fillRect(Math.round(x - 1), Math.round(y + d * direction - 1), 2, 2)
            }
        }
        ctx.restore()
    }
}
