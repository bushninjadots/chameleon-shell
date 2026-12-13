.pragma library

// InkMotion — shared Inkform motion constants and reduced-motion-safe helpers.
// All durations route through Theme.animMs; never animate width/height/margins.

var OPEN_MS = 220
var CLOSE_MS = 160
var HOVER_MS = 140
var MORPH_MS = 240
var SCALE_CLOSED = 0.975

function clamp01(v) {
    var n = Number(v)
    return isFinite(n) ? Math.max(0, Math.min(1, n)) : 0
}

function duration(baseMs, animMsFn) {
    if (typeof animMsFn === "function") return animMsFn(baseMs)
    return Math.max(0, Math.round(Number(baseMs) || 0))
}

function scaleFor(openT, reduced) {
    if (reduced) return 1.0
    return SCALE_CLOSED + (1.0 - SCALE_CLOSED) * clamp01(openT)
}

function translateY(openT, dist, reduced) {
    if (reduced) return 0
    return (1.0 - clamp01(openT)) * (Number(dist) || 0)
}
