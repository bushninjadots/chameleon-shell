.pragma library

// NotchSize — the one set of notch size limits and the keyboard/stepper sizing step, shared by the drag handles
// (PerimeterDrag.notchHandleUpdate) and the NotchToolbar steppers so both clamp a notch the same way.

function clamp(v, lo, hi) { return Math.max(lo, Math.min(hi, v)) }

// the frame-safe margin the overlay keeps notches clear of (bezel rim + its inner corner)
function safeMargin(bezelWidth, innerChamfer, innerRadius) {
    const bw = Number(bezelWidth) || 0
    return bw > 0 ? bw + Math.max(Number(innerChamfer) || 0, Number(innerRadius) || 0) + 8 : 12
}

function limits(barLen, margin) {
    const len = Math.max(240, Number(barLen) || 1920), m = Math.max(12, Number(margin) || 12)
    return { len: len, margin: m, minW: 80, maxW: Math.max(80, Math.min(len * 0.88, len - m * 2)), minD: 8, maxD: 96 }
}

// the notch as px numbers: centre along the bar, width, depth, slope (slope defaults to depth, as the bar draws it)
function read(notch, barLen) {
    const n = notch || {}, len = Math.max(240, Number(barLen) || 1920)
    const p = Number(n.pos), depth = Number(n.depth) || 24
    return { cx: p > 1 ? p : (Number.isFinite(p) ? p : 0.5) * len, width: Number(n.width) || 260, depth: depth,
             slope: Number(n.slope !== undefined ? n.slope : depth) || 0 }
}

// field: "width" | "depth" | "slope" | "pos"; delta in px. Width grows about the centre; every value is clamped and
// the centre is pulled back in when a wider notch would cross the bar's safe ends. Returns a patch for the notch.
function step(notch, field, delta, barLen, margin) {
    const L = limits(barLen, margin), v = read(notch, L.len), d = Number(delta) || 0
    let cx = v.cx, w = clamp(v.width, L.minW, L.maxW), depth = clamp(v.depth, L.minD, L.maxD), slope = v.slope
    if (field === "width") w = clamp(Math.round(w + d), L.minW, L.maxW)
    else if (field === "depth") depth = clamp(Math.round(depth + d), L.minD, L.maxD)
    else if (field === "slope") slope = slope + d
    else if (field === "pos") cx = cx + d
    cx = clamp(cx, w / 2 + L.margin, L.len - w / 2 - L.margin)
    slope = clamp(Math.round(slope), 0, Math.floor(w * 0.45))
    return { pos: Math.round((cx / L.len) * 10000) / 10000, width: Math.round(w), depth: Math.round(depth), slope: slope }
}
