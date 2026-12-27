.pragma library

// OverviewInkMarks.js — packs the overview's curves and dots into the bytes shaders/overview-ink.vert reads (the layout
// is described there). `sheet` keeps the last bytes, so a tick that moves nothing writes and draws nothing.

var W = 128, H = 24, CURVES = 64, DOTS = 640, DOT0 = CURVES * 32   // DOT0: the byte of the first dot

function sheet() {
    return { old: new Uint8Array(W * H * 4), data: null, curves: 0, dots: 0, wasCurves: 0, wasDots: 0, changed: false }
}
function begin(s) { s.curves = 0; s.dots = 0; s.changed = false }

function _put(s, i, v) {
    if (s.old[i] === v) return
    s.old[i] = v; s.data[i] = v; s.changed = true
}
function _pos(s, i, v) {
    const n = Math.max(0, Math.min(65535, Math.round((v + 512) * 8)))
    _put(s, i, n >> 8); _put(s, i + 1, n & 255)
}
function _byte(v) { return Math.max(0, Math.min(255, Math.round(v))) }

// cv: { sx, sy, c1x, c1y, c2x, c2y, ex, ey }; rgb: [0..255 x 3]
function curve(s, cv, width, rgb, alpha) {
    if (s.curves >= CURVES || !(alpha > 0)) return
    const i = s.curves++ * 32
    _pos(s, i, cv.sx); _put(s, i + 2, _byte(alpha * 255))
    _pos(s, i + 4, cv.sy); _put(s, i + 6, _byte(width * 32))
    _pos(s, i + 8, cv.c1x); _put(s, i + 10, rgb[0])
    _pos(s, i + 12, cv.c1y); _put(s, i + 14, rgb[1])
    _pos(s, i + 16, cv.c2x); _put(s, i + 18, rgb[2])
    _pos(s, i + 20, cv.c2y); _pos(s, i + 24, cv.ex); _pos(s, i + 28, cv.ey)
}
// dx, dy: how far it came since the last tick, when that leaves a streak (up to 18 px)
function dot(s, x, y, r, rgb, alpha, dx, dy) {
    if (s.dots >= DOTS || !(alpha > 0)) return
    const i = DOT0 + s.dots++ * 16
    _pos(s, i, x); _put(s, i + 2, _byte(r * 32))
    _pos(s, i + 4, y); _put(s, i + 6, _byte(alpha * 255))
    _put(s, i + 8, rgb[0]); _put(s, i + 9, rgb[1]); _put(s, i + 10, rgb[2])
    _put(s, i + 12, _byte(128 + (dx || 0) * 7)); _put(s, i + 13, _byte(128 + (dy || 0) * 7))
}
// clears what the last tick drew beyond this one; true when there is something new to draw
function end(s) {
    for (let i = s.curves; i < s.wasCurves; i++) _put(s, i * 32 + 2, 0)
    for (let i = s.dots; i < s.wasDots; i++) _put(s, DOT0 + i * 16 + 6, 0)
    s.wasCurves = s.curves; s.wasDots = s.dots
    return s.changed
}
