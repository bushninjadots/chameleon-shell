pragma ComponentBehavior: Bound
import QtQuick
import qs.services

// WorkspaceInkSweep — Arrival / Inkform sumi-e dust veil on workspace switch:
// a dense stippled cloud of fine ink grains (0.6–1.9 px, no tails/blobs) clustered along an
// organic multi-harmonic contour, dissolving cleanly in ~380 ms. Completely idle (0% CPU) at rest.
Canvas {
    id: sweep
    property int dir: 1                     // +1 left→right, -1 right→left
    property real p: 1
    property real seed: 1
    readonly property bool active: p < 0.999
    visible: active
    anchors.fill: parent
    renderTarget: Canvas.Image

    function trigger(direction) {
        dir = direction >= 0 ? 1 : -1
        seed = (seed * 1.6180339 + 0.37) % 100
        sweepAnim.restart()
    }

    NumberAnimation {
        id: sweepAnim
        target: sweep; property: "p"
        from: 0; to: 1
        duration: Theme.animMs(380)
        easing.type: Easing.OutCubic
    }
    onPChanged: if (active) requestPaint()

    // Seeded fine-grain stipple cloud (Gaussian-like offset around the contour, zero tails)
    property var particles: {
        const out = []
        let s = 0x494E4B57
        const rng = () => {
            s = (s + 0x6D2B79F5) >>> 0
            let t = Math.imul(s ^ (s >>> 15), 1 | s)
            t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t
            return ((t ^ (t >>> 14)) >>> 0) / 4294967296
        }
        for (let i = 0; i < 640; i++) {
            // Sum of 3 uniforms approximates a bell curve: dense core spine, sparse drifting powder on both sides
            const spread = (rng() + rng() + rng() - 1.5)
            const absS = Math.abs(spread)
            out.push({
                v: rng(),
                offset: spread,                                         // -1.5..1.5 across the ink band
                size: absS < 0.35 ? (0.7 + rng() * 1.1) : (0.55 + rng() * 0.95),
                phase: rng() * Math.PI * 2,
                drift: (rng() - 0.5) * 14,
                alpha: Math.max(0.12, (0.72 - absS * 0.42) * (0.65 + rng() * 0.35)),
                // Core is crisp Theme.text ink; outer powder carries Matugen prism accents
                tone: absS < 0.30 ? 3 : (i % 3)
            })
        }
        return out
    }

    function crestX(v, base, dirSign, phase) {
        const wobble = 22 * Math.sin(v * Math.PI * 3 + phase)
                     + 11 * Math.sin(v * Math.PI * 7 - phase * 1.3)
                     + 6 * Math.cos(v * Math.PI * 13 + phase * 0.7)
        return base + wobble * dirSign
    }

    onPaint: {
        const ctx = getContext("2d")
        if (!ctx || width <= 0 || height <= 0) return
        ctx.clearRect(0, 0, width, height)

        const env = Math.sin(Math.min(1, p) * Math.PI)
        if (env <= 0.01) return

        const d = sweep.dir
        const base = d > 0 ? (-50 + (width + 100) * p) : (width + 50 - (width + 100) * p)
        const ph = sweep.seed + p * 3.8
        const bandW = Math.min(110, Math.max(56, width * 0.06)) * (0.7 + 0.55 * env)
        const palette = [
            "rgb(" + Math.round(Theme.prismPrimary.r * 255) + "," + Math.round(Theme.prismPrimary.g * 255) + "," + Math.round(Theme.prismPrimary.b * 255) + ")",
            "rgb(" + Math.round(Theme.prismTertiary.r * 255) + "," + Math.round(Theme.prismTertiary.g * 255) + "," + Math.round(Theme.prismTertiary.b * 255) + ")",
            "rgb(" + Math.round(Theme.prismSecondary.r * 255) + "," + Math.round(Theme.prismSecondary.g * 255) + "," + Math.round(Theme.prismSecondary.b * 255) + ")",
            "rgb(" + Math.round(Theme.text.r * 255) + "," + Math.round(Theme.text.g * 255) + "," + Math.round(Theme.text.b * 255) + ")"
        ]

        // Batched by colour and quantized alpha (1 path per bucket) for crisp, fast stipple rendering
        const buckets = {}
        const list = sweep.particles
        for (let i = 0; i < list.length; i++) {
            const q = list[i]
            const cx = crestX(q.v, base, d, ph)
            const x = cx + q.offset * bandW * (1 + 0.25 * p)
            if (x < -10 || x > width + 10) continue
            const y = q.v * height + Math.sin(p * 3.2 + q.phase) * q.drift
            const a = Math.round(env * q.alpha * 12) / 12
            if (a <= 0.04) continue
            const key = q.tone + ":" + a
            if (!buckets[key]) buckets[key] = { tone: q.tone, a: a, pts: [] }
            buckets[key].pts.push(x, y, q.size)
        }
        for (const k in buckets) {
            const b = buckets[k], pts = b.pts
            ctx.fillStyle = palette[b.tone]
            ctx.globalAlpha = b.a
            ctx.beginPath()
            for (let j = 0; j < pts.length; j += 3) {
                const px = pts[j], py = pts[j + 1], pr = pts[j + 2]
                ctx.rect(px - pr * 0.5, py - pr * 0.5, pr, pr)
            }
            ctx.fill()
        }
        ctx.globalAlpha = 1
    }
}
