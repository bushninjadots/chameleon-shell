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

// ── size ── every length follows the open body's radius
var MARGIN = 14                                   // from the screen's edge
var DROP = 15                                     // the closed drop's radius
function openRadius(size) { return clamp(Number(size) || 480, 360, 520) / 2 }
function restRadius(size) { return clamp(Number(size) || 150, 90, 260) / 2 }
function halfHeight(Rc) { return Math.round(Rc * 0.865) }
// how far the lists reach past the circle, on a screen this wide
function reach(Rc, screenW) { return Math.max(260, Math.min(480, (Number(screenW) || 1920) - 2 * Rc - 2 * MARGIN)) }

// the body: a circle, and the lists' panel growing out of one side with a fillet where they meet. e 0..1 is how far the
// panel is out; flip puts it on the left. An SVG path.
function bodyPath(cx, cy, Rc, ext, h, e, flip) {
    var s = flip ? -1 : 1, sweep = flip ? 0 : 1, n = function (v) { return v.toFixed(2) }
    var circle = "M " + n(cx - Rc) + " " + n(cy) + " A " + n(Rc) + " " + n(Rc) + " 0 1 1 " + n(cx + Rc) + " " + n(cy) + " A " + n(Rc) + " " + n(Rc) + " 0 1 1 " + n(cx - Rc) + " " + n(cy) + " Z"
    if (!(e > 0.004) || Rc < 40) return circle
    var f = Math.min(24, Rc * 0.12), r = 10, hh = h * (0.3 + 0.7 * smooth(0, 0.8, e)), X = Rc + ext * e
    var dx = Math.sqrt(Math.max(1, (Rc + f) * (Rc + f) - (hh + f) * (hh + f))), k = Rc / (Rc + f)
    if (X - r <= dx) return circle
    var P = function (x, y) { return n(cx + s * x) + " " + n(cy + y) }
    var A = function (rad, large, sw, x, y) { return " A " + n(rad) + " " + n(rad) + " 0 " + large + " " + (sw ? sweep : 1 - sweep) + " " + P(x, y) }
    return "M " + P(dx, -hh) + " L " + P(X - r, -hh) + A(r, 0, true, X, -hh + r) + " L " + P(X, hh - r) + A(r, 0, true, X - r, hh)
        + " L " + P(dx, hh) + A(f, 0, false, dx * k, (hh + f) * k) + A(Rc, 1, true, dx * k, -(hh + f) * k) + A(f, 0, false, dx, -hh) + " Z"
}

// ── the wheel ── rows follow the circle: how far row d is from the middle, and how big and clear it is
function rowY(d, step1, step2) { var a = Math.abs(d); return (d < 0 ? -1 : 1) * (Math.min(a, 1) * step1 + Math.max(a - 1, 0) * step2) }
function rowIn(y, Rc) { return Math.sqrt(Math.max(0, Rc * Rc - y * y)) - Rc }        // ≤ 0: how much nearer the circle's side is there
function rowScale(d) { var c = clamp(1 - Math.abs(d), 0, 1); return mix(0.72, 1, c * c * (3 - 2 * c)) }

// ── ring ──
function ringFraction(dx, dy) { var a = Math.atan2(dy, dx) + Math.PI / 2; if (a < 0) a += Math.PI * 2; return a / (Math.PI * 2) }
// a drag past 12 o'clock holds at the end it came from instead of wrapping round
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
