.pragma library

// Inkwell — pure helpers for the music player (modules/inkwell/): where it sits, the outline of its body, the wheel's
// spacing, the signs its ink makes, times and wording. Checked by tools/inkwell-check.mjs.

function clamp(v, a, b) { return Math.max(a, Math.min(b, v)) }
function mix(a, b, t) { return a + (b - a) * t }
function smooth(a, b, v) { var t = clamp((v - a) / (b - a), 0, 1); return t * t * (3 - 2 * t) }
function approach(x, target, rate, dt) { return x + (target - x) * clamp(rate * dt, 0, 1) }

// ── place ── layout.inkwell.place: a corner, or the middle of the top or bottom edge
var places = ["top-left", "top", "top-right", "bottom-left", "bottom", "bottom-right"]
function place(value) {
    var s = places.indexOf(String(value || "")) >= 0 ? String(value) : "bottom-left"
    var right = s.indexOf("right") >= 0
    return { name: s, top: s.indexOf("top") === 0, left: s.indexOf("left") >= 0, right: right, middle: s === "top" || s === "bottom" }
}
var closedKinds = ["well", "drop", "hidden"]
function closedKind(value) { return closedKinds.indexOf(String(value || "")) >= 0 ? String(value) : "well" }

// ── size ── every length follows the big dial's radius
var MARGIN = 14                                   // from the screen's edge
var DROP = 15                                     // the closed drop's radius
var FIT = 0.87                                    // the dial's rim is thin: at this share of the set size the cover fills 2/3 of it
var SLIM = 0.62                                   // open, a smaller dial: the length is in the neck
function openRadius(size) { return clamp(Number(size) || 480, 360, 520) / 2 * SLIM }
function restRadius(size) { return clamp(Number(size) || 150, 90, 260) / 2 * FIT }

// ── shape ── a big dial with one quarter cut out, a neck beside it and a small second dial at the far end. Lengths are
// shares of the big dial's radius, from its centre: y runs along the neck, x across it, the missing quarter at x > 0, y > 0.
// On the screen the neck points to `hand` (1 right, -1 left) and the quarter opens to `vs` (1 down, -1 up). A drop is only
// a circle: `cut` 0..1 is how much of the shape is there. Opened (`t` 0..1) the neck draws out long and thin; the dials keep their shape.
var RIM = 0.94                                    // the dial's rim between its raised plates
var GLASS = 0.78                                  // the cover
var BELOW = 2.77                                  // the far end
var FOOT = { x: -0.22, y: 2.32, glass: 0.31, r: 0.447 }
var NECK = { mid: -0.22, left: -0.84, right: 0.43, long: 2.6, back: 0.4, front: 0.86 }        // how much longer it gets, and what is left of its plates' width
var TUBE = { x: -0.22, top: 1.12, bottom: 1.74, w: 0.12, openTop: 2.8, openBottom: 3.72, openW: 0.085 }
var KEYS = { step: 0.225, first: 1.42, mute: 2.62, last: 4.2 }                                // the buttons on the open neck, in one line with the tube
var CARD = { u: 0.28, v: 0.3, tall: 214, wide: 580, chamfer: 30 }                            // the lists, a slim strip beside the neck
function cutAt(Rc) { return smooth(20, 38, Rc) }
function below(k, t) { return mix(1, BELOW + NECK.long * (t || 0), k) }
function along(y, t) { return y + NECK.long * (t || 0) * clamp((y - 1.5) / 0.2, 0, 1) }       // only the straight stretch gets longer
function thin(x, share, t) { return NECK.mid + (x - NECK.mid) * mix(1, share, t || 0) }
function footAt(t) { return along(FOOT.y, t) }
function tubeAt(t) { return { top: mix(TUBE.top, TUBE.openTop, t || 0), bottom: mix(TUBE.bottom, TUBE.openBottom, t || 0), w: mix(TUBE.w, TUBE.openW, t || 0) } }
function glassAt(k) { return mix(1 / 1.5, GLASS, k) }
// how far the lists' card reaches from the dial's centre along the neck (wide enough for all their names in one row), and across it
function cardFar(Rc, screenW) { return Math.min((Number(screenW) || 1920) - 2 * MARGIN - Rc, Math.max(below(1, 1) * Rc, CARD.u * Rc + CARD.wide)) }
function cardDeep(Rc) { return CARD.v * Rc + CARD.tall }
// the largest dial that leaves room for it all on a screen of this size
function fitRadius(Rc, w, h) { return Math.min(Rc, (w - 2 * MARGIN) / (1 + below(1, 1)), (h - 2 * MARGIN - 72 - CARD.tall) / (1 + CARD.v)) }

// an SVG path from steps: ["M"|"L", x, y], ["A", radius, sweep, x, y, large], ["P", radius, degrees] a line to a point of
// the dial, ["R", radius, degrees, large, back] along the dial to it. k draws in what stands out past the dial.
function trace(steps, cx, cy, Rc, k, hand, vs) {
    var back = hand * vs > 0, n = function (v) { return v.toFixed(2) }
    var P = function (x, y) { return n(cx + hand * (y > 1 ? 1 + (y - 1) * k : y) * Rc) + " " + n(cy + vs * x * Rc) }
    var A = function (r, sw, x, y, large) { return "A " + n(r * Rc) + " " + n(r * Rc) + " 0 " + (large ? 1 : 0) + " " + (back ? 1 - sw : sw) + " " + P(x, y) }
    var on = function (r, deg) { var a = deg * Math.PI / 180; return [r * Math.cos(a), r * Math.sin(a)] }
    return steps.map(function (q) {
        var p = q[0] === "P" || q[0] === "R" ? on(q[1], q[2]) : null
        if (q[0] === "P") return "L " + P(p[0], p[1])
        if (q[0] === "R") return A(q[1], q[4] ? 0 : 1, p[0], p[1], q[3])
        if (q[0] === "A") return A(q[1], q[2], q[3], q[4], q[5])
        return q[0] + " " + P(q[1], q[2])
    }).join(" ") + " Z"
}
function circle(cx, cy, r) { return trace([["M", 0, -1], ["A", 1, 1, 0, 1], ["A", 1, 1, 0, -1]], cx, cy, r, 1, 1, 1) }
// the plate behind the neck
function backPath(cx, cy, Rc, k, hand, vs, t) {
    return trace([[-0.76, 0.3], [-0.84, 0.44], [-0.84, 1.42], [-0.78, 1.5], [-0.78, 1.84], [-0.6, 2.02], [0.35, 2.02], [0.35, 1.92], [0.43, 1.84], [0.43, 0.8], [0.2, 0.5]]
        .map(function (p, i) { return [i ? "L" : "M", thin(p[0], NECK.back, t), along(p[1], t)] }), cx, cy, Rc, k, hand, vs)
}
// the big dial with its two raised plates, the inner neck and the foot, square at one corner
function frontPath(cx, cy, Rc, k, hand, vs, t) {
    if (k < 0.02) return circle(cx, cy, Rc)
    var f = FOOT, a = 215 * Math.PI / 180, end = along(BELOW, t), up = thin(-0.02, NECK.front, t), low = thin(-0.42, NECK.front, t)
    return trace([["M", 0.95, -0.2], ["L", 0.95, 0.5], ["L", up, 1.47], ["L", up, along(1.7, t)], ["L", 0.23, along(1.95, t)], ["L", 0.23, along(2.7, t)], ["L", 0.16, end], ["L", f.x, end],
        ["A", f.r, 1, f.x + f.r * Math.cos(a), footAt(t) + f.r * Math.sin(a), 0], ["L", low, along(1.86, t)], ["L", low, 1.24], ["L", -0.66, 1], ["P", RIM, 135],
        ["R", RIM, 184], ["P", 1, 188], ["R", 1, 230], ["P", RIM, 234], ["R", RIM, 266], ["P", 1, 270], ["R", 1, 308], ["P", RIM, 313], ["R", RIM, 346]], cx, cy, Rc, k, hand, vs)
}
// thin lines on the plates: the tube, the line from the hub down to it, ticks by the glass and round the foot
function marksPath(cx, cy, Rc, hand, vs, open) {
    var t = tubeAt(open), x = TUBE.x, w = t.w / 2, fy = footAt(open), o = trace([["M", x - w, t.top + w], ["A", w, 1, x + w, t.top + w], ["L", x + w, t.bottom - w], ["A", w, 1, x - w, t.bottom - w]], cx, cy, Rc, 1, hand, vs)
    var p = function (x, y) { return (cx + hand * y * Rc).toFixed(2) + " " + (cy + vs * x * Rc).toFixed(2) }
    var line = function (pts) { o += " M " + pts.map(function (q) { return p(q[0], q[1]) }).join(" L ") }
    if (!(open > 0.3)) { line([[0.13, 0.27], [0.13, 0.78], [x, 1.06], [x, t.top]]); line([[x, t.bottom], [x, fy - FOOT.glass - 0.02]]) }      // open, the buttons are there
    for (var i = 0; i < 9; i++) line([[0.03, 0.34 + i * 0.05], [i % 4 ? 0.055 : 0.08, 0.34 + i * 0.05]])
    for (var d = 150; d <= 330; d += 12) { var a = d * Math.PI / 180, r1 = 0.36, r2 = d % 36 === 6 ? 0.4 : 0.38; line([[FOOT.x + r1 * Math.cos(a), fy + r1 * Math.sin(a)], [FOOT.x + r2 * Math.cos(a), fy + r2 * Math.sin(a)]]) }
    return o
}
// the glass: three quarters of a circle round a whole hub (r: the cover's radius; HUB is in shares of it, as in the shaders)
var HUB = 0.335
function glassPath(cx, cy, r, k, hand, vs) {
    if (k < 0.5) return circle(cx, cy, r)
    return trace([["M", HUB, 0], ["L", 1, 0], ["A", 1, 0, 0, 1, 1], ["L", 0, HUB], ["A", HUB, 0, HUB, 0]], cx, cy, r, 1, hand, vs)
}
// the lists' card, e 0..1 out: a slim strip that starts by the hub and draws out along the neck, one long corner cut off
function cardPath(cx, cy, Rc, far, e, hand, vs) {
    var n = function (v) { return v.toFixed(2) }, r = 10, c = CARD.chamfer, a = CARD.v * Rc, u = CARD.u * Rc
    var U = mix(u + 3 * c, far, smooth(0, 0.8, e)), V = mix(a + 2 * c, cardDeep(Rc), e), sw = hand * vs > 0 ? 1 : 0
    var P = function (x, y) { return n(cx + hand * x) + " " + n(cy + vs * y) }
    return "M " + P(u, a + c / 2) + " L " + P(u + c / 2, a) + " L " + P(U - r, a) + " A " + r + " " + r + " 0 0 " + sw + " " + P(U, a + r) + " L " + P(U, V - c) + " L " + P(U - 1.6 * c, V)
        + " L " + P(u + r, V) + " A " + r + " " + r + " 0 0 " + sw + " " + P(u, V - r) + " Z"
}
// is a point (px from the dial's centre) on the body?
function onBody(dx, dy, Rc, k, hand, vs, t) {
    if (Math.hypot(dx, dy) < Rc + 4) return true
    var x = vs * dy / Rc, y = hand * dx / Rc
    if (k < 0.5 || y < 0) return false
    if (y < along(1.95, t)) return x > thin(NECK.left, NECK.back, t) && x < thin(NECK.right, NECK.back, t) || x > 0 && x < 0.95 && x + y < 1.45 || Math.hypot(x - FOOT.x, y - footAt(t)) < FOOT.r
    return Math.hypot(x - FOOT.x, y - footAt(t)) < FOOT.r + 0.02 || x > FOOT.x && x < 0.23 && y < along(BELOW, t)
}
// where the ink writes: text in the half of the glass that is whole; with the quarter open at the top, symbols to the side of it
function signAt(name, hand, vs) { return vs > 0 ? [-0.12 * hand, -0.43] : signs[name] ? [-0.43 * hand, -0.06] : [-0.08 * hand, 0.3] }

// ── the wheel ── rows follow the circle: how far row d is from the middle, and how big and clear it is
function rowY(d, step1, step2) { var a = Math.abs(d); return (d < 0 ? -1 : 1) * (Math.min(a, 1) * step1 + Math.max(a - 1, 0) * step2) }
function rowIn(y, Rc) { return Math.sqrt(Math.max(0, Rc * Rc - y * y)) - Rc }        // ≤ 0: how much nearer the circle's side is there
function rowScale(d) { var c = clamp(1 - Math.abs(d), 0, 1); return mix(0.72, 1, c * c * (3 - 2 * c)) }

// ── ring ── it runs clockwise round the three quarters that are there, from one side of the gap to the other
var SPAN = Math.PI * 1.5
function ringFrom(hand, vs) { return (hand > 0 ? vs > 0 ? 1 : 0 : vs > 0 ? 2 : 3) * Math.PI / 2 }
function ringAngle(f, hand, vs) { return ringFrom(hand, vs) + f * SPAN }
function inCut(dx, dy, hand, vs) { return hand * dx > 0 && vs * dy > 0 }
// in the missing quarter: the end that is nearer
function ringFraction(dx, dy, hand, vs) {
    var a = (Math.atan2(dy, dx) - ringFrom(hand, vs)) % (Math.PI * 2); if (a < -1e-9) a += Math.PI * 2
    return a <= SPAN + 1e-9 ? clamp(a / SPAN, 0, 1) : a < SPAN + Math.PI / 4 ? 1 : 0
}
// a drag across the gap holds at the end it came from instead of wrapping round
function scrubStep(prev, next) {
    var p = clamp(Number(prev) || 0, 0, 1), n = clamp(Number(next) || 0, 0, 1)
    return n - p > 0.5 ? 0 : p - n > 0.5 ? 1 : n
}

// ── sound ──
function slice16(spec, from) { var o = []; for (var i = 0; i < 16; i++) o.push(clamp(Number((spec || [])[from + i]) || 0, 0, 1)); return o }
function bass(spec) { var s = 0; for (var i = 0; i < 3; i++) s += Number((spec || [])[i]) || 0; return clamp(s / 3, 0, 1) }
function energy(spec) { var n = (spec || []).length, s = 0; for (var i = 0; i < n; i++) s += Number(spec[i]) || 0; return n ? clamp(s / n, 0, 1) : 0 }

// ── words ──
function pad2(n) { n = Math.max(0, Math.floor(Number(n) || 0)); return (n < 10 ? "0" : "") + n }
function fmt(sec) {
    var s = Math.max(0, Math.floor(Number(sec) || 0)), h = Math.floor(s / 3600), m = Math.floor((s % 3600) / 60)
    return (h > 0 ? h + ":" + pad2(m) : String(m)) + ":" + pad2(s % 60)
}
function count(n, one, many) { n = Math.max(0, Math.floor(Number(n) || 0)); return n + " " + (n === 1 ? one : many) }
function capital(s) { s = String(s || ""); return s.charAt(0).toUpperCase() + s.slice(1) }
function albumKey(t) { return String(t || "").toLowerCase().replace(/[^\p{L}\p{N}]+/gu, "") }
// releases the library does not have, newest first, at most n
function missingAlbums(all, owned, n) {
    var have = {}
    ;(owned || []).forEach(function (t) { have[albumKey(t)] = true })
    return (all || []).filter(function (a) { return a && a.title && !have[albumKey(a.title)] })
        .slice().sort(function (a, b) { return String(b.year || "").localeCompare(String(a.year || "")) }).slice(0, n)
}
function releaseTag(a) {
    var ty = capital((a || {}).type) || "Album", y = String((a || {}).year || "")
    if (/^ep$/i.test(ty)) ty = "EP"
    return y.length === 4 ? ty + ", " + y : ty
}
function firstSentence(t) {
    var s = String(t || "").replace(/\s+/g, " ").trim(), m = /^.{24,}?[.!?](?=\s|$)/.exec(s)
    return m ? m[0] : s
}
function lineAt(lines, pos) { var k = -1; for (var i = 0; i < (lines || []).length; i++) if (lines[i].t <= pos) k = i; else break; return k }

// the sleep timer's choices, in minutes: off, 15, 30, 60, the end of this song (-1)
var sleepSteps = [0, 15, 30, 60, -1]
function nextSleep(v) { return sleepSteps[(sleepSteps.indexOf(v) + 1) % sleepSteps.length] }

// ── signs ── drawn on a 24 grid; w: a stroke this wide, none: filled; k: how much of the well they take
var signs = {
    "#play": { k: 0.62, d: "M 8.4 4.6 L 8.4 17.4 L 18.6 11 Z" },
    "#heart": { k: 0.80, d: "M 12 20 C 12 20 3.6 14.6 3.6 9.2 C 3.6 6.4 5.6 4.6 7.9 4.6 C 9.9 4.6 11.3 5.8 12 7.4 C 12.7 5.8 14.1 4.6 16.1 4.6 C 18.4 4.6 20.4 6.4 20.4 9.2 C 20.4 14.6 12 20 12 20 Z" },
    "#mute": { k: 0.72, d: "M 3.4 9.4 L 7 9.4 L 12 5.4 L 12 18.6 L 7 14.6 L 3.4 14.6 Z M 14.9 9.2 L 16.1 8 L 18.3 10.2 L 20.5 8 L 21.7 9.2 L 19.5 11.4 L 21.7 13.6 L 20.5 14.8 L 18.3 12.6 L 16.1 14.8 L 14.9 13.6 L 17.1 11.4 Z" },
    "#shuffle": { k: 0.72, w: 1.7, d: "M 3.5 7.5 L 6.6 7.5 L 14.4 16.5 L 20 16.5 M 3.5 16.5 L 6.6 16.5 L 9 13.8 M 12.2 10 L 14.4 7.5 L 20 7.5 M 17.6 5 L 20.2 7.5 L 17.6 10 M 17.6 14 L 20.2 16.5 L 17.6 19" },
    "#inorder": { k: 0.66, w: 1.9, d: "M 4 12 L 19.4 12 M 14.4 7 L 19.6 12 L 14.4 17" },
    "#repeat": { k: 0.72, w: 1.7, d: "M 4.5 11.4 L 4.5 9.6 C 4.5 8 5.7 7 7.2 7 L 18.8 7 M 16.2 4.2 L 19 7 L 16.2 9.8 M 19.5 12.6 L 19.5 14.4 C 19.5 16 18.3 17 16.8 17 L 5.2 17 M 7.8 14.2 L 5 17 L 7.8 19.8" },
    "#repeatone": { k: 0.72, w: 1.7, d: "M 4.5 11.4 L 4.5 9.6 C 4.5 8 5.7 7 7.2 7 L 18.8 7 M 16.2 4.2 L 19 7 L 16.2 9.8 M 19.5 12.6 L 19.5 14.4 C 19.5 16 18.3 17 16.8 17 L 5.2 17 M 7.8 14.2 L 5 17 L 7.8 19.8 M 11 10.8 L 12.4 10 L 12.4 14.2" },
    "#moon": { k: 0.70, d: "M 19.6 14.6 C 16 16.2 11.4 14.6 9.6 11 C 8.4 8.6 8.6 6 9.8 3.8 C 5.8 4.8 3.2 8.4 3.6 12.6 C 4 17 7.8 20.4 12.2 20.2 C 15.6 20 18.4 17.8 19.6 14.6 Z" },
    "#fault": { k: 0.66, d: "M 10.5 3.6 L 13.5 3.6 L 13 14.4 L 11 14.4 Z M 12 16.8 C 13 16.8 13.7 17.5 13.7 18.5 C 13.7 19.5 13 20.2 12 20.2 C 11 20.2 10.3 19.5 10.3 18.5 C 10.3 17.5 11 16.8 12 16.8 Z" }
}
