.pragma library
.import "./InkformEngine.js" as IE

// InkformField — one paint of the Inkform launcher field (C-ring arcs, tendrils, particles, typed-letter bursts) on a
// Canvas 2D context. InkformCanvas hands it a snapshot of its state (s) once per paint; nothing here reads QML.
// Colour strings come from prebuilt alpha ramps (index = alpha × 100), so the hot loop builds no strings.
// Returns the still-live letter bursts so the caller can drop finished ones.
function paint(c, s) {
    c.clearRect(0, 0, s.W, s.H)
    const now = s.now, live = s.live, t = s.t, W = s.W, H = s.H, repulseActive = s.repulseActive
    const mx = s.mx, my = s.my, mvx = s.mvx, mvy = s.mvy, mStr = s.mStr, cx = s.cx, cy = s.cy, R = s.R
    const parts = s.parts, formed = s.formed, reduced = s.reduced, idleCurve = s.idleCurve
    const textR = s.textR, primR = s.primR, tertR = s.tertR, secR = s.secR
    const bgCols = s.bgCols, fallback = s.fallback, accent = s.accent, dropDust = s.dropDust
    const A = a => (a <= 0 ? 0 : a >= 1 ? 100 : Math.round(a * 100))
    const arcFade = formed ? 0.45 : 1.0
    for (let k = 0; k < 64; k++) {
        const seed = parts[k], l = seed.lane, a0 = 0.24 + ((seed.a + t * (0.003 + seed.s * 0.004)) % 1.0) * 4.95, len = 0.24 + seed.o * 1.25
        c.beginPath()
        for (let j = 0; j <= 16; j++) {
            const a = Math.min(6.10, a0 + len * j / 16)
            const rr = R * (IE.contour(a, l, t) + l * (0.09 + 0.05 * Math.sin(a * 3 + 1)) + 0.008 * Math.sin(19 * a + k))
            let xx = cx + Math.cos(a) * rr, yy = cy + Math.sin(a) * rr * 0.94
            if (mStr > 0.01 && Math.abs(xx - mx) < 118 && Math.abs(yy - my) < 118) {
                const dx = xx - mx, dy = yy - my, d = Math.sqrt(dx * dx + dy * dy)
                if (d < 118 && d > 0.5) { const w = Math.pow(1 - d / 118, 2) * 30 * mStr; xx += dx / d * w; yy += dy / d * w }
            }
            if (j === 0) c.moveTo(xx, yy); else c.lineTo(xx, yy)
        }
        c.lineWidth = 0.4 + seed.s * 0.85
        c.strokeStyle = k % 5 === 0 ? primR[A((0.14 + seed.o * 0.20) * arcFade)]
                      : k % 7 === 0 ? tertR[A((0.12 + seed.o * 0.16) * arcFade)]
                      : textR[A((0.08 + seed.o * 0.18) * arcFade)]
        c.stroke()
    }
    const ys = s.rowYs || []
    const focusY = live && s.focusY > 0 ? s.focusY : (ys[s.selectedRowIndex] || cy)
    const hasIcon = s.iconMask && s.iconMask.length > 0
    const sx = (formed || hasIcon) ? (s.iconX + s.iconSize * 0.44) : (cx + R * 0.84)
    const sy = (formed || hasIcon) ? s.iconY : (cy + R * 0.12)
    const curves = IE.streamCurves(sx, sy, ys, s.rowStartX, s.selectedRowIndex, focusY, R, t)
    for (let i = 0; i < curves.length; i++) {
        const cv = curves[i]; c.beginPath(); c.moveTo(cv.sx, cv.sy); c.bezierCurveTo(cv.c1x, cv.c1y, cv.c2x, cv.c2y, cv.ex, cv.ey)
        c.lineWidth = cv.primary ? 1.0 : 0.48; c.strokeStyle = cv.active ? (cv.primary ? accent : secR[28]) : idleCurve; c.stroke()
        if (cv.active && live) {
            const pt = IE.bezierPoint(cv, (t * (0.38 + (i % 4) * 0.07) + i * 0.19) % 1)
            c.fillStyle = cv.primary ? accent : secR[58]
            c.fillRect(pt[0] - 1, pt[1] - 1, cv.primary ? 2.4 : 1.7, cv.primary ? 2.4 : 1.7)
        }
    }
    const elapsed = Math.max(0, now - s.glyphStart)
    for (let i = 0; i < parts.length; i++) {
        const p = parts[i]
        if (p.airborne) {
            // on battery every other background dust grain sits out (airborne = i % 4 === 0, so i % 8 === 4 is half of them)
            if (!live || now < p.borrowedUntil || (dropDust && i % 8 === 4)) continue
            const dp = IE.pullFromBackground(p, W, H, cx, cy, R, t); p.x = dp[0]; p.y = dp[1]
            IE.stepRepulsion(p, mx, my, mvx, mvy, repulseActive, 118, 20)
            const col = IE.bgCellColor(bgCols, 32, 18, p.x, p.y, W, H, p.o > 0.72 ? fallback : textR[34])
            c.globalAlpha = dp[4] * (0.42 + 0.42 * p.o); c.fillStyle = col; c.strokeStyle = col
            const px = p.x + p.rx, py = p.y + p.ry, dx = px - (dp[2] + p.rx), dy = py - (dp[3] + p.ry), trail = Math.sqrt(dx * dx + dy * dy)
            if (trail > 0.6 && trail <= 14) { c.lineWidth = 0.95; c.beginPath(); c.moveTo(dp[2] + p.rx, dp[3] + p.ry); c.lineTo(px, py); c.stroke() }
            const sz = 0.95 + p.s * 1.10; c.fillRect(px, py, sz, sz); c.globalAlpha = 1; continue
        }
        if (!formed && !p.icon && p.o < 0.42) continue
        const dur = (formed && !p.icon) ? IE.LETTER_MS : IE.GLYPH_MS
        const u = reduced ? 1 : Math.min(1, elapsed / dur), ease = 1 - Math.pow(1 - u, 3)
        let tx, ty
        if (p.icon || formed) { tx = p.dx; ty = p.dy }
        else { const rh = IE.ringHome(p, cx, cy, R, t); tx = rh[0]; ty = rh[1] }
        if (p.icon && live) { tx += Math.cos(t * (0.42 + p.s * 0.32) + p.a * 6.283) * 0.38; ty += Math.sin(t * (0.38 + p.o * 0.30) + p.s * 6.283) * 0.38 }
        if (formed && !p.icon && p.o > 0.965 && live) {
            const ph = t * (0.65 + p.s) + p.a * Math.PI * 2, sp = 3 + 14 * p.s
            tx += Math.cos(ph) * sp; ty += Math.sin(ph) * sp * 0.65 - sp * 0.45
        }
        const dist = Math.min(R, Math.sqrt((tx - p.ox) * (tx - p.ox) + (ty - p.oy) * (ty - p.oy)))
        const bend = Math.sin(Math.PI * u) * (p.a - 0.5) * dist * 0.24
        p.x = p.ox + (tx - p.ox) * ease + bend; p.y = p.oy + (ty - p.oy) * ease - bend * 0.6
        IE.stepRepulsion(p, mx, my, mvx, mvy, repulseActive, 118, 20)
        if (formed && !p.icon && p.o <= 0.93 && u >= 0.95) continue
        c.fillStyle = p.icon && p.color ? p.color
                    : (formed && !p.icon) ? textR[A(0.22 + 0.34 * p.o)]
                    : (p.o > 0.84 ? primR[A(0.35 + 0.35 * p.o)] : textR[A(0.18 + 0.38 * p.o)])
        const ps = p.icon ? 1.85 : (formed ? 1.1 : (0.75 + p.s * 1.1))
        c.fillRect(p.x + p.rx, p.y + p.ry, ps, ps)
    }
    if (!s.forming.length) return s.forming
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
