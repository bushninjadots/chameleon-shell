pragma ComponentBehavior: Bound
import QtQuick
import qs.services

// PenStroke — static drawn pen strokes for the handwritten Notes treatment. Geometry is deterministic and bounded;
// no hand-written font is introduced, so readable copy can stay in JetBrains Mono and remain selectable.
Canvas {
    id: stroke
    property string variant: "underline"   // underline · swash · scribble · check · circle
    property color ink: Theme.text
    property real weight: 1.4
    property int seed: 0

    Accessible.ignored: true
    antialiasing: true
    onInkChanged: requestPaint()
    onVariantChanged: requestPaint()
    onWeightChanged: requestPaint()
    onSeedChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onVisibleChanged: if (visible) requestPaint()

    onPaint: {
        const ctx = getContext("2d")
        const w = Math.max(1, width), h = Math.max(1, height)
        ctx.clearRect(0, 0, w, h)
        if (w <= 1 || h <= 1) return
        ctx.save()
        ctx.strokeStyle = ink
        ctx.lineCap = "round"
        ctx.lineJoin = "round"
        const wobble = ((seed % 5) - 2) * 0.025

        if (variant === "check") {
            ctx.lineWidth = Math.max(1.2, weight)
            ctx.beginPath()
            ctx.moveTo(w * 0.16, h * 0.54)
            ctx.quadraticCurveTo(w * 0.3, h * (0.62 + wobble), w * 0.43, h * 0.86)
            ctx.quadraticCurveTo(w * 0.62, h * 0.4, w * 0.9, h * 0.12)
            ctx.stroke()
            ctx.lineWidth = Math.max(0.8, weight * 0.55)
            ctx.beginPath()
            ctx.moveTo(w * 0.2, h * 0.58)
            ctx.quadraticCurveTo(w * 0.38, h * 0.66, w * 0.48, h * 0.8)
            ctx.stroke()
        } else if (variant === "circle") {
            const cx = w * 0.5, cy = h * 0.5, rx = w * 0.37, ry = h * 0.34, k = 0.5523
            ctx.lineWidth = Math.max(1, weight * 0.85)
            ctx.beginPath()
            ctx.moveTo(cx + rx, cy)
            ctx.bezierCurveTo(cx + rx, cy + ry * k, cx + rx * k, cy + ry, cx, cy + ry)
            ctx.bezierCurveTo(cx - rx * k, cy + ry, cx - rx, cy + ry * k, cx - rx, cy)
            ctx.bezierCurveTo(cx - rx, cy - ry * k, cx - rx * k, cy - ry, cx, cy - ry)
            ctx.bezierCurveTo(cx + rx * k, cy - ry, cx + rx, cy - ry * k, cx + rx, cy)
            ctx.stroke()
            ctx.beginPath()
            ctx.moveTo(cx - rx * 0.62, cy - ry * 0.6)
            ctx.quadraticCurveTo(cx, cy - ry * 1.2, cx + rx * 0.62, cy - ry * 0.66)
            ctx.stroke()
        } else if (variant === "scribble") {
            // Cursive-like loops: a drawn character swash, not a font glyph.
            const loops = Math.max(3, Math.round(w / 15))
            ctx.lineWidth = Math.max(1.2, weight)
            ctx.beginPath()
            ctx.moveTo(w * 0.04, h * 0.64)
            for (let i = 0; i < loops; i++) {
                const x0 = w * (0.04 + (i / loops) * 0.92)
                const x1 = w * (0.04 + ((i + 1) / loops) * 0.92)
                const xm = (x0 + x1) / 2
                const lift = i % 2 === 0 ? 0.16 : 0.78
                ctx.bezierCurveTo(x0 + (x1 - x0) * 0.22, h * lift, xm, h * (0.86 + wobble), xm, h * 0.5)
                ctx.bezierCurveTo(xm + (x1 - x0) * 0.18, h * 0.18, x1 - (x1 - x0) * 0.2, h * (0.36 + wobble), x1, h * 0.6)
            }
            ctx.stroke()
            ctx.globalAlpha = 0.45
            ctx.lineWidth = Math.max(0.8, weight * 0.6)
            ctx.beginPath()
            ctx.moveTo(w * 0.02, h * 0.72)
            ctx.quadraticCurveTo(w * 0.48, h * (0.8 + wobble), w * 0.98, h * 0.68)
            ctx.stroke()
        } else if (variant === "swash") {
            ctx.lineWidth = Math.max(1.1, weight)
            ctx.beginPath()
            ctx.moveTo(w * 0.05, h * 0.72)
            ctx.bezierCurveTo(w * 0.26, h * 0.12, w * 0.66, h * 0.08, w * 0.95, h * 0.34)
            ctx.bezierCurveTo(w * 0.72, h * 0.52, w * 0.34, h * 0.78, w * 0.08, h * 0.54)
            ctx.stroke()
        } else {
            // underline: a wobbly pen underline with a second lighter pass
            ctx.lineWidth = Math.max(1.1, weight)
            ctx.beginPath()
            ctx.moveTo(w * 0.02, h * 0.44)
            ctx.bezierCurveTo(w * 0.28, h * (0.2 + wobble), w * 0.62, h * (0.72 - wobble), w * 0.98, h * 0.38)
            ctx.stroke()
            ctx.globalAlpha = 0.45
            ctx.lineWidth = Math.max(0.8, weight * 0.55)
            ctx.beginPath()
            ctx.moveTo(w * 0.08, h * 0.7)
            ctx.quadraticCurveTo(w * 0.5, h * (0.92 - wobble), w * 0.9, h * 0.64)
            ctx.stroke()
        }
        ctx.restore()
    }
}
