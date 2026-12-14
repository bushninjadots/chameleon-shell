.pragma library

// WallViewSchema — defaults, context-sensitive settings controls, skwd-wall-v2 config importer,
// and pure windowed geometry engines for all 7 skwd-style Inkplate views + darkroom.

var MODES = ["darkroom", "slices", "depth", "hex", "wall", "sandy", "hand", "collection"]

var MODE_META = {
    darkroom:   { label: "DARKROOM",   shortLabel: "DARKROOM", hint: "Inkplate proof sheet + filmstrip" },
    slices:     { label: "SLICES",     shortLabel: "SLICES",   hint: "Diagonal blade ribbon with wide center focus" },
    depth:      { label: "DEPTH",      shortLabel: "DEPTH",    hint: "3D perspective coverflow stack" },
    hex:        { label: "HEX",        shortLabel: "HEX",      hint: "Honeycomb hex grid with cursor lens" },
    wall:       { label: "WALL",       shortLabel: "WALL",     hint: "Multi-row cylindrical wallpaper wall" },
    sandy:      { label: "SANDY",      shortLabel: "SANDY",    hint: "Flowing hourglass ribbon wave" },
    hand:       { label: "HAND",       shortLabel: "HAND",     hint: "Fanned card arc from the bottom edge" },
    collection: { label: "COLLECTION", shortLabel: "GROUPS",   hint: "Grouped folder & color stacks" }
}

var DEFAULTS = {
    slices:     { visibleCount: 9, sliceWidth: 88, expandedWidth: 460, sliceHeight: 420, spacing: 10, skew: 14, cornerRadius: 8 },
    depth:      { count: 9, cardWidth: 440, cardHeight: 280, spacing: 135, falloff: 0.78, skew: 18, cornerStyle: "chamfer", cornerRadius: 12 },
    hex:        { cols: 7, rows: 3, hexRadius: 104, gap: 10, curve: "flat", lens: true, lensRadius: 190, twist: 0 },
    wall:       { cols: 5, rows: 3, gap: 12, cornerRadius: 8, cylinderBend: 0.22, flowWave: 0.12, selectedScale: 1.08 },
    sandy:      { count: 11, sliceWidth: 165, sliceHeight: 330, spacing: 96, arc: 0.55, waist: 0.35, fan: 14, twist: 0.35 },
    hand:       { count: 9, cardWidth: 270, cardHeight: 360, spread: 88, arch: 72, fanAngle: 34, cornerRadius: 10 },
    collection: { groupBy: "folder", cardSize: 210, spacing: 26, tilt: 7, cornerRadius: 10 }
}

var CONTROLS = {
    slices: [
        { key: "visibleCount", label: "COUNT", kind: "slider", min: 5, max: 13, step: 2 },
        { key: "sliceWidth", label: "SLICE W", kind: "slider", min: 48, max: 160, step: 4, unit: "px" },
        { key: "expandedWidth", label: "FOCUS W", kind: "slider", min: 280, max: 680, step: 10, unit: "px" },
        { key: "sliceHeight", label: "HEIGHT", kind: "slider", min: 240, max: 540, step: 10, unit: "px" },
        { key: "spacing", label: "GAP", kind: "slider", min: 2, max: 28, step: 2, unit: "px" },
        { key: "skew", label: "SLANT", kind: "slider", min: -36, max: 36, step: 2, unit: "px" },
        { key: "cornerRadius", label: "RADIUS", kind: "slider", min: 0, max: 24, step: 2, unit: "px" }
    ],
    depth: [
        { key: "count", label: "COUNT", kind: "slider", min: 5, max: 13, step: 2 },
        { key: "cardWidth", label: "CARD W", kind: "slider", min: 260, max: 640, step: 10, unit: "px" },
        { key: "cardHeight", label: "CARD H", kind: "slider", min: 180, max: 420, step: 10, unit: "px" },
        { key: "spacing", label: "SPREAD", kind: "slider", min: 70, max: 240, step: 5, unit: "px" },
        { key: "falloff", label: "FALLOFF", kind: "slider", min: 0.55, max: 0.94, step: 0.02 },
        { key: "skew", label: "TILT", kind: "slider", min: 0, max: 42, step: 2, unit: "°" },
        { key: "cornerStyle", label: "CORNERS", kind: "pick", options: [{ v: "round", t: "ROUND" }, { v: "chamfer", t: "CHAMFER" }] },
        { key: "cornerRadius", label: "RADIUS", kind: "slider", min: 0, max: 28, step: 2, unit: "px" }
    ],
    hex: [
        { key: "cols", label: "COLS", kind: "slider", min: 4, max: 11, step: 1 },
        { key: "rows", label: "ROWS", kind: "slider", min: 2, max: 5, step: 1 },
        { key: "hexRadius", label: "HEX SIZE", kind: "slider", min: 64, max: 165, step: 4, unit: "px" },
        { key: "gap", label: "GAP", kind: "slider", min: 2, max: 28, step: 2, unit: "px" },
        { key: "curve", label: "CURVE", kind: "pick", options: [{ v: "flat", t: "FLAT" }, { v: "arc", t: "ARC" }, { v: "wave", t: "WAVE" }] },
        { key: "lens", label: "LENS ZOOM", kind: "pick", options: [{ v: true, t: "ON" }, { v: false, t: "OFF" }] },
        { key: "lensRadius", label: "LENS R", kind: "slider", min: 100, max: 320, step: 10, unit: "px" },
        { key: "twist", label: "TWIST", kind: "slider", min: -16, max: 16, step: 1, unit: "°" }
    ],
    wall: [
        { key: "cols", label: "COLS", kind: "slider", min: 3, max: 8, step: 1 },
        { key: "rows", label: "ROWS", kind: "slider", min: 2, max: 5, step: 1 },
        { key: "gap", label: "GAP", kind: "slider", min: 4, max: 30, step: 2, unit: "px" },
        { key: "cornerRadius", label: "RADIUS", kind: "slider", min: 0, max: 24, step: 2, unit: "px" },
        { key: "cylinderBend", label: "CYLINDER", kind: "slider", min: 0, max: 0.75, step: 0.05 },
        { key: "flowWave", label: "WAVE", kind: "slider", min: 0, max: 0.5, step: 0.04 },
        { key: "selectedScale", label: "FOCUS POP", kind: "slider", min: 1.0, max: 1.24, step: 0.02 }
    ],
    sandy: [
        { key: "count", label: "COUNT", kind: "slider", min: 5, max: 15, step: 2 },
        { key: "sliceWidth", label: "SLICE W", kind: "slider", min: 90, max: 260, step: 5, unit: "px" },
        { key: "sliceHeight", label: "HEIGHT", kind: "slider", min: 200, max: 460, step: 10, unit: "px" },
        { key: "spacing", label: "SPREAD", kind: "slider", min: 56, max: 170, step: 4, unit: "px" },
        { key: "arc", label: "ARC", kind: "slider", min: 0, max: 1.2, step: 0.05 },
        { key: "waist", label: "WAIST", kind: "slider", min: 0, max: 0.65, step: 0.05 },
        { key: "fan", label: "FAN", kind: "slider", min: 0, max: 32, step: 2, unit: "°" },
        { key: "twist", label: "TWIST", kind: "slider", min: -1.0, max: 1.0, step: 0.05 }
    ],
    hand: [
        { key: "count", label: "CARDS", kind: "slider", min: 5, max: 13, step: 2 },
        { key: "cardWidth", label: "CARD W", kind: "slider", min: 180, max: 380, step: 10, unit: "px" },
        { key: "cardHeight", label: "CARD H", kind: "slider", min: 220, max: 480, step: 10, unit: "px" },
        { key: "spread", label: "SPREAD", kind: "slider", min: 48, max: 160, step: 4, unit: "px" },
        { key: "arch", label: "ARCH", kind: "slider", min: 10, max: 140, step: 4, unit: "px" },
        { key: "fanAngle", label: "FAN ARC", kind: "slider", min: 10, max: 60, step: 2, unit: "°" },
        { key: "cornerRadius", label: "RADIUS", kind: "slider", min: 0, max: 24, step: 2, unit: "px" }
    ],
    collection: [
        { key: "groupBy", label: "GROUP BY", kind: "pick", options: [{ v: "folder", t: "FOLDER" }, { v: "color", t: "COLOR" }] },
        { key: "cardSize", label: "STACK SIZE", kind: "slider", min: 150, max: 290, step: 10, unit: "px" },
        { key: "spacing", label: "GAP", kind: "slider", min: 10, max: 52, step: 2, unit: "px" },
        { key: "tilt", label: "STACK FAN", kind: "slider", min: 0, max: 18, step: 1, unit: "°" },
        { key: "cornerRadius", label: "RADIUS", kind: "slider", min: 0, max: 24, step: 2, unit: "px" }
    ]
}

function clamp(v, lo, hi) { return Math.max(lo, Math.min(hi, v)) }

function wrapIndex(i, n) {
    if (!(n > 0)) return -1
    return ((i % n) + n) % n
}

function cloneObj(o) {
    const out = {}
    if (!o) return out
    for (const k in o) out[k] = o[k]
    return out
}

function defaultFor(mode) { return cloneObj(DEFAULTS[mode] || DEFAULTS.depth) }

function mergeConfig(saved) {
    const out = {}
    for (const m in DEFAULTS) {
        out[m] = cloneObj(DEFAULTS[m])
        const src = saved && saved[m]
        if (!src || typeof src !== "object") continue
        const ctrls = CONTROLS[m] || []
        for (const k in src) {
            if (out[m][k] === undefined || src[k] === null || src[k] === undefined) continue
            const c = ctrls.find(x => x.key === k)
            if (c && c.kind === "slider") out[m][k] = clamp(Number(src[k]), c.min, c.max)
            else if (c && c.kind === "pick") {
                if (c.options.some(o => o.v === src[k])) out[m][k] = src[k]
            } else out[m][k] = src[k]
        }
    }
    return out
}

function importSkwdConfig(skwdJson) {
    const next = mergeConfig(null)
    if (!skwdJson || typeof skwdJson !== "object") return { cfg: next, activeMode: "" }
    let vals = null
    const outs = skwdJson.pickerLayouts && skwdJson.pickerLayouts.outputs
    if (outs && typeof outs === "object") {
        for (const k in outs) { if (outs[k] && outs[k].values) { vals = outs[k].values; break } }
    }
    if (!vals) return { cfg: next, activeMode: "" }
    const g = key => vals["components.wallpaperSelector." + key]
    const n = (key, m, ck) => {
        const raw = g(key)
        if (raw === null || raw === undefined || isNaN(Number(raw))) return
        const c = (CONTROLS[m] || []).find(x => x.key === ck)
        next[m][ck] = c ? clamp(Number(raw), c.min, c.max) : Number(raw)
    }
    n("visibleCount", "slices", "visibleCount"); n("sliceWidth", "slices", "sliceWidth"); n("expandedWidth", "slices", "expandedWidth")
    n("sliceHeight", "slices", "sliceHeight"); n("sliceSpacing", "slices", "spacing"); n("skewOffset", "slices", "skew")
    n("depthCount", "depth", "count"); n("depthWidthPx", "depth", "cardWidth"); n("depthHeight", "depth", "cardHeight")
    n("depthSpacingPx", "depth", "spacing"); n("depthFalloffFactor", "depth", "falloff"); n("depthSkew", "depth", "skew"); n("depthCornerAll", "depth", "cornerRadius")
    if (g("depthCornerStyle") === "chamfered") next.depth.cornerStyle = "chamfer"
    else if (g("depthCornerStyle") === "rounded" || g("depthCornerStyle") === "round") next.depth.cornerStyle = "round"
    n("hexCols", "hex", "cols"); n("hexRows", "hex", "rows"); n("hexRadius", "hex", "hexRadius"); n("hexGapX", "hex", "gap"); n("hexTwist", "hex", "twist")
    if (["flat", "arc", "wave"].includes(g("hexCurve"))) next.hex.curve = g("hexCurve")
    if (typeof g("hexLens") === "boolean") next.hex.lens = g("hexLens")
    n("hexLensRadius", "hex", "lensRadius")
    n("gridColumns", "wall", "cols"); n("gridRows", "wall", "rows"); n("gridGapX", "wall", "gap"); n("gridCornerRadius", "wall", "cornerRadius")
    n("gridCylinderBend", "wall", "cylinderBend"); n("gridFlowWave", "wall", "flowWave"); n("gridSelectedScale", "wall", "selectedScale")
    n("sandySliceWidth", "sandy", "sliceWidth"); n("sandySliceHeight", "sandy", "sliceHeight"); n("sandySpacing", "sandy", "spacing")
    n("sandyArc", "sandy", "arc"); n("sandyWaist", "sandy", "waist"); n("sandyFan", "sandy", "fan"); n("sandyTwist", "sandy", "twist")
    n("handCount", "hand", "count"); n("handCardWidth", "hand", "cardWidth"); n("handCardHeight", "hand", "cardHeight")
    n("handSpread", "hand", "spread"); n("handArch", "hand", "arch"); n("handFanAngle", "hand", "fanAngle"); n("handCornerRadius", "hand", "cornerRadius")
    n("collectionSize", "collection", "cardSize"); n("collectionSpacing", "collection", "spacing"); n("collectionTilt", "collection", "tilt")
    const dm = String(g("displayMode") || "")
    return { cfg: next, activeMode: MODES.includes(dm) ? dm : "" }
}

function slicesLayout(n, curPos, w, h, c) {
    if (!(n > 0) || !(w > 0 && h > 0)) return []
    const cnt = Math.max(3, Math.round(c.visibleCount || 9)), half = Math.floor(cnt / 2)
    const slW = clamp(c.sliceWidth || 88, 42, Math.max(48, w * 0.16)), exW = clamp(c.expandedWidth || 460, slW + 40, w * 0.62)
    const slH = clamp(c.sliceHeight || 420, 140, h - 24), gap = Number(c.spacing) || 10, skew = Number(c.skew) || 0
    const cr = Number(c.cornerRadius) || 0, cy = h * 0.5, cx = w * 0.5, base = Math.floor(curPos), frac = curPos - base
    const raw = []
    for (let s = -half; s <= half + 1; s++) {
        const d = s - frac
        if (Math.abs(d) > half + 0.85) continue
        const ad = Math.abs(d), foc = clamp(1 - ad, 0, 1)
        const cw = slW + (exW - slW) * foc, ch = slH * (1 - Math.min(0.24, ad * 0.045))
        raw.push({ slot: s, dataIdx: wrapIndex(base + s, n), d: d, ad: ad, foc: foc, w: cw, h: ch })
    }
    raw.sort((a, b) => a.d - b.d)
    // integrate widths symmetrically from d = 0 with parametric slant + center expansion
    const out = []
    for (let i = 0; i < raw.length; i++) {
        const it = raw[i], sign = it.d < 0 ? -1 : 1
        const px = cx + it.d * (slW + gap) + (it.d === 0 ? 0 : sign * (exW - slW) * 0.5 * clamp(it.ad, 0, 1)) - it.w * 0.5
        const fade = clamp(1 - Math.max(0, it.ad - (half - 0.5)), 0, 1)
        out.push({ slot: it.slot, dataIdx: it.dataIdx, x: px, y: cy - it.h * 0.5, w: it.w, h: it.h, z: 100 - Math.round(it.ad * 10), scale: 1, rotY: 0, rotZ: 0, skewPx: skew * (1 - it.foc * 0.55), opacity: fade * clamp(1 - it.ad * 0.08, 0.35, 1), dim: clamp(it.ad * 0.14, 0, 0.45), radius: cr, selected: it.ad < 0.35 })
    }
    return out
}

function depthLayout(n, curPos, w, h, c) {
    if (!(n > 0) || !(w > 0 && h > 0)) return []
    const cnt = Math.max(3, Math.round(c.count || 9)), half = Math.floor(cnt / 2)
    const cw = clamp(c.cardWidth || 440, 160, w * 0.62), ch = clamp(c.cardHeight || 280, 120, h - 28)
    const sp = clamp(c.spacing || 135, 40, w * 0.32), fall = clamp(c.falloff || 0.78, 0.45, 0.96), tilt = Number(c.skew) || 18
    const base = Math.floor(curPos), frac = curPos - base, cx = w * 0.5, cy = h * 0.5, out = []
    for (let s = -half; s <= half + 1; s++) {
        const d = s - frac, ad = Math.abs(d)
        if (ad > half + 0.85) continue
        const sc = Math.pow(fall, ad), x = cx + d * sp * Math.pow(0.92, ad * 0.5) - cw * 0.5
        const fade = clamp(1 - Math.max(0, ad - (half - 0.6)), 0, 1) * Math.pow(0.84, ad)
        out.push({ slot: s, dataIdx: wrapIndex(base + s, n), x: x, y: cy - ch * 0.5, w: cw, h: ch, z: 100 - Math.round(ad * 12), scale: sc, rotY: clamp(-d * tilt, -55, 55), rotZ: 0, skewPx: 0, opacity: fade, dim: clamp(ad * 0.16, 0, 0.52), radius: Number(c.cornerRadius) || 0, chamfer: c.cornerStyle !== "round", selected: ad < 0.35 })
    }
    return out
}

function hexLayout(n, curIdx, rowOffset, w, h, c, ptrX, ptrY, ptrOn) {
    if (!(n > 0) || !(w > 0 && h > 0)) return []
    const cols = Math.max(2, Math.round(c.cols || 7)), rows = Math.max(1, Math.round(c.rows || 3))
    const gap = Number(c.gap) || 10, maxR = Math.min((w - 40) / ((cols + 0.5) * 1.73205 + cols * 0.1), (h - 24) / (rows * 1.55 + 0.5))
    const R = clamp(c.hexRadius || 104, 42, Math.max(46, maxR)), hexW = Math.sqrt(3) * R, hexH = 2 * R
    const stepX = hexW + gap, stepY = R * 1.5 + gap * 0.866, gridW = (cols - 1) * stepX + hexW + (rows > 1 ? stepX * 0.5 : 0)
    const ox = (w - gridW) * 0.5, oy = (h - ((rows - 1) * stepY + hexH)) * 0.5, startIdx = Math.max(0, rowOffset) * cols
    const curve = c.curve || "flat", lensOn = c.lens !== false, lensR = Math.max(60, Number(c.lensRadius) || 190), twist = Number(c.twist) || 0
    const out = []
    for (let r = 0; r < rows; r++) {
        for (let col = 0; col < cols; col++) {
            const idx = startIdx + r * cols + col
            if (idx >= n) break
            const cx0 = ox + col * stepX + (r % 2 === 1 ? stepX * 0.5 : 0) + hexW * 0.5, cy0 = oy + r * stepY + hexH * 0.5
            const nx = gridW > 0 ? (cx0 - w * 0.5) / (gridW * 0.5) : 0
            const curveDy = curve === "arc" ? (nx * nx - 0.3) * R * 0.45 : curve === "wave" ? Math.sin(nx * 2.4 + r * 0.7) * R * 0.25 : 0
            let sc = idx === curIdx ? 1.1 : 1.0
            if (lensOn && ptrOn) { const dist = Math.hypot(cx0 - ptrX, cy0 + curveDy - ptrY); if (dist < lensR) sc += 0.22 * Math.cos((dist / lensR) * Math.PI * 0.5) }
            out.push({ slot: r * cols + col, dataIdx: idx, x: cx0 - hexW * 0.5, y: cy0 + curveDy - hexH * 0.5, w: hexW, h: hexH, z: idx === curIdx ? 90 : Math.round(sc * 20), scale: sc, rotY: 0, rotZ: twist * nx * 0.4, skewPx: 0, opacity: 1, dim: idx === curIdx ? 0 : 0.14, radius: 6, selected: idx === curIdx })
        }
    }
    return out
}

function wallLayout(n, curIdx, rowOffset, w, h, c) {
    if (!(n > 0) || !(w > 0 && h > 0)) return []
    const cols = Math.max(2, Math.round(c.cols || 5)), rows = Math.max(1, Math.round(c.rows || 3)), gap = Number(c.gap) || 12
    const cw = Math.max(96, Math.floor((w - 56 - gap * (cols - 1)) / cols)), ch = Math.max(64, Math.min(Math.round(cw * 9 / 16), Math.floor((h - 32 - gap * (rows - 1)) / rows)))
    const gridW = cols * cw + (cols - 1) * gap, gridH = rows * ch + (rows - 1) * gap, ox = (w - gridW) * 0.5, oy = (h - gridH) * 0.5
    const bend = Number(c.cylinderBend) || 0, wave = Number(c.flowWave) || 0, selPop = Number(c.selectedScale) || 1.08, cr = Number(c.cornerRadius) || 0
    const startIdx = Math.max(0, rowOffset) * cols, out = []
    for (let r = 0; r < rows; r++) {
        for (let col = 0; col < cols; col++) {
            const idx = startIdx + r * cols + col
            if (idx >= n) break
            const nx = cols > 1 ? ((col / (cols - 1)) * 2 - 1) : 0, sel = idx === curIdx
            const dy = Math.sin(nx * 2.5 + r * 0.9) * wave * 42 + (nx * nx) * bend * 26
            out.push({ slot: r * cols + col, dataIdx: idx, x: ox + col * (cw + gap), y: oy + r * (ch + gap) + dy, w: cw, h: ch, z: sel ? 90 : Math.round((1 - Math.abs(nx) * 0.4) * 30), scale: (sel ? selPop : 1.0) * (1 - Math.abs(nx) * bend * 0.18), rotY: -nx * bend * 46, rotZ: 0, skewPx: 0, opacity: clamp(1 - Math.abs(nx) * bend * 0.25, 0.55, 1), dim: sel ? 0 : Math.abs(nx) * 0.18, radius: cr, selected: sel })
        }
    }
    return out
}

function sandyLayout(n, curPos, w, h, c) {
    if (!(n > 0) || !(w > 0 && h > 0)) return []
    const cnt = Math.max(3, Math.round(c.count || 11)), half = Math.floor(cnt / 2)
    const cw = clamp(c.sliceWidth || 165, 64, w * 0.34), ch = clamp(c.sliceHeight || 330, 120, h - 40)
    const sp = clamp(c.spacing || 96, 40, w * 0.24), arc = Number(c.arc) || 0.55, waist = Number(c.waist) || 0.35, fan = Number(c.fan) || 14, twist = Number(c.twist) || 0.35
    const base = Math.floor(curPos), frac = curPos - base, cx = w * 0.5, cy = h * 0.5, out = []
    for (let s = -half; s <= half + 1; s++) {
        const d = s - frac, ad = Math.abs(d)
        if (ad > half + 0.85) continue
        const nd = d / Math.max(1, half), archY = Math.sin(nd * Math.PI * 0.85) * arc * 76
        const sc = (1 - waist * Math.min(1, Math.abs(nd)) * 0.55) * (ad < 0.4 ? 1.12 : 1.0)
        const fade = clamp(1 - Math.max(0, ad - (half - 0.6)), 0, 1) * clamp(1 - ad * 0.06, 0.45, 1)
        out.push({ slot: s, dataIdx: wrapIndex(base + s, n), x: cx + d * sp - cw * 0.5, y: cy + archY - ch * 0.5, w: cw, h: ch, z: 100 - Math.round(ad * 10), scale: sc, rotY: 0, rotZ: d * (fan / Math.max(1, half)) * 0.8, skewPx: Math.sin(nd * 1.4) * twist * 22, opacity: fade, dim: clamp(ad * 0.12, 0, 0.42), radius: 8, selected: ad < 0.35 })
    }
    return out
}

function handLayout(n, curPos, w, h, c) {
    if (!(n > 0) || !(w > 0 && h > 0)) return []
    const cnt = Math.max(3, Math.round(c.count || 9)), half = Math.floor(cnt / 2)
    const cw = clamp(c.cardWidth || 270, 120, w * 0.4), ch = clamp(c.cardHeight || 360, 150, h - 32)
    const sp = clamp(c.spread || 88, 34, w * 0.2), arch = Number(c.arch) || 72, fan = Number(c.fanAngle) || 34, cr = Number(c.cornerRadius) || 10
    const base = Math.floor(curPos), frac = curPos - base, cx = w * 0.5, baseY = h * 0.56, out = []
    for (let s = -half; s <= half + 1; s++) {
        const d = s - frac, ad = Math.abs(d)
        if (ad > half + 0.85) continue
        const nd = d / Math.max(1, half), sel = ad < 0.35
        const fade = clamp(1 - Math.max(0, ad - (half - 0.6)), 0, 1)
        out.push({ slot: s, dataIdx: wrapIndex(base + s, n), x: cx + d * sp - cw * 0.5, y: baseY + nd * nd * arch - ch * 0.5 - (sel ? 24 : 0), w: cw, h: ch, z: 100 - Math.round(ad * 10), scale: sel ? 1.08 : clamp(1 - ad * 0.03, 0.82, 1), rotY: 0, rotZ: nd * fan * 0.65, skewPx: 0, opacity: fade, dim: clamp(ad * 0.11, 0, 0.36), radius: cr, selected: sel })
    }
    return out
}

function buildCollections(items, stars, groupBy, wallRootDir, hslMap) {
    const groups = {}
    const rootPrefix = String(wallRootDir || "").replace(/\/+$/, "") + "/"
    if (Array.isArray(stars) && stars.length > 0 && Array.isArray(items)) {
        const starred = items.filter(it => !it.isRemote && stars.indexOf(it.path) >= 0)
        if (starred.length) groups["★ Starred"] = starred
    }
    const hueNames = ["Red", "Amber", "Green", "Teal", "Blue", "Violet", "Magenta"]
    for (let i = 0; i < (items || []).length; i++) {
        const it = items[i]
        let key = "Library"
        if (it.isRemote) key = "Wallhaven"
        else if (groupBy === "color" && hslMap && hslMap[it.path]) {
            const c = hslMap[it.path]
            key = (c[1] < 0.14 || c[2] < 0.08 || c[2] > 0.92) ? "Monochrome" : hueNames[Math.floor(((c[0] % 1) + 1) % 1 * hueNames.length)]
        } else {
            const p = String(it.path || "")
            const rel = rootPrefix.length > 1 && p.indexOf(rootPrefix) === 0 ? p.slice(rootPrefix.length) : p
            const slash = rel.indexOf("/")
            key = slash > 0 ? rel.slice(0, slash) : "Root"
        }
        if (!groups[key]) groups[key] = []
        groups[key].push(it)
    }
    const out = []
    for (const k in groups) {
        const arr = groups[k]
        out.push({ id: k, title: k, count: arr.length, items: arr, covers: arr.slice(0, 3) })
    }
    out.sort((a, b) => (a.id === "★ Starred" ? -1 : b.id === "★ Starred" ? 1 : b.count - a.count))
    return out
}
