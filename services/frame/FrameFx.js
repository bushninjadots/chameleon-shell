.pragma library

// FrameFx — the sums behind the frame's own effects (components/FrameFx.qml): drops that break off, the reach toward the pointer,
// lightning, the song's spark, alert waves and the battery's level. No state and no Qt; tools/frame-fx-check.mjs tests this file.
// "opening" is the frame's opening [x0, y0, x1, y1]; a place on it is 0..1 clockwise from its top left corner, as in the shader.

function clamp(v, a, b) { return Math.max(a, Math.min(b, v)) }
function unit(v) { return clamp(Number(v) || 0, 0, 1) }
function smooth(v) { v = unit(v); return v * v * (3 - 2 * v) }
function loopLength(o) { return 2 * (o[2] - o[0] + o[3] - o[1]) }

// finds the beats in "onset" (a sudden rise in loudness, 0..1): hit is 0, and on the step a rise peaks how strong it was beside
// the strongest of the last seconds. So quiet music has heavy beats too, and a steady hum has none.
function hear(ear, onset, bass, dt) {
    var top = Math.max(onset, ear.top * Math.exp(-dt / 10)), falls = onset < ear.was - 0.002
    var hit = ear.rising && falls && ear.was > 0.1 && bass > 0.2 ? ear.was / Math.max(top, 0.12) : 0
    return { was: onset, top: top, rising: falls ? false : ear.rising || onset > ear.was + 0.002, hit: hit }
}

// the point at a place on the frame, and the way into the screen from there
function pointAt(o, place) {
    var w = o[2] - o[0], h = o[3] - o[1], d = (((place % 1) + 1) % 1) * 2 * (w + h)
    if (d < w) return { x: o[0] + d, y: o[1], nx: 0, ny: 1 }
    if ((d -= w) < h) return { x: o[2], y: o[1] + d, nx: -1, ny: 0 }
    if ((d -= h) < w) return { x: o[2] - d, y: o[3], nx: 0, ny: -1 }
    return { x: o[0], y: o[3] - (d - w), nx: 1, ny: 0 }
}

// the frame's nearest point to (x, y): its place and how far off it is (negative: on the frame itself)
function nearest(o, x, y) {
    var w = o[2] - o[0], h = o[3] - o[1], cx = clamp(x, o[0], o[2]) - o[0], cy = clamp(y, o[1], o[3]) - o[1]
    var sides = [[y - o[1], cx], [o[2] - x, w + cy], [o[3] - y, 2 * w + h - cx], [x - o[0], 2 * w + 2 * h - cy]]
    var best = sides[0]
    for (var i = 1; i < 4; i++) if (sides[i][0] < best[0]) best = sides[i]
    return { place: best[1] / (2 * (w + h)), off: best[0] }
}

// how high the frame rises toward something "off" px away: nothing out of range, and it stops just short of touching
function reachHeight(off, range, most) {
    if (off >= range || off < -60) return 0
    return Math.min(most * smooth(1 - Math.max(0, off) / range) * 1.6, most, Math.max(12, off * 0.82))
}

// a floating window's nearest side, as a point: its middle along the frame's edge
function windowPoint(o, w) {
    var gaps = [[w.y - o[1], w.x + w.w / 2, w.y], [o[2] - w.x - w.w, w.x + w.w, w.y + w.h / 2], [o[3] - w.y - w.h, w.x + w.w / 2, w.y + w.h], [w.x - o[0], w.x, w.y + w.h / 2]]
    var best = gaps[0]
    for (var i = 1; i < 4; i++) if (gaps[i][0] < best[0]) best = gaps[i]
    return { x: best[1], y: best[2] }
}

// a spring with a little overshoot: { v, s } value and speed; still at the end
function spring(now, target, dt, stiff, damp) {
    var v = now.v, s = now.s, n = Math.max(1, Math.ceil(dt / 0.012)), h = dt / n
    for (var i = 0; i < n; i++) { s += ((target - v) * stiff - s * damp) * h; v += s * h }
    if (Math.abs(target - v) < 0.3 && Math.abs(s) < 3) return { v: target, s: 0 }
    return { v: v, s: s }
}

// where drops leave: off the corners, where the edge between two of them has room
function dropPlace(o, r) {
    var w = o[2] - o[0], h = o[3] - o[1], all = 2 * (w + h), d = r * all, room = Math.min(w, h) * 0.24
    var from = 0, sides = [w, h, w, h]
    for (var i = 0; i < 4; i++) {
        if (d < from + sides[i] || i === 3) return (from + clamp(d - from, room, sides[i] - room)) / all
        from += sides[i]
    }
}

// a drop is thrown from inside the swollen edge and pulled back into it; "from" is the edge's height there
function newDrop(o, place, from, size, rnd) {
    var p = pointAt(o, place), r = 10 + size * 26 * (0.55 + 0.45 * rnd())
    return { x0: p.x, y0: p.y, nx: p.nx, ny: p.ny, from: from, r: r, off: from - r * 1.2, speed: 210 + 210 * size * (0.6 + 0.4 * rnd()), side: (rnd() - 0.5) * 46, slid: 0, age: 0 }
}
function stepDrop(d, dt) {
    var pull = 190 + 260 * smooth((d.age - 0.5) / 1.4)          // it hangs a moment, then the frame takes it back
    var n = Object.assign({}, d)
    n.age += dt; n.speed -= pull * dt; n.off += n.speed * dt; n.slid += n.side * dt * smooth(1 - n.age / 3)
    return n.speed < 0 && n.off < n.from - n.r * 1.3 ? null : n
}
function dropSpot(d) {
    var r = d.r * smooth(d.age / 0.18)
    return [d.x0 + d.nx * d.off + d.ny * d.slid, d.y0 + d.ny * d.off + d.nx * d.slid, r, Math.min(0.26, Math.abs(d.speed) / 1100)]
}

// two points of the frame a bolt joins: round a corner, or a stretch of one edge
function boltEnds(o, rnd) {
    var w = o[2] - o[0], h = o[3] - o[1], all = 2 * (w + h), corners = [0, w, w + h, 2 * w + h]
    var at = corners[Math.min(3, Math.floor(rnd() * 4))], a, b
    if (rnd() < 0.62) { a = at - (0.16 + rnd() * 0.26) * h; b = at + (0.16 + rnd() * 0.26) * h }
    else { var from = dropPlace(o, rnd()) * all, run = (0.16 + rnd() * 0.16) * h; a = from - run; b = from + run }
    var p = pointAt(o, a / all), q = pointAt(o, b / all)
    return [p.x, p.y, q.x, q.y]
}
// flicker of a strike, 0..1 over its life
function boltGlow(age, life, seed) {
    if (age >= life) return 0
    var beat = Math.floor(age * 22), n = Math.abs(Math.sin((beat + seed) * 12.9898) * 43758.5453) % 1
    return (age < 0.09 ? 1 : 0.35 + 0.65 * n) * Math.pow(1 - age / life, 0.7)
}

// an alert: two crests run from the far side of the frame to where it opens, meet there and sink
var WAVE_RUN = 0.95, WAVE_REST = 0.75
function wave(age) {
    if (age >= WAVE_RUN + WAVE_REST) return null
    if (age < WAVE_RUN) { var k = age / WAVE_RUN; return { off: 0.5 * (1 - k * k * (1.6 - 0.6 * k)), power: smooth(age / 0.2) } }
    var r = (age - WAVE_RUN) / WAVE_REST
    return { off: 0, power: Math.pow(1 - r, 1.5) * (1 + 0.8 * Math.sin(Math.min(1, r * 4) * Math.PI)) }
}

// how much of the frame is still lit, from the bottom up: all of it down to "from", none at an empty battery
function charge(pct, from) { return pct < 0 || pct >= from ? 1 : clamp(pct / from, 0, 1) }

// three colours of a cover (RGBA bytes): the strongest hues, well apart, light enough to glow; null when it has none
function inks(bytes) {
    var bins = [], i, b
    for (i = 0; i < 24; i++) bins.push({ n: 0, r: 0, g: 0, b: 0 })
    for (i = 0; i + 3 < bytes.length; i += 4) {
        var r = bytes[i] / 255, g = bytes[i + 1] / 255, bl = bytes[i + 2] / 255, hi = Math.max(r, g, bl), lo = Math.min(r, g, bl), c = hi - lo
        if (c < 0.09 || hi < 0.14) continue
        var hue = hi === r ? ((g - bl) / c + 6) % 6 : hi === g ? (bl - r) / c + 2 : (r - g) / c + 4
        b = bins[Math.min(23, Math.floor(hue * 4))]
        var weight = c * (0.4 + hi)
        b.n += weight; b.r += r * weight; b.g += g * weight; b.b += bl * weight
    }
    var order = bins.map(function (x, k) { return { k: k, n: x.n } }).filter(function (x) { return x.n > 0 }).sort(function (x, y) { return y.n - x.n })
    if (!order.length || order[0].n < bytes.length / 4 * 0.012) return null
    var picked = []
    for (i = 0; i < order.length && picked.length < 3; i++) {
        var k = order[i].k
        if (order[i].n > order[0].n * 0.05 && picked.every(function (p) { return Math.min(Math.abs(p - k), 24 - Math.abs(p - k)) >= 3 })) picked.push(k)
    }
    var out = picked.map(function (p) { b = bins[p]; return glowing(b.r / b.n, b.g / b.n, b.b / b.n) })
    while (out.length < 3) { var f = out[0]; out.push(out.length === 1 ? f.map(function (v) { return v + (1 - v) * 0.4 }) : f.map(function (v) { return v * 0.72 })) }
    return out
}
// the same hue, its strongest channel near full
function glowing(r, g, b) {
    var hi = Math.max(r, g, b, 0.001), k = Math.max(1, 0.92 / hi)
    return [r * k, g * k, b * k]
}
