.pragma library
.import "./InkformEngine.js" as IE

// InkformGpu — the CPU half of the launcher field on the GPU (InkformGpuField + shaders/inkform-field.vert):
// particle seeds quantised to the bytes the shader reads, where each grain sits right now (the shader's own morph
// formula, for the next morph's origin), and the per-particle data texture (5 texels a particle, 32 a row):
//   0: a, lane, j   1: s, o, spread   2: morph origin   3: morph target   4: icon colour   (positions as 12 + 12 bits, +512)

var PER_ROW = 32
var TEX_W = 160
var TEX_H = 46        // ceil(1450 / 32)

function q8(v) { return Math.max(0, Math.min(255, Math.round(v * 255))) }

// seeds on the byte grid, so the CPU and the shader agree on every grain's ring home and thresholds
function quantize(parts) {
    for (var i = 0; i < parts.length; i++) {
        var p = parts[i]
        p.a = q8(p.a) / 255; p.s = Math.min(254, q8(p.s)) / 255; p.o = q8(p.o) / 255   // s < 1: it indexes word / icon points
        p.lane = q8((p.lane + 1) / 2) / 255 * 2 - 1
        p.j = q8((p.j + 1.5) / 3) / 255 * 3 - 1.5
    }
    return parts
}

// where a non-dust grain is drawn at `now` under morph state st { formed, hasIcon, start } (no pointer push)
function posAt(p, st, now, t, cx, cy, R) {
    if (!st || !st.start || !isFinite(p.ox)) return null
    var icon = st.hasIcon && p.o < 0.48
    var u = Math.min(1, Math.max(0, now - st.start) / (st.slow ? 1100 : (st.formed && !icon) ? IE.LETTER_MS : IE.GLYPH_MS))
    var ease = 1 - Math.pow(1 - u, 3)
    var tg = (icon || st.formed) ? [p.dx, p.dy] : IE.ringHome(p, cx, cy, R, t)
    var dist = Math.min(R, Math.hypot(tg[0] - p.ox, tg[1] - p.oy)), bend = Math.sin(Math.PI * u) * (p.a - 0.5) * dist * 0.24
    return [p.ox + (tg[0] - p.ox) * ease + bend, p.oy + (tg[1] - p.oy) * ease - bend * 0.6]
}

// every grain's place now, where its next morph starts; dust has none
function settle(parts, st, now, t, cx, cy, R) {
    for (var i = 0; i < parts.length; i++) {
        var at = parts[i].airborne ? null : posAt(parts[i], st, now, t, cx, cy, R)
        if (at) { parts[i].x = at[0]; parts[i].y = at[1] }
    }
}
// or anywhere in a W x H field
function scatter(parts, W, H) {
    for (var i = 0; i < parts.length; i++) {
        var p = parts[i]
        if (!p.airborne) { p.x = p.s * W; p.y = ((p.o * 7.3 + p.a) % 1) * H }
    }
}

// "rgb(r,g,b)" (IE.extractIconMask's accent) → a Qt color
function toColor(s, fallback) {
    var m = /^rgba?\((\d+),\s*(\d+),\s*(\d+)/.exec(String(s || ""))
    return m ? Qt.rgba(m[1] / 255, m[2] / 255, m[3] / 255, 1) : fallback
}

function put(d, i, r, g, b) { d[i] = r; d[i + 1] = g; d[i + 2] = b; d[i + 3] = 255 }
function putXY(d, i, x, y) {
    var X = Math.max(0, Math.min(4095, Math.round(x) + 512)), Y = Math.max(0, Math.min(4095, Math.round(y) + 512))
    put(d, i, X >> 4, ((X & 15) << 4) | (Y >> 8), Y & 255)
}
// "rgb(r,g,b)" as bytes; an icon has few colours, so each is read once per write
function bytesOf(s, seen) {
    if (seen[s]) return seen[s]
    var m = /^rgb\((\d+),(\d+),(\d+)\)$/.exec(s)
    return (seen[s] = m ? [+m[1], +m[2], +m[3]] : [0, 0, 0])
}

// the whole texture into d, the bytes of a TEX_W x TEX_H picture (setting bytes takes less than half the time of a
// fillRect per texel, and this runs for every morph)
function write(d, parts) {
    var seen = {}
    for (var i = 0; i < parts.length; i++) {
        var p = parts[i], at = (Math.floor(i / PER_ROW) * TEX_W + (i % PER_ROW) * 5) * 4
        put(d, at, q8(p.a), q8((p.lane + 1) / 2), q8((p.j + 1.5) / 3))
        put(d, at + 4, q8(p.s), q8(p.o), p.spread > 0.1 ? 255 : 0)
        if (p.airborne) continue
        putXY(d, at + 8, p.ox, p.oy)
        putXY(d, at + 12, p.dx, p.dy)
        var ink = p.color ? bytesOf(p.color, seen) : null
        put(d, at + 16, ink ? ink[0] : 0, ink ? ink[1] : 0, ink ? ink[2] : 0)
    }
}
