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

// "rgb(r,g,b)" (IE.extractIconMask's accent) → a Qt color
function toColor(s, fallback) {
    var m = /^rgba?\((\d+),\s*(\d+),\s*(\d+)/.exec(String(s || ""))
    return m ? Qt.rgba(m[1] / 255, m[2] / 255, m[3] / 255, 1) : fallback
}

function xy(x, y) {
    var X = Math.max(0, Math.min(4095, Math.round(x) + 512)), Y = Math.max(0, Math.min(4095, Math.round(y) + 512))
    return "rgb(" + (X >> 4) + "," + (((X & 15) << 4) | (Y >> 8)) + "," + (Y & 255) + ")"
}

// the whole texture (seeds too: a repaint does not have to keep the canvas's old pixels)
function write(c, parts) {
    for (var i = 0; i < parts.length; i++) {
        var p = parts[i], x = (i % PER_ROW) * 5, y = Math.floor(i / PER_ROW)
        c.fillStyle = "rgb(" + q8(p.a) + "," + q8((p.lane + 1) / 2) + "," + q8((p.j + 1.5) / 3) + ")"; c.fillRect(x, y, 1, 1)
        c.fillStyle = "rgb(" + q8(p.s) + "," + q8(p.o) + "," + (p.spread > 0.1 ? 255 : 0) + ")"; c.fillRect(x + 1, y, 1, 1)
        if (p.airborne) continue
        c.fillStyle = xy(p.ox, p.oy); c.fillRect(x + 2, y, 1, 1)
        c.fillStyle = xy(p.dx, p.dy); c.fillRect(x + 3, y, 1, 1)
        c.fillStyle = p.color || "rgb(0,0,0)"; c.fillRect(x + 4, y, 1, 1)
    }
}
