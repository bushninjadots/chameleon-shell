.pragma library

// InkformIcon — an app icon's pixels before they become ink grains (InkformEngine.extractIconMask). Most icons sit on a
// flat plate (squircle, disc, square); as grains a plate reads as a solid block with the glyph lost in it. stripPlate
// keeps only what is not plate, the glyph on it: the icon reads as a drawing. The plate's rim goes too, or a square plate would
// stand around the glyph as a box; it stays only when there is too little glyph to know the icon by.
// bytes: RGBA (w × h); step: the grid extractIconMask samples. Returns new bytes (alpha 0 = dropped), or the input when
// the icon has no plate (no colour covers 35 % of it and no even gradient 45 %, or the shape is sparse, like a letter) or
// too little would remain.
function stripPlate(bytes, w, h, step) {
    const s = Math.max(1, step || 1)
    const op = (x, y) => x >= 0 && y >= 0 && x < w && y < h && bytes[(y * w + x) * 4 + 3] > 90
    const hist = new Map()
    let nOp = 0, x0 = w, x1 = -1, y0 = h, y1 = -1
    for (let y = 0; y < h; y += s) for (let x = 0; x < w; x += s) {
        if (!op(x, y)) continue
        const i = (y * w + x) * 4, k = ((bytes[i] >> 4) << 8) | ((bytes[i + 1] >> 4) << 4) | (bytes[i + 2] >> 4)
        hist.set(k, (hist.get(k) || 0) + 1); nOp++
        x0 = Math.min(x0, x); x1 = Math.max(x1, x); y0 = Math.min(y0, y); y1 = Math.max(y1, y)
    }
    if (nOp < 24) return bytes
    const cells = (Math.floor((x1 - x0) / s) + 1) * (Math.floor((y1 - y0) / s) + 1)
    let plate = -1, best = 0
    hist.forEach((n, k) => { if (n > best) { best = n; plate = k } })
    const pr = ((plate >> 8) & 15) * 16 + 8, pg = ((plate >> 4) & 15) * 16 + 8, pb = (plate & 15) * 16 + 8
    const flat = i => Math.abs(bytes[i] - pr) + Math.abs(bytes[i + 1] - pg) + Math.abs(bytes[i + 2] - pb) < 54
    let isPlate = flat
    if (nOp < cells * 0.6) return bytes                                   // a sparse glyph
    let level = 0
    for (let y = 0; y < h; y += s) for (let x = 0; x < w; x += s) if (op(x, y) && flat((y * w + x) * 4)) level++
    if (level < nOp * 0.35) {                                              // no flat colour: a plate with a gradient?
        const g = gradient(bytes, w, h, s, op)
        if (!g || g.share < 0.45) return bytes
        isPlate = g.has
    }
    const edge = (x, y, d) => !op(x - d, y) || !op(x + d, y) || !op(x, y - d) || !op(x, y + d)
    const glyph = new Uint8ClampedArray(bytes)
    let drawn = 0
    for (let y = 0; y < h; y += s) for (let x = 0; x < w; x += s) {
        if (!op(x, y)) continue
        const i = (y * w + x) * 4
        if (isPlate(i) || edge(x, y, 3 * s)) glyph[i + 3] = 0; else drawn++
    }
    if (drawn >= Math.max(24, nOp * 0.04)) return glyph
    const out = new Uint8ClampedArray(bytes)
    let kept = 0
    for (let y = 0; y < h; y += s) for (let x = 0; x < w; x += s) {
        if (!op(x, y)) continue
        const i = (y * w + x) * 4
        if (isPlate(i) && !edge(x, y, s)) out[i + 3] = 0; else kept++
    }
    return kept >= 12 ? out : bytes
}

// The even gradient (colour = a + b·x + c·y) that most of an icon lies on, found by fitting it and fitting again without what
// lies far from it; every other pixel is enough. Returns { share: how much of the icon is on it, has(byte index) }, or null.
function gradient(bytes, w, h, s, op) {
    const px = []
    for (let y = 0; y < h; y += 2 * s) for (let x = 0; x < w; x += 2 * s) if (op(x, y)) px.push([x - w / 2, y - h / 2, (y * w + x) * 4])
    let on = px, fit = null
    const far = (q, i, x, y) => Math.abs(q[0][0] + q[0][1] * x + q[0][2] * y - bytes[i]) + Math.abs(q[1][0] + q[1][1] * x + q[1][2] * y - bytes[i + 1])
        + Math.abs(q[2][0] + q[2][1] * x + q[2][2] * y - bytes[i + 2])
    for (const limit of [150, 90, 60, 54]) {
        let n = 0, sx = 0, sy = 0, xx = 0, xy = 0, yy = 0
        const v = [[0, 0, 0], [0, 0, 0], [0, 0, 0]]
        for (const [x, y, i] of on) {
            n++; sx += x; sy += y; xx += x * x; xy += x * y; yy += y * y
            for (let c = 0; c < 3; c++) { const b = bytes[i + c]; v[c][0] += b; v[c][1] += b * x; v[c][2] += b * y }
        }
        if (n < 24) return null
        const mx = sx / n, my = sy / n, A = xx - n * mx * mx, B = xy - n * mx * my, C = yy - n * my * my, det = A * C - B * B
        if (!(det > 1e-6)) return null
        fit = v.map(q => {
            const m = q[0] / n, p = q[1] - q[0] * mx, r = q[2] - q[0] * my, bx = (p * C - r * B) / det, by = (r * A - p * B) / det
            return [m - bx * mx - by * my, bx, by]
        })
        on = px.filter(([x, y, i]) => far(fit, i, x, y) < limit)
    }
    return { share: on.length / px.length, has: i => far(fit, i, (i / 4) % w - w / 2, Math.floor(i / 4 / w) - h / 2) < 54 }
}
