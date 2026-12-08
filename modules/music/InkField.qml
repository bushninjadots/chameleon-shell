import QtQuick
import qs.services
import "InkMath.js" as IM

// InkField — Inkform Music's signature canvas (HANDOVER §4): rim ring locked to the disc angle, ink particles shed
// from the rim. A base wash fades old strokes into ink trails. Painted when the host's frame clock asks
// (FrameAnimation while shown, 10 Hz under reduced motion), at 0.75 resolution to stay cheap on an iGPU.
Canvas {
    id: ink
    required property var host                  // MusicStage: angle, omega, bands, spectrum, anchors, dt, reduce
    readonly property real res: 0.75
    property var _parts: []

    width: host.width * res
    height: host.height * res
    transformOrigin: Item.TopLeft
    scale: 1 / res
    renderTarget: Canvas.Image
    renderStrategy: Canvas.Cooperative

    function css(c, a) { return "rgba(" + Math.round(c.r * 255) + "," + Math.round(c.g * 255) + "," + Math.round(c.b * 255) + "," + a.toFixed(3) + ")" }

    onPaint: {
        const g = getContext("2d")
        if (!g) return
        const h = ink.host, dt = h.dt, reduce = h.reduce, light = Theme.darkInk
        const inkC = Theme.text, progC = Theme.prismPrimary, baseC = Theme.base
        g.save()
        g.scale(ink.res, ink.res)
        g.globalCompositeOperation = "source-over"
        if (reduce) g.clearRect(0, 0, h.width, h.height)
        else { g.fillStyle = css(baseC, 0.24); g.fillRect(0, 0, h.width, h.height) }
        g.globalCompositeOperation = light ? "source-over" : "lighter"
        const k = light ? 0.5 : 1
        const cx = h.discCx, cy = h.discCy, r0 = h.discR + 4, e = h.energy, spec = h.spectrum, ang = h.angle

        // rim ring: 180 mirrored points, offset by the disc angle so the bumps travel with the art
        for (let s = 0; s < 2; s++) {
            g.beginPath()
            for (let i = 0; i <= IM.RING; i++) {
                const th = i / IM.RING * Math.PI * 2 + ang
                const rr = IM.ringRadius(IM.ringLevel(spec, i % IM.RING, IM.RING), r0, h.bass) + s * 3
                    + (reduce ? 0 : Math.sin(th * 7 - h.clock * 2) * 1.5)
                const x = cx + Math.cos(th) * rr, y = cy + Math.sin(th) * rr
                if (i) g.lineTo(x, y); else g.moveTo(x, y)
            }
            g.strokeStyle = s ? css(progC, (0.12 + h.bass * 0.5) * k) : css(inkC, (0.35 + e * 0.4) * k)
            g.lineWidth = s ? 1 : 1.4
            g.stroke()
        }

        // shed particles, co-rotating with the disc and slowing with distance
        if (!reduce && dt > 0) {
            if (h.playing || Math.abs(h.omega) > 0.02) IM.spawn(ink._parts, IM.spawnCount(e, h.omega), ang, h.omega, r0, spec, h.bass, e)
            const segs = IM.step(ink._parts, dt, h.omega, r0, cx, cy, h.mouseIn ? { x: h.mouseX, y: h.mouseY } : null)
            for (let b = 0; b < 4; b++) {
                g.beginPath()
                for (let i = 0; i < segs.length; i++) {
                    const sg = segs[i]
                    if (sg[4] !== b) continue
                    g.moveTo(sg[0], sg[1]); g.lineTo(sg[2] + 0.5, sg[3] + 0.5)
                }
                g.strokeStyle = css(inkC, (b + 0.6) / 4 * (0.35 + h.high) * k)
                g.lineWidth = 1.1
                g.stroke()
            }
        }

        g.restore()
    }
}
