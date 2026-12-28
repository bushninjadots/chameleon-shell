.pragma library

// Inkwell — pure helpers for the music player (modules/inkwell/): where it sits, how large everything is, the list's
// spacing, the ring, the big moments' timing, times and wording. Checked by tools/inkwell-check.mjs.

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

// ── size ── at rest a small round cover; open, a larger one beside its list. Lengths in px.
var MARGIN = 20                                   // the small cover, from the screen's edges
var DROP = 15                                     // the closed drop's radius
var GROWN = 26                                    // and while it is pointed at
var LINE = 392                                    // the slim line, from the cover's side to its end
var LINE_H = 52
var BOX = { w: 640, h: 360, x: 12, y: 10, dial: 104 }   // the lists at 480 (layout.inkwell.openSize)
var LOOSE = 110                                   // room beside the lists for the grains that fly
var STEP1 = 62, STEP2 = 48                        // from the middle row to its neighbours, and on from there
function restRadius(size) { return clamp(Number(size) || 150, 90, 260) / 3 }
function openScale(size) { return clamp(Number(size) || 480, 360, 520) / 480 }

// where everything lies in the window. spot: place(); r: the small cover's radius; k: openScale(); sw, sh: the screen
function layout(spot, r, k, sw, sh) {
    var o = { hand: spot.right ? -1 : 1 }
    o.lw = Math.max(160, Math.min(LINE, spot.middle ? sw / 2 - r - MARGIN : sw - 2 * MARGIN - 2 * r))
    var bw = Math.min(BOX.w * k, sw - 2 * BOX.x), bh = Math.min(BOX.h * k, sh - 2 * BOX.y)
    var line = MARGIN + 2 * r + o.lw + MARGIN
    o.w = Math.ceil(Math.min(sw, spot.middle ? Math.max(bw + 2 * LOOSE, 2 * (r + o.lw + MARGIN)) : Math.max(bw + BOX.x + LOOSE, line)))
    o.h = Math.ceil(Math.min(sh, Math.max(bh + BOX.y + LOOSE, 2 * MARGIN + 2 * r)))
    o.x = spot.middle ? o.w / 2 : spot.right ? o.w - MARGIN - r : MARGIN + r
    o.y = spot.top ? MARGIN + r : o.h - MARGIN - r
    var bx = spot.middle ? (o.w - bw) / 2 : spot.right ? o.w - BOX.x - bw : BOX.x
    o.box = { x: bx, y: spot.top ? BOX.y : o.h - BOX.y - bh, w: bw, h: bh }
    o.R = BOX.dial * Math.min(k, bh / BOX.h)
    o.ox = o.hand > 0 ? bx + o.R + 30 : bx + bw - o.R - 30
    o.oy = o.box.y + bh / 2 + 14
    o.rw = o.R + 34                               // the circle the rows follow
    o.vh = bh / 2 - 28                            // half the height rows are seen in
    return o
}

// a circle of the window, { x, y, r }, as a place on its screen (bars beside the window are not counted)
function onScreen(at, spot, lay, sw, sh) {
    return { x: at.x + (spot.middle ? (sw - lay.w) / 2 : spot.right ? sw - lay.w : 0), y: at.y + (spot.top ? 0 : sh - lay.h), r: at.r }
}

// ── the list ── rows follow the circle: how far row d is from the middle, where it starts, how clear and how big it is
function rowY(d) { var a = Math.abs(d); return (d < 0 ? -1 : 1) * (Math.min(a, 1) * STEP1 + Math.max(a - 1, 0) * STEP2) }
function rowX(y, rw) { return Math.sqrt(Math.max(0, rw * rw - y * y * 0.55)) }
function rowClear(d) { var a = Math.abs(d); return a < 1 ? mix(1, 0.62, a) : clamp(0.62 - (a - 1) * 0.34, 0, 1) }
function rowBig(d) { return smooth(0, 1, 1 - Math.abs(d)) }
// which row lies y px from the middle, as a step from the middle row
function rowAt(y) { var a = Math.abs(y); return a < STEP1 / 2 ? 0 : (y < 0 ? -1 : 1) * (1 + Math.max(0, Math.round((a - STEP1) / STEP2))) }

// ── ring ── the song so far, clockwise from the top
function ringFraction(dx, dy) { var a = Math.atan2(dx, -dy) / (Math.PI * 2); return a < 0 ? a + 1 : a }
// a drag over the top holds at the end it came from instead of wrapping round
function scrubStep(prev, next) {
    var p = clamp(Number(prev) || 0, 0, 1), n = clamp(Number(next) || 0, 0, 1)
    return n - p > 0.5 ? 0 : p - n > 0.5 ? 1 : n
}

// ── the record ── (InkwellPlatter) the cover turns while a song plays, and by hand
var SPIN = 60                                     // degrees a second: a turn in six seconds
var TURN = 30                                     // seconds of the song in one turn by hand
var FLING = 900                                   // as fast as a push makes it, degrees a second
// how far the hand went round the middle, from one point to the next, in degrees (clockwise: more than 0)
function swept(ax, ay, bx, by) { return Math.atan2(ax * by - ay * bx, ax * bx + ay * by) * 180 / Math.PI }
// its speed a moment later: it takes up speed, runs out and settles after a push alike
function spinNext(speed, goal, dt) { var n = goal + (speed - goal) * Math.exp(-2.2 * dt); return Math.abs(n - goal) < 0.6 ? goal : n }
// where a turn by hand leads: seconds into the song, never past its ends
function turnedTo(from, deg, len) { return clamp(from + deg / 360 * TURN, 0, Math.max(0, len)) }
// ── the pointer in the ink ── (InkwellStir) six marks [x, y, strength, direction] on the record, in radii from its middle
function noMarks() { var o = []; for (var i = 0; i < 6; i++) o.push([0, 0, 0, 0]); return o }
function turnedBack(x, y, deg) { var a = deg * Math.PI / 180, c = Math.cos(a), s = Math.sin(a); return [x * c + y * s, y * c - x * s] }
// a moment later: they all fade. The first goes along with a pointer at `to`, and leaves a mark behind it every so often.
function stirred(marks, to, dt) {
    var fade = Math.exp(-1.9 * dt), o = marks.map(function (m) { var k = m[2] * fade; return [m[0], m[1], k < 0.03 ? 0 : k, m[3]] })
    if (!to) return o
    var n = o[0], here = n[2] > 0, d = here ? Math.hypot(to[0] - n[0], to[1] - n[1]) : 0
    if (d > 0.004 && (o[1][2] <= 0 || Math.hypot(n[0] - o[1][0], n[1] - o[1][1]) > 0.26)) { o.pop(); o.splice(1, 0, n) }
    o[0] = [to[0], to[1], n[2] + (1 - n[2]) * (1 - Math.exp(-12 * dt)), d > 0.004 ? Math.atan2(to[1] - n[1], to[0] - n[0]) : n[3]]
    return o
}
function upright(deg) { var d = ((deg % 360) + 360) % 360; return d > 180 ? d - 360 : d }

// ── the turn ── (InkwellTurn) one picture goes grain by grain into a point, and the next one comes out of it.
// du: seconds; win: when the first begins and has gone, when the second begins and has come; amp, spin: how far the grains stray
var turns = {
    open: { du: 1.5, win: [0, 0.25, 0.10, 1], amp: 34, spin: 0.5 },
    close: { du: 1.2, win: [0, 0.80, 0.45, 1], amp: 34, spin: 0.5 },
    song: { du: 2.2, win: [0, 0.38, 0.60, 1], amp: 0, spin: 2.4 }        // amp: a tenth of the cover
}
function reach(ox, oy, w, h) { return Math.max(Math.hypot(ox, oy), Math.hypot(w - ox, oy), Math.hypot(ox, h - oy), Math.hypot(w - ox, h - oy)) }

// ── sound ── (modules/inkline)
function slice16(spec, from) { var o = []; for (var i = 0; i < 16; i++) o.push(clamp(Number((spec || [])[from + i]) || 0, 0, 1)); return o }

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
