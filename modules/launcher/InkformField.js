.pragma library
.import "./InkformEngine.js" as IE

// InkformField — the Inkform launcher's typed-letter bursts on a Canvas 2D context (the rest of the field is drawn on
// the GPU: InkformGpuField). Dots fly from the wallpaper dust (or the ring) into the new letters' strokes; Backspace
// sends the lost letter's dots back to the ring. Colour strings come from prebuilt alpha ramps (index = alpha × 100).
// s: { now, W, H, textR, bgCols, fallback, forming }. Returns the still-live bursts so the caller can drop finished ones.
function paintBursts(c, s) {
    const now = s.now, W = s.W, H = s.H, textR = s.textR, bgCols = s.bgCols, fallback = s.fallback
    const A = a => (a <= 0 ? 0 : a >= 1 ? 100 : Math.round(a * 100))
    const keep = s.forming.filter(f => now - f.born < IE.STROKE_TIME)
    for (let fi = 0; fi < keep.length; fi++) {
        const f = keep[fi]
        for (let di = 0; di < f.dots.length; di++) {
            const d = f.dots[di], u = Math.min(1, (now - f.born - d.delay) / d.duration)
            if (u < 0) continue
            const v = u * u * (3 - 2 * u), dx = d.x - d.ox, dy = d.y - d.oy, ln = Math.sqrt(dx * dx + dy * dy) || 1
            const curl = Math.sin(Math.PI * u) * d.bend
            c.fillStyle = (!f.revert && u < 0.65 && bgCols)
                ? IE.bgCellColor(bgCols, 32, 18, d.ox, d.oy, W, H, fallback)
                : textR[A(f.revert ? (0.75 * (1 - u)) : (0.28 + 0.70 * v))]
            c.fillRect(d.ox + dx * v - dy / ln * curl, d.oy + dy * v + dx / ln * curl, 1.4, 1.4)
        }
    }
    return keep
}
