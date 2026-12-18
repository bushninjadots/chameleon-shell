.pragma library

// InkformIcon — an app icon's pixels before they become ink grains (InkformEngine.extractIconMask). Most icons sit on a
// flat plate (squircle, disc, square); as grains a plate reads as a solid block with the glyph lost in it. stripPlate
// keeps the plate's rim and everything that is not plate (the glyph on it): the icon reads as a drawing.
// bytes: RGBA (w × h); step: the grid extractIconMask samples. Returns new bytes (alpha 0 = dropped), or the input when
// the icon has no plate (no colour covers 35 % of it, or the shape is sparse, like a letter) or too little would remain.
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
    if (best < nOp * 0.35 || nOp < cells * 0.6) return bytes            // no dominant flat colour, or a sparse glyph
    const pr = ((plate >> 8) & 15) * 16 + 8, pg = ((plate >> 4) & 15) * 16 + 8, pb = (plate & 15) * 16 + 8
    const isPlate = i => Math.abs(bytes[i] - pr) + Math.abs(bytes[i + 1] - pg) + Math.abs(bytes[i + 2] - pb) < 54
    const out = new Uint8ClampedArray(bytes)
    let kept = 0
    for (let y = 0; y < h; y += s) for (let x = 0; x < w; x += s) {
        if (!op(x, y)) continue
        const i = (y * w + x) * 4
        const rim = !op(x - s, y) || !op(x + s, y) || !op(x, y - s) || !op(x, y + s)
        if (isPlate(i) && !rim) out[i + 3] = 0; else kept++
    }
    return kept >= 12 ? out : bytes
}
