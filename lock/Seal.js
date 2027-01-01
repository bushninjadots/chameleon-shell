.pragma library
// Seal — what the lock's ink is doing (lock/InkSeal.qml steps it, inkseal-*.vert draw it). Pure: no Qt, so
// tools/inkseal-check.mjs can run it. The ink is told how many letters there are, never which.

var EVENTS = 12          // the shader's three matrices
var POUR = 720, COVER = 480, SWAP = 520, FORM = 880, DROP = 175

function make(seed) {
    return { now: 0, seed: seed || 1, len: 0, level: 0, amounts: [], events: [], lean: 0, leanV: 0, landed: -1e9,
             mode: "idle", check: 0, spin: 0, ok: 0, bad: 0, rest: 0, resting: false, burstAt: -1e9, burstLevel: 0,
             formAt: -1e9, swapAt: -1e9, sharp: 1, face: 1, pour: "", pourAt: 0, phase: 1, veiled: false }
}
function rnd(s) { s.seed = (s.seed * 1103515245 + 12345) % 2147483648; return s.seed / 2147483648 }
function clamp(v, a, b) { return v < a ? a : v > b ? b : v }

function push(s, from, to, kind) {
    if (to - from < 1e-6) return
    s.events.push({ from: from, to: to, at: s.now, kind: kind })
    if (s.events.length > EVENTS) s.events.shift()
}
// Uneven amounts, and never quite full: the level doesn't say how many letters were typed
function setLen(s, n) {
    while (s.len < n) {
        var add = (1 - s.level) * (0.1 + rnd(s) * 0.13), x = (rnd(s) - 0.5) * 0.95
        s.amounts.push(add); s.len++
        push(s, s.level, s.level + add, x)
        s.level += add
        s.landed = s.now + DROP
        s.leanV += (rnd(s) < 0.5 ? -1 : 1) * (0.5 + rnd(s) * 0.5)
    }
    if (n < s.len) {
        var was = s.level
        while (s.len > n) { s.level -= s.amounts.pop(); s.len-- }
        if (!s.len) s.level = 0
        push(s, s.level, was, 10)
    }
}
function empty(s) { s.len = 0; s.level = 0; s.amounts = [] }
// idle | check | bad | ok
function setMode(s, mode) {
    if (mode === s.mode) return
    if (mode === "check") { push(s, s.level, 1, 20 + s.level); s.level = 1 }
    else if (mode === "bad") { s.burstAt = s.now; s.burstLevel = s.level; empty(s); s.events = [] }
    else if (mode === "ok") { push(s, s.level, 1, 20 + s.level); s.level = 1 }
    else if (s.mode === "check") { push(s, 0, s.level, 10); empty(s) }   // another question, or cancelled: the ring empties
    s.mode = mode
}
function begin(s, covering) { s.formAt = s.now; s.sharp = 0; if (covering) { s.face = 0; pour(s, "cover") } }
function pour(s, kind) { s.pour = kind; s.pourAt = s.now; s.phase = rnd(s) * 9 }

function ease(v, to, rate, dt) { var n = v + (to - v) * (1 - Math.exp(-dt * rate)); return Math.abs(n - to) < 0.004 ? to : n }
// dt in seconds. still: no motion at all (reduced motion, no graphics card). Returns true while anything moves.
function step(s, dt, still) {
    s.now += dt * 1000
    var bad = s.mode === "bad", face = s.mode !== "ok" && !(s.pour === "cover" && s.now - s.pourAt < COVER * 0.75) && !s.veiled ? 1 : 0
    if (still) {
        s.events = []; s.lean = s.leanV = 0; s.burstAt = s.formAt = s.swapAt = s.landed = -1e9
        s.bad = bad ? 1 : 0; s.ok = s.mode === "ok" ? 1 : 0; s.check = 0; s.rest = s.resting ? 1 : 0; s.sharp = 1; s.face = 1; s.pour = ""
        return false
    }
    s.bad = ease(s.bad, bad ? 1 : 0, bad ? 26 : 9, dt); s.ok = ease(s.ok, s.mode === "ok" ? 1 : 0, 24, dt)
    s.check = ease(s.check, s.mode === "check" ? 1 : 0, 10, dt); s.rest = ease(s.rest, s.resting ? 1 : 0, s.resting ? 4.6 : 14, dt)
    s.face = ease(s.face, face, face ? 9 : 26, dt)
    if (s.check > 0) s.spin = (s.spin + dt * 7.5) % (2 * Math.PI)
    s.leanV += (-s.lean * 170 - s.leanV * 7) * dt; s.lean += s.leanV * dt
    if (Math.abs(s.lean) + Math.abs(s.leanV) < 0.004) s.lean = s.leanV = 0
    s.events = s.events.filter(function (e) { return s.now - e.at < 900 })
    var inkMoves = s.now - s.formAt < FORM || s.now - s.swapAt < SWAP || scatter(s) > 0 || s.pour !== "" || s.mode === "ok"
    s.sharp = inkMoves ? 0 : ease(s.sharp, 1, 8, dt)
    return inkMoves || s.sharp < 1 || s.events.length > 0 || s.lean !== 0 || s.leanV !== 0 || s.check > 0 || s.face !== face
        || s.bad !== (bad ? 1 : 0) || s.rest !== (s.resting ? 1 : 0) || s.now - s.burstAt < 900
}
function scatter(s) {
    var v = (s.now - s.burstAt) / 620
    if (v < 0 || v >= 1) return 0
    if (v < 0.16) return 1 - Math.pow(1 - v / 0.16, 2)
    var w = (v - 0.16) / 0.84
    return 1 - w * w * (3 - 2 * w)
}
function pourAmount(s) { return s.pour ? clamp((s.now - s.pourAt) / (s.pour === "cover" ? COVER : POUR), 0, 1) : 0 }
// 16 numbers, row by row, for one of the shader's three matrices
function matrix(s, n) {
    var out = []
    for (var i = n * 4; i < n * 4 + 4; i++) { var e = s.events[i]; out.push(e ? e.from : 0, e ? e.to : 0, e ? s.now - e.at : 0, e ? e.kind : 0) }
    return out
}
// what the reader's message is about: a finger gets a picture
function wantsFinger(text) { return /finger|swipe|touch/i.test(String(text || "")) }
// Caps Lock can't be asked for, but a letter shows it: upper case without Shift, or lower case with it
function capsFrom(text, shift, was) {
    if (String(text).length !== 1 || text.toLowerCase() === text.toUpperCase()) return was
    return (text === text.toUpperCase()) !== shift
}
// "10:41 PM" is shown as a big 10:41 and a small PM
var SMALL = 0.42
function split(text) { var m = /^(.*\S)\s+([AaPp][Mm])$/.exec(text); return m ? [m[1], m[2]] : [text, ""] }
// where everything goes on a screen of this size
function layout(w, h, text) {
    var r = Math.min(w * 0.41, h * 0.315), p = split(text), wide = p[0].length * 0.6 + (p[1] ? 0.14 + p[1].length * 0.6 * SMALL : 0)
    return { r: r, cx: w / 2, cy: Math.max(r + 34, h * 0.415), font: r * 1.62 / Math.max(3, wide), thick: r * 0.092 }
}

// The time in a clock format that may hold the date as well: "ddd d MMM  HH:mm" -> "HH:mm". One without hours stays as it is.
function timeOnly(format) {
    // words in quotes are no part of it, unless they stand inside: HH'h'mm
    var f = String(format || ""), bare = f.replace(/'[^']*'/g, function (q) { return q.replace(/./g, "_") })
    var m = /[Hh][^dMy]*[msPp]/.exec(bare) || /[Hh]+/.exec(bare)
    return m ? f.slice(m.index, m.index + m[0].length) : f
}
