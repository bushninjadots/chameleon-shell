.pragma library
.import "WallViewSchema.js" as WVS

// WallViewLayout — pure, zero-allocation windowed layout math & stable pool slot assignment
// across Slices, Depth, Geometric (Hex/Diamond/Rhombus/Triangle + 5 curves), Wall (6 grid modes), Sandy, Hand & Collections.

function hash01(i) {
    const x = Math.sin((i + 1) * 12.9898) * 43758.5453
    return x - Math.floor(x)
}

function toPoolSlots(items, poolSize) {
    const out = new Array(poolSize)
    for (let i = 0; i < poolSize; i++) out[i] = null
    const overflow = []
    for (let i = 0; i < (items || []).length; i++) {
        const it = items[i]
        const k = ((it.dataIdx % poolSize) + poolSize) % poolSize
        if (out[k] === null) out[k] = it
        else overflow.push(it)
    }
    let cur = 0
    for (let i = 0; i < overflow.length; i++) {
        while (cur < poolSize && out[cur] !== null) cur++
        if (cur < poolSize) out[cur] = overflow[i]
    }
    return out
}

// a short list (a search, a few stars) loops round: show each picture once, not over and over
function isRepeat(d, n) { return d <= -n / 2 || d > n / 2 }

function slicesLayout(n, curPos, w, h, c) {
    if (!(n > 0) || !(w > 0 && h > 0)) return []
    const cnt = Math.max(3, Math.round(c.visibleCount || 9)), half = Math.floor(cnt / 2)
    const slW = WVS.clamp(c.sliceWidth || 88, 42, Math.max(48, w * 0.16)), exW = WVS.clamp(c.expandedWidth || 460, slW + 40, w * 0.62)
    const slH = WVS.clamp(c.sliceHeight || 420, 140, h - 24), gap = Number(c.spacing) || 10, skew = Number(c.skew) || 0
    const cr = Number(c.cornerRadius) || 0, cy = h * 0.5, cx = w * 0.5, base = Math.floor(curPos), frac = curPos - base, out = []
    for (let s = -half; s <= half + 1; s++) {
        const d = s - frac, ad = Math.abs(d)
        if (ad > half + 0.85 || isRepeat(d, n)) continue
        const foc = WVS.clamp(1 - ad, 0, 1), cw = slW + (exW - slW) * foc, ch = slH * (1 - Math.min(0.24, ad * 0.045)), sign = d < 0 ? -1 : 1
        const px = cx + d * (slW + gap) + (d === 0 ? 0 : sign * (exW - slW) * 0.5 * WVS.clamp(ad, 0, 1)) - cw * 0.5
        const fade = WVS.clamp(1 - Math.max(0, ad - (half - 0.5)), 0, 1)
        out.push({ dataIdx: WVS.wrapIndex(base + s, n), shapeKind: 3, x: px, y: cy - ch * 0.5, w: cw, h: ch, z: 100 - Math.round(ad * 10), scale: 1, rotY: 0, rotZ: 0, skewPx: skew * (1 - foc * 0.55), opacity: fade * WVS.clamp(1 - ad * 0.08, 0.35, 1), dim: WVS.clamp(ad * 0.14, 0, 0.45), radius: cr, selected: ad < 0.35 })
    }
    return out
}

function depthLayout(n, curPos, w, h, c) {
    if (!(n > 0) || !(w > 0 && h > 0)) return []
    const cnt = Math.max(3, Math.round(c.count || 9)), half = Math.floor(cnt / 2)
    const cw = WVS.clamp(c.cardWidth || 440, 160, w * 0.62), ch = WVS.clamp(c.cardHeight || 280, 120, h - 28)
    const sp = WVS.clamp(c.spacing || 135, 40, w * 0.32), fall = WVS.clamp(c.falloff || 0.78, 0.45, 0.96), tilt = Number(c.skew ?? 18)
    const base = Math.floor(curPos), frac = curPos - base, cx = w * 0.5, cy = h * 0.5, out = []
    const sk = c.cornerStyle === "round" ? 0 : 1
    for (let s = -half; s <= half + 1; s++) {
        const d = s - frac, ad = Math.abs(d)
        if (ad > half + 0.85 || isRepeat(d, n)) continue
        const sc = Math.pow(fall, ad), x = cx + d * sp * Math.pow(0.92, ad * 0.5) - cw * 0.5
        const fade = WVS.clamp(1 - Math.max(0, ad - (half - 0.6)), 0, 1) * Math.pow(0.84, ad)
        out.push({ dataIdx: WVS.wrapIndex(base + s, n), shapeKind: sk, x: x, y: cy - ch * 0.5, w: cw, h: ch, z: 100 - Math.round(ad * 12), scale: sc, rotY: WVS.clamp(-d * tilt, -55, 55), rotZ: 0, skewPx: 0, opacity: fade, dim: WVS.clamp(ad * 0.16, 0, 0.52), radius: Number(c.cornerRadius) || 0, selected: ad < 0.35 })
    }
    return out
}

function hexLayout(n, curIdx, scrollRow, w, h, c, ptrX, ptrY, ptrOn) {
    if (!(n > 0) || !(w > 0 && h > 0)) return []
    const cols = Math.max(2, Math.round(c.cols || 7)), rows = Math.max(1, Math.round(c.rows || 3))
    const gap = Number(c.gap) || 10, shape = c.hexShape || "hexagon", isTri = shape === "triangle"
    const maxR = Math.min((w - 40) / (isTri ? (cols * 0.6 + 1) : ((cols + 0.5) * 1.73205 + cols * 0.1)), (h - 24) / (rows * 1.55 + 0.5))
    const R = WVS.clamp(c.hexRadius || 104, 42, Math.max(46, maxR))
    const cellW = isTri ? R * 1.9 : shape === "rhombus" ? R * 2.0 : Math.sqrt(3) * R
    const cellH = isTri ? R * 1.68 : 2 * R
    const stepX = isTri ? cellW * 0.54 + gap * 0.7 : cellW + gap
    const stepY = isTri ? cellH + gap * 0.75 : (shape === "diamond" || shape === "rhombus" ? R * 1.08 + gap * 0.85 : R * 1.5 + gap * 0.866)
    const gridW = (cols - 1) * stepX + cellW + (!isTri && rows > 1 ? stepX * 0.5 : 0)
    const ox = (w - gridW) * 0.5, oy = (h - ((rows - 1) * stepY + cellH)) * 0.5
    const baseRow = Math.floor(scrollRow), frac = scrollRow - baseRow
    const curve = c.curve || "flat", lensOn = c.lens !== false, lensR = Math.max(60, Number(c.lensRadius) || 190), twist = Number(c.twist) || 0
    const baseSk = shape === "diamond" ? 4 : shape === "rhombus" ? 5 : 2
    const out = []
    for (let rr = -1; rr <= rows; rr++) {
        const absRow = baseRow + rr
        if (absRow < 0) continue
        const edgeFade = rr < 0 ? WVS.clamp(1 + rr - frac + 0.25, 0, 1) : (rr >= rows - 1 ? WVS.clamp(rows - (rr - frac) + 0.15, 0, 1) : 1)
        if (edgeFade <= 0.02) continue
        for (let col = 0; col < cols; col++) {
            const idx = absRow * cols + col
            if (idx >= n) break
            const stag = !isTri && (absRow % 2 === 1) ? stepX * 0.5 : 0
            const cx0 = ox + col * stepX + stag + cellW * 0.5, cy0 = oy + (rr - frac) * stepY + cellH * 0.5
            const nx = gridW > 0 ? (cx0 - w * 0.5) / (gridW * 0.5) : 0
            let curveDy = 0, rotY = 0
            if (curve === "arc") curveDy = (nx * nx - 0.3) * R * 0.48
            else if (curve === "wave") curveDy = Math.sin(nx * 2.4 + absRow * 0.7) * R * 0.26
            else if (curve === "s") curveDy = (nx * nx * nx - nx * 0.4) * R * 0.55
            else if (curve === "cylinder") { curveDy = (nx * nx) * R * 0.36; rotY = -nx * 28 }
            let sc = idx === curIdx ? 1.12 : 1.0
            if (lensOn && ptrOn) { const dist = Math.hypot(cx0 - ptrX, cy0 + curveDy - ptrY); if (dist < lensR) sc += 0.22 * Math.cos((dist / lensR) * Math.PI * 0.5) }
            const sk = isTri ? (((col + absRow) % 2 === 0) ? 6 : 7) : baseSk
            out.push({ dataIdx: idx, shapeKind: sk, x: cx0 - cellW * 0.5, y: cy0 + curveDy - cellH * 0.5, w: cellW, h: cellH, z: idx === curIdx ? 90 : Math.round(sc * 20), scale: sc * (curve === "cylinder" ? (1 - Math.abs(nx) * 0.14) : 1), rotY: rotY, rotZ: twist * nx * 0.4, skewPx: 0, opacity: edgeFade, dim: idx === curIdx ? 0 : 0.14, radius: 6, selected: idx === curIdx })
        }
    }
    return out
}

function wallLayout(n, curIdx, scrollRow, w, h, c) {
    if (!(n > 0) || !(w > 0 && h > 0)) return []
    const mode = c.gridLayout || "uniform", cols = Math.max(2, Math.round(c.cols || 5)), rows = Math.max(1, Math.round(c.rows || 3))
    const gap = Number(c.gap) || 12, stagger = Number(c.stagger ?? 0.5), bend = Number(c.cylinderBend) || 0
    const wave = Number(c.flowWave) || 0, selPop = Number(c.selectedScale) || 1.08, cr = Number(c.cornerRadius) || 0
    const cw = Math.max(92, Math.floor((w - 56 - gap * (cols - 1)) / cols))
    const ch = Math.max(60, Math.min(Math.round(cw * 9 / 16), Math.floor((h - 32 - gap * (rows - 1)) / rows)))
    const gridW = cols * cw + (cols - 1) * gap, ox = (w - gridW) * 0.5, oy = (h - (rows * ch + (rows - 1) * gap)) * 0.5
    const baseRow = Math.floor(scrollRow), frac = scrollRow - baseRow, out = []

    if (mode === "editorial") {
        const spanW = cw * 2 + gap, spanH = ch * 2 + gap, sideCols = Math.max(1, cols - 2)
        const baseBand = Math.floor(scrollRow / 2), bandFrac = (scrollRow - baseBand * 2) * 0.5
        const perBand = 1 + sideCols * 2
        for (let b = -1; b <= 1; b++) {
            const band = baseBand + b
            if (band < 0) continue
            const start = band * perBand
            if (start >= n) break
            const bandY = oy + (b - bandFrac) * (rows * ch + rows * gap), fade = WVS.clamp(1 - Math.abs(b - bandFrac) * 0.7, 0, 1)
            if (fade <= 0.03) continue
            const heroIdx = start
            out.push({ dataIdx: heroIdx, shapeKind: 0, x: ox, y: bandY, w: spanW, h: spanH, z: heroIdx === curIdx ? 95 : 40, scale: heroIdx === curIdx ? 1.03 : 1, rotY: 0, rotZ: 0, skewPx: 0, opacity: fade, dim: heroIdx === curIdx ? 0 : 0.1, radius: cr, selected: heroIdx === curIdx })
            for (let k = 0; k < sideCols * 2; k++) {
                const idx = start + 1 + k
                if (idx >= n) break
                const sr = Math.floor(k / sideCols), scCol = 2 + (k % sideCols)
                out.push({ dataIdx: idx, shapeKind: 0, x: ox + scCol * (cw + gap), y: bandY + sr * (ch + gap), w: cw, h: ch, z: idx === curIdx ? 95 : 30, scale: idx === curIdx ? selPop : 1, rotY: 0, rotZ: 0, skewPx: 0, opacity: fade, dim: idx === curIdx ? 0 : 0.14, radius: cr, selected: idx === curIdx })
            }
        }
        return out
    }

    const cylStrength = mode === "cylinder" ? (Math.abs(bend) > 0.1 ? bend : 0.52) : bend
    for (let rr = -1; rr <= rows; rr++) {
        const absRow = baseRow + rr
        if (absRow < 0) continue
        const edgeFade = rr < 0 ? WVS.clamp(1 + rr - frac + 0.25, 0, 1) : (rr >= rows - 1 ? WVS.clamp(rows - (rr - frac) + 0.15, 0, 1) : 1)
        if (edgeFade <= 0.02) continue
        // justified weights per row
        let weights = [], sumW = 0
        for (let col = 0; col < cols; col++) { const wt = mode === "justified" ? (0.72 + hash01(absRow * 31 + col) * 0.62) : 1; weights.push(wt); sumW += wt }
        let runX = ox
        for (let col = 0; col < cols; col++) {
            const idx = absRow * cols + col
            if (idx >= n) break
            const brickDx = mode === "brick" && (absRow % 2 === 1) ? cw * 0.45 * stagger : 0
            const wCell = mode === "justified" ? ((gridW - gap * (cols - 1)) * (weights[col] / sumW)) : cw
            const hCell = mode === "masonry" ? Math.round(ch * (0.76 + hash01(idx) * 0.42)) : ch
            const yMasonry = mode === "masonry" ? ((hash01(absRow * 13 + col) - 0.5) * 18) : 0
            const px = (mode === "justified" ? runX : ox + col * (cw + gap) + brickDx)
            runX += wCell + gap
            const nx = cols > 1 ? ((px + wCell * 0.5 - w * 0.5) / (gridW * 0.5)) : 0
            const sel = idx === curIdx
            const dy = Math.sin(nx * 2.5 + absRow * 0.9) * wave * 40 + (nx * nx) * cylStrength * 34 + yMasonry
            out.push({ dataIdx: idx, shapeKind: 0, x: px, y: oy + (rr - frac) * (ch + gap) + dy + (ch - hCell) * 0.5, w: wCell, h: hCell, z: sel ? 90 : Math.round((1 - Math.abs(nx) * 0.4) * 30), scale: (sel ? selPop : 1.0) * (1 - Math.abs(nx) * Math.abs(cylStrength) * 0.2), rotY: -nx * cylStrength * 52, rotZ: 0, skewPx: 0, opacity: edgeFade * WVS.clamp(1 - Math.abs(nx) * Math.abs(cylStrength) * 0.22, 0.5, 1), dim: sel ? 0 : Math.abs(nx) * 0.18, radius: cr, selected: sel })
        }
    }
    return out
}

function sandyLayout(n, curPos, w, h, c) {
    if (!(n > 0) || !(w > 0 && h > 0)) return []
    const cnt = Math.max(3, Math.round(c.count || 11)), half = Math.floor(cnt / 2)
    const cw = WVS.clamp(c.sliceWidth || 165, 64, w * 0.34), ch = WVS.clamp(c.sliceHeight || 330, 120, h - 40)
    const sp = WVS.clamp(c.spacing || 96, 40, w * 0.24), arc = Number(c.arc ?? 0.55), waist = Number(c.waist ?? 0.35), fan = Number(c.fan ?? 14), twist = Number(c.twist ?? 0.35)
    const base = Math.floor(curPos), frac = curPos - base, cx = w * 0.5, cy = h * 0.5, out = []
    for (let s = -half; s <= half + 1; s++) {
        const d = s - frac, ad = Math.abs(d)
        if (ad > half + 0.85 || isRepeat(d, n)) continue
        const nd = d / Math.max(1, half), archY = Math.sin(nd * Math.PI * 0.85) * arc * 76
        const sc = (1 - waist * Math.min(1, Math.abs(nd)) * 0.55) * (ad < 0.4 ? 1.12 : 1.0)
        const fade = WVS.clamp(1 - Math.max(0, ad - (half - 0.6)), 0, 1) * WVS.clamp(1 - ad * 0.06, 0.45, 1)
        out.push({ dataIdx: WVS.wrapIndex(base + s, n), shapeKind: 3, x: cx + d * sp - cw * 0.5, y: cy + archY - ch * 0.5, w: cw, h: ch, z: 100 - Math.round(ad * 10), scale: sc, rotY: 0, rotZ: d * (fan / Math.max(1, half)) * 0.8, skewPx: Math.sin(nd * 1.4) * twist * 22, opacity: fade, dim: WVS.clamp(ad * 0.12, 0, 0.42), radius: 8, selected: ad < 0.35 })
    }
    return out
}

function handLayout(n, curPos, w, h, c) {
    if (!(n > 0) || !(w > 0 && h > 0)) return []
    const cnt = Math.max(3, Math.round(c.count || 9)), half = Math.floor(cnt / 2)
    const cw = WVS.clamp(c.cardWidth || 270, 120, w * 0.4), ch = WVS.clamp(c.cardHeight || 360, 150, h - 32)
    const sp = WVS.clamp(c.spread || 88, 34, w * 0.2), arch = Number(c.arch) || 72, fan = Number(c.fanAngle) || 34, cr = Number(c.cornerRadius ?? 10)
    const cut = c.handCut || "straight", skewPx = cut === "steep" ? 28 : cut === "slant" ? 14 : 0, sk = skewPx > 0 ? 3 : 0
    const base = Math.floor(curPos), frac = curPos - base, cx = w * 0.5, baseY = h * 0.56, out = []
    for (let s = -half; s <= half + 1; s++) {
        const d = s - frac, ad = Math.abs(d)
        if (ad > half + 0.85 || isRepeat(d, n)) continue
        const nd = d / Math.max(1, half), sel = ad < 0.35, fade = WVS.clamp(1 - Math.max(0, ad - (half - 0.6)), 0, 1)
        out.push({ dataIdx: WVS.wrapIndex(base + s, n), shapeKind: sk, x: cx + d * sp - cw * 0.5, y: baseY + nd * nd * arch - ch * 0.5 - (sel ? 24 : 0), w: cw, h: ch, z: 100 - Math.round(ad * 10), scale: sel ? 1.08 : WVS.clamp(1 - ad * 0.03, 0.82, 1), rotY: 0, rotZ: nd * fan * 0.65, skewPx: skewPx, opacity: fade, dim: WVS.clamp(ad * 0.11, 0, 0.36), radius: cr, selected: sel })
    }
    return out
}

function buildCollections(items, stars, groupBy, wallRootDir, hslMap) {
    const groups = {}, rootPrefix = String(wallRootDir || "").replace(/\/+$/, "") + "/"
    if (Array.isArray(stars) && stars.length > 0 && Array.isArray(items)) {
        const starred = items.filter(it => !it.isRemote && stars.indexOf(it.path) >= 0)
        if (starred.length) groups["★ Starred"] = starred
    }
    const hueNames = ["Red", "Amber", "Green", "Teal", "Blue", "Violet", "Magenta"]
    for (let i = 0; i < (items || []).length; i++) {
        const it = items[i]; let key = "Library"
        if (it.isRemote) key = "Wallhaven"
        else if (groupBy === "color" && !(hslMap && hslMap[it.path])) key = "Color not read yet"
        else if (groupBy === "color") {
            const c = hslMap[it.path]
            key = (c[1] < 0.14 || c[2] < 0.08 || c[2] > 0.92) ? "Monochrome" : hueNames[Math.floor(((c[0] % 1) + 1) % 1 * hueNames.length)]
        } else {
            const p = String(it.path || ""), rel = rootPrefix.length > 1 && p.indexOf(rootPrefix) === 0 ? p.slice(rootPrefix.length) : p, slash = rel.indexOf("/")
            key = slash > 0 ? rel.slice(0, slash) : "Main folder"
        }
        if (!groups[key]) groups[key] = []
        groups[key].push(it)
    }
    const out = []
    for (const k in groups) out.push({ id: k, title: k, count: groups[k].length, items: groups[k], covers: groups[k].slice(0, 3) })
    out.sort((a, b) => (a.id === "★ Starred" ? -1 : b.id === "★ Starred" ? 1 : b.count - a.count))
    return out
}
