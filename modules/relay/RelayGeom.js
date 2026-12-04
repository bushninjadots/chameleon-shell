.pragma library
// RelayGeom — pure geometry for the Overcast Relay console bar (pen.dev sandbox relaybar.js layout()):
// two hairline wings step down into a centre console whose floor dips into a V around the waveform.

function clamp(v, a, b) { return Math.max(a, Math.min(b, v)) }
// QML point when loaded by QML, a plain object under node (tools/relay-check.mjs)
function pt(x, y) { return typeof Qt !== "undefined" && Qt.point ? Qt.point(x, y) : { x: x, y: y } }

// { W, H, flip, cx, half, cL, cR, yW, yC, dip, sl } for a bar of width W and thickness H (PenBar relay: 72..130,
// default 94). The sandbox numbers (yW 12, yC 36, dip 50) are the 94 px case; extra thickness goes half above the
// wing, all of it above the console floor, so the meter banks and tags keep their 58 px under the floor.
// flip: bottom edge, every y is mirrored (fy / Y below) so the console hangs upward.
function frame(W, H, flip) {
    H = H || 94
    var cx = W / 2, half = clamp(W * 0.19, 210, 330), x = H - 94
    var yW = Math.round(Math.max(4, 12 + x * 0.5)), yC = Math.round(Math.max(yW + 10, 36 + x))
    return { W: W, H: H, flip: !!flip, cx: cx, half: half, cL: cx - half, cR: cx + half, yW: yW, yC: yC, dip: yC + 14, sl: 24 }
}
// mirrored y for a point / for the top of an item of height h
function fy(g, y) { return g.flip ? g.H - y : y }
function Y(g, y, h) { return g.flip ? g.H - y - (h || 0) : y }

function wingPoints(g) {
    var p = [
        { x: 0, y: g.yW }, { x: g.cL - g.sl, y: g.yW }, { x: g.cL, y: g.yC }, { x: g.cx - 40, y: g.yC },
        { x: g.cx - 22, y: g.dip }, { x: g.cx + 22, y: g.dip }, { x: g.cx + 40, y: g.yC }, { x: g.cR, y: g.yC },
        { x: g.cR + g.sl, y: g.yW }, { x: g.W, y: g.yW }
    ]
    for (var i = 0; i < p.length; i++) p[i].y = fy(g, p[i].y)
    return p
}
// the vertical console (left / right edge): the same wing, transposed. L = length along the edge, T = thickness,
// right = the bar hugs the right edge (cross offsets measured from it). Returns { L, T, right, cx, half, cL, cR, sl,
// cW, cC, dip } where cW / cC / dip are cross offsets from the screen edge (wing, console floor, dip).
function vframe(L, T, right) {
    var cx = L / 2, half = clamp(L * 0.18, 160, 240), cW = Math.round(clamp(T * 0.11, 8, 14))
    return { L: L, T: T, right: !!right, cx: cx, half: half, cL: cx - half, cR: cx + half, sl: 24, cW: cW, cC: cW + 16, dip: cW + 28 }
}
// cross offset c (from the screen edge) -> x inside the bar, for a point (w = 0) or the left of an item w wide
function vx(v, c, w) { return v.right ? v.T - c - (w || 0) : c }
function vwingPoints(v) {
    var g = { W: v.L, H: v.T, cx: v.cx, cL: v.cL, cR: v.cR, sl: v.sl, yW: v.cW, yC: v.cC, dip: v.dip, flip: false }
    var p = wingPoints(g), out = []
    for (var i = 0; i < p.length; i++) out.push({ x: vx(v, p[i].y), y: p[i].x })
    return out
}
// transposed waveform for the vertical dip (same sines, along y)
function vwave(v, t, amp, freq, speed) {
    var g = { cx: v.cx, yC: v.cC, H: v.T, flip: false }, w = wave(g, t, amp, freq, speed), out = []
    for (var i = 0; i < w.length; i++) out.push(pt(vx(v, w[i].y), w[i].x))
    return out
}

function svg(points) {
    var d = ""
    for (var i = 0; i < points.length; i++) d += (i ? "L" : "M") + points[i].x.toFixed(1) + " " + points[i].y.toFixed(1)
    return d
}

function length(points) {
    var l = 0
    for (var i = 1; i < points.length; i++) l += Math.hypot(points[i].x - points[i - 1].x, points[i].y - points[i - 1].y)
    return l
}

// dotted "shadow" under the console floor
function shadow(g) {
    var y = fy(g, g.yC + 26)
    return "M" + (g.cL + 4) + " " + y + "H" + (g.cx - 30) + "M" + (g.cx + 30) + " " + y + "H" + (g.cR - 4)
}

// vernier ticks hanging off both wings: every 10 px, 5 px long on each 100
function ticks(g) {
    var d = "", x, y = fy(g, g.yW), s = g.flip ? -1 : 1
    for (x = 0; x < g.cL - g.sl - 8; x += 10) d += "M" + x + " " + y + "v" + s * (x % 100 === 0 ? 5 : 2)
    for (x = g.W; x > g.cR + g.sl + 8; x -= 10) d += "M" + x + " " + y + "v" + s * ((g.W - x) % 100 === 0 ? 5 : 2)
    return d
}

// one waveform in the dip: 35 points between cx-34 and cx+34, sine under a half-sine envelope
// freq/speed: 14 / -9 (kick line) or 22 / +6 (mid line); amp 0 = flat
function wave(g, t, amp, freq, speed) {
    var pts = [], x0 = g.cx - 34, x1 = g.cx + 34, yc = fy(g, g.yC + 2)
    for (var i = 0; i <= 34; i++) {
        var u = i / 34
        pts.push(pt(x0 + (x1 - x0) * u, yc + Math.sin(u * freq + t * speed) * amp * Math.sin(u * Math.PI)))
    }
    return pts
}

// ring of radial ticks (sandbox tickRing): count ticks from 12 o'clock, every n-th one longer
function tickRing(cx, cy, r, count, len, every, longLen) {
    var d = ""
    for (var i = 0; i < count; i++) {
        var a = (i / count) * Math.PI * 2 - Math.PI / 2, l = i % every === 0 ? longLen : len
        d += "M" + (cx + Math.cos(a) * r).toFixed(2) + " " + (cy + Math.sin(a) * r).toFixed(2)
           + "L" + (cx + Math.cos(a) * (r - l)).toFixed(2) + " " + (cy + Math.sin(a) * (r - l)).toFixed(2)
    }
    return d
}

// day of year, 1-based (desk serial: YYYYDDD-H)
function dayOfYear(d) { return Math.floor((d - new Date(d.getFullYear(), 0, 0)) / 864e5) }

// sandbox bar state, by priority: critical (battery < 15 % and not charging) > focus (DND) > charging > playing > idle
function barState(s) {
    if (s.batteryPresent && !s.charging && s.battery >= 0 && s.battery < 0.15) return "critical"
    if (s.dnd) return "focus"
    if (s.charging) return "charging"
    if (s.playing) return "playing"
    return "idle"
}

function pad2(n) { n = Math.max(0, Math.floor(Number(n) || 0)); return n < 10 ? "0" + n : String(n) }

function fmtDuration(sec) {
    sec = Math.max(0, Math.round(Number(sec) || 0))
    var h = Math.floor(sec / 3600), m = Math.floor((sec % 3600) / 60)
    return h > 0 ? h + " H " + pad2(m) + " MIN" : m + " MIN"
}

function fmtRate(bps) {
    bps = Math.max(0, Number(bps) || 0)
    if (bps >= 1048576) return (bps / 1048576).toFixed(1) + " MB/S"
    if (bps >= 1024) return Math.round(bps / 1024) + " KB/S"
    return Math.round(bps) + " B/S"
}
