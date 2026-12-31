.pragma library

// NotchFit — the single source for the effective (animated) notch list and the rectangle its content may use.
// Pure functions: no QML imports, so tools/notch-fit-check.mjs can exercise them without a compositor.
// A notch is { pos, width, depth, slope, radius } and may be a fraction (pos <= 1) or an absolute x.

function clamp(v, a, b) { return Math.max(a, Math.min(b, v)) }

function bay(notch, boxWidth) {
    const n = notch || {}
    const w = Math.max(0, Number(n.width) || 0)
    const depth = Math.max(0, Number(n.depth) || 0)
    const pos = n.pos !== undefined ? Number(n.pos) : 0.5
    const cx = pos > 1 ? pos : pos * boxWidth
    const x0 = clamp(cx - w / 2, 0, boxWidth)
    const x1 = clamp(cx + w / 2, 0, boxWidth)
    const slope = clamp(Number(n.slope !== undefined ? n.slope : depth) || 0, 0, (x1 - x0) * 0.45)
    const radius = Math.max(0, Number(n.radius) || 0)
    return { x0: x0, x1: x1, width: x1 - x0, depth: depth, slope: slope, radius: radius, cx: cx }
}

// progress 0..1 through the configured behavior; mirrors the legacy DynamicBar mapping exactly.
function effective(base, progress, behavior, extDepth, extWidth) {
    const p = clamp(Number(progress) || 0, 0, 1)
    const extD = Math.max(8, Number(extDepth) || 22)
    // extendWidth=0 is a valid "grow depth only" setting; do not turn it into the default 140
    const extW = extWidth !== undefined && Number.isFinite(Number(extWidth)) ? Math.max(0, Number(extWidth)) : 140
    return (base || []).map(function (n) {
        const baseD = Number(n.depth) || 0
        const baseW = Number(n.width) || 0
        const baseS = Number(n.slope !== undefined ? n.slope : baseD) || 0
        let d = baseD, w = baseW, s = baseS
        if (behavior === "fold-in") {
            d = baseD * p
            s = baseS * p
            w = baseW * (0.72 + 0.28 * p)
        } else if (behavior === "fold-away") {
            const inv = 1 - p
            d = baseD * inv
            s = baseS * inv
        } else if (behavior === "extend") {
            d = baseD + extD * p
            s = baseS + Math.min(extD * 0.55, 14) * p
            w = baseW + extW * p
        }
        return Object.assign({}, n, { depth: d < 0.4 ? 0 : d, width: w, slope: s })
    })
}

// Notch ticker (NotchTicker.qml): grow toward base depth + tick.depth and at least tick.width, scaled by tick.p.
// Only ever grows, so an already opened bay keeps its size and a folded one comes back just enough for one line.
// tick.reach { p, x0, x1, boxW } (box frame): a popout's mouth the notch must hold on its floor (BarPopoutMath.notchReach);
// the notch's ends travel out to that span, one side or both, scaled by the popout's open progress
function withReach(r, reach) {
    const p = reach ? clamp(Number(reach.p) || 0, 0, 1) : 0, W = reach ? Number(reach.boxW) || 0 : 0
    if (p <= 0.001 || W <= 0) return r
    const pos = Number(r.pos), cx = pos > 1 ? pos : (isFinite(pos) ? pos : 0.5) * W
    const a0 = cx - r.width / 2, a1 = cx + r.width / 2
    const n0 = a0 + (Math.min(a0, Number(reach.x0)) - a0) * p, n1 = a1 + (Math.max(a1, Number(reach.x1)) - a1) * p
    const out = { pos: pos > 1 ? (n0 + n1) / 2 : (n0 + n1) / 2 / W, width: n1 - n0 }
    if (reach.run !== undefined) {   // a bar end left no room: slope and curve tighten to fit beside the mouth
        const run = Math.max(0, Number(reach.run) || 0), s = Number(r.slope) || 0, rd = Number(r.radius) || 0
        out.slope = s + (Math.min(s, run) - s) * p
        out.radius = rd + (Math.min(rd, run) - rd) * p
    }
    return Object.assign({}, r, out)
}

// tick.also: a second one on the same bay (the activity pop-up beside the ticker's line); the bay holds both
function withTick(r, n, tick) {
    if (tick && tick.also) return withTick(withTick(r, n, tick.also), n, Object.assign({}, tick, { also: null }))
    if (tick && tick.reach) return withReach(withTick(r, n, Object.assign({}, tick, { reach: null })), tick.reach)
    const p = tick ? clamp(Number(tick.p) || 0, 0, 1) : 0
    if (p <= 0.001) return r
    const baseD = Number(n.depth) || 0
    const baseS = Number(n.slope !== undefined ? n.slope : baseD) || 0
    const wantD = tick.totalDepth !== undefined
        ? Math.max(r.depth, Number(tick.totalDepth) || 0)
        : Math.max(r.depth, baseD + Math.max(0, Number(tick.depth) || 0))
    const wantW = Math.max(r.width, Number(tick.width) || 0)
    const wantS = Math.max(r.slope, baseS)
    const out = { depth: r.depth + (wantD - r.depth) * p, width: r.width + (wantW - r.width) * p, slope: r.slope + (wantS - r.slope) * p }
    const rad = Math.max(0, Number(r.radius) || 0)
    if (tick.radius > rad && rad > 0) out.radius = rad + (Number(tick.radius) - rad) * p   // a square or chamfered look stays one
    return Object.assign({}, r, out)
}

// Per-notch conditional geometry: auto-fits bay modules when a bay carries modules and respects per-bay behavior.
// tick (optional): the ticker's { p, depth, width, totalDepth? } for this bay, see withTick.
function effectiveBay(n, progress, fallbackBehavior, fallbackExtD, fallbackExtW, measuredContentW, tick) {
    if (!n) return n
    const beh = n.behavior ? n.behavior : (fallbackBehavior || "static")
    const baseD = Number(n.depth) || 0
    const baseW = Number(n.width) || 0
    const baseS = Number(n.slope !== undefined ? n.slope : baseD) || 0
    const baseR = Math.max(0, Number(n.radius) || 0)
    if (beh === "static") return withTick(Object.assign({}, n, { depth: baseD, width: baseW, slope: baseS }), n, tick)
    const hasMods = Array.isArray(n.modules) && n.modules.length > 0
    const cw = Math.max(0, Number(measuredContentW) || 0)
    const p = clamp(Number(progress) || 0, 0, 1)
    let d = baseD, w = baseW, s = baseS
    if (beh === "fold-in") {
        const targetD = hasMods ? Math.max(baseD, 32) : baseD
        const targetW = (hasMods && cw > 0) ? Math.max(baseW, cw + (baseS + baseR) * 2 + 28) : baseW
        d = targetD * p
        s = baseS * p
        w = targetW * (0.72 + 0.28 * p)
    } else if (beh === "fold-away") {
        const inv = 1 - p
        d = baseD * inv
        s = baseS * inv
    } else if (beh === "extend") {
        const extD = n.extendDepth !== undefined ? Math.max(6, Number(n.extendDepth) || 0)
            : (hasMods ? Math.max(18, 34 - baseD) : Math.max(8, Number(fallbackExtD) || 22))
        const extS = Math.min(extD * 0.5, 12)
        const targetS = baseS + extS
        const extW = n.extendWidth !== undefined ? Math.max(0, Number(n.extendWidth) || 0)
            : ((hasMods && cw > 0) ? Math.max(0, cw + (targetS + baseR) * 2 + 28 - baseW)
            : (fallbackExtW !== undefined && Number.isFinite(Number(fallbackExtW)) ? Math.max(0, Number(fallbackExtW)) : 140))
        d = baseD + extD * p
        s = baseS + extS * p
        w = baseW + extW * p
    }
    return withTick(Object.assign({}, n, { depth: d < 0.4 ? 0 : d, width: w, slope: s }), n, tick)
}

// Where content of contentW x contentH may live inside one bay. The horizontal inset is taken at the content
// band's far edge from the bar (the narrowest point of the trapezoid), so the row never crosses a shoulder.
// y centres the band in the bay; bottom bars mirror the same depth budget upward. roof: px of the bar over the bay that
// are free too, so the band is centred in the whole height of the piece instead of hanging under an empty strip.
function content(notch, boxWidth, barH, contentW, contentH, bottom, roof) {
    const b = bay(notch, boxWidth)
    const cw = Math.max(0, Number(contentW) || 0)
    const ch = Math.max(0, Number(contentH) || 0)
    const rf = Math.max(0, Number(roof) || 0), all = b.depth + rf
    const t0 = (all - ch) / 2 - rf
    const t1 = clamp(Math.max(0, t0) === t0 || rf > 0 ? t0 + ch : ch, 0, b.depth)
    const inset = b.slope * (b.depth > 0 ? clamp(t1 / b.depth, 0, 1) : 0) + b.radius + 2
    const left = b.x0 + inset
    const right = b.x1 - inset
    const innerW = Math.max(0, right - left)
    const w = Math.min(cw, innerW)
    const x = innerW > 0
        ? Math.max(left, Math.min(right - w, b.x0 + (b.x1 - b.x0 - w) / 2))
        : left
    const y = bottom
        ? Math.max(0, (all - ch) / 2)
        : barH - rf + Math.max(0, (all - ch) / 2)
    const compact = all < ch + 2
    return {
        x: x, y: y, width: w, height: Math.max(0, Math.min(ch, all - 2)),
        innerLeft: left, innerRight: right, innerWidth: innerW,
        overflow: cw > innerW + 0.5,
        // 12 px is the compact floor: the painted module content (label + 10 px meter) is vertically centred,
        // so a 10–14 px band keeps CPU/MEM readouts usable; below 12 px there is no honest row to show.
        compact: compact,
        visible: b.depth >= 12 && innerW >= 12,
        bay: b
    }
}

// Greedy whole-module fit: returns the leading keys whose measured width (or unknownW estimate) fits maxW.
// reserve leaves room for the +N badge without covering a shown module. A single module wider than the limit is
// not returned (hide it whole rather than slicing interactive content). A measured width of 0 is a folded module (no
// drives, silence): it costs neither room nor a gap.
function fittedKeys(keys, widths, maxW, spacing, reserve, unknownW) {
    const out = []
    const gap = Math.max(0, Number(spacing) || 0)
    const limit = Math.max(0, Number(maxW) - (Number(reserve) || 0))
    let used = 0, shown = 0
    for (const k of (keys || [])) {
        const known = widths && widths[k] !== undefined ? widths[k] : undefined
        const w = Math.max(0, Number(known !== undefined ? known : (unknownW || 0)) || 0)
        const add = w > 0 ? (shown ? gap : 0) + w : 0
        if (used + add > limit) break
        out.push(k)
        if (w > 0) shown++
        used += add
    }
    return out
}

// Where NotchTicker renders below (or above on bottom bars) any occupied resting bay band.
// Inset is evaluated at the ticker band's narrowest edge inside the sloped+filleted trapezoid.
function tickerBand(liveBay, occupiedDepth, lineH, barH, sidePad, bottom) {
    if (!liveBay) return { x: 0, y: 0, width: 0, height: 0, bandDepth: 0, inset: 0, visible: false }
    const occ = Math.max(0, Number(occupiedDepth) || 0)
    const bandDepth = Math.max(0, liveBay.depth - occ)
    const lh = Math.max(10, Number(lineH) || 16)
    const pad = Math.max(6, Number(sidePad) || 12)
    const localY = Math.max(0, (bandDepth - lh) / 2)
    const tFar = Math.min(liveBay.depth, bottom ? (liveBay.depth - localY) : (occ + localY + lh))
    const frac = liveBay.depth > 0 ? clamp(tFar / liveBay.depth, 0, 1) : 1
    const inset = liveBay.slope * frac + liveBay.radius + pad
    const x = liveBay.x0 + inset
    const w = Math.max(0, liveBay.x1 - liveBay.x0 - 2 * inset)
    const h = Math.max(0, Math.min(lh, bandDepth))
    const y = bottom ? localY : (barH + occ + localY)
    const visible = liveBay.depth >= lh + 2 && bandDepth >= lh * 0.7 && w >= 24
    return { x: x, y: y, width: w, height: h, bandDepth: bandDepth, inset: inset, visible: visible }
}

// The bays the bezel plate must cut, copied from the bar's live list. edge === "" keeps every bay (bottom
// bars); otherwise only bays on that plate edge (the top bar's notches hang from its bottom edge). Copies keep
// the plate path independent of the live notch objects.
function plateBays(notches, edge) {
    const out = []
    for (const n of (notches || [])) {
        if (edge && n.edge !== edge) continue
        if (!(Number(n.width) > 0) || !(Number(n.depth) > 0)) continue
        out.push({ edge: "bottom", pos: Number(n.pos), width: Number(n.width), depth: Number(n.depth),
                   slope: Number(n.slope !== undefined ? n.slope : n.depth), radius: Number(n.radius) || 0, curve: n.curve || "" })
    }
    return out
}
