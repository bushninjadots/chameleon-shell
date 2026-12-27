.pragma library
// InkformScreen — reads a small RGBA picture of the screen (InkformGround): how bright it is, and which colours it is made of.

function linear(v) { v /= 255; return v <= 0.04045 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4) }

// mean linear luminance of a part of it (0..1 each way)
function brightness(px, w, h, x, y, rw, rh) {
    if (!px || px.length < w * h * 4) return -1
    var sum = 0, n = 0
    for (var j = Math.floor(y * h); j < Math.min(h, Math.ceil((y + rh) * h)); j++)
        for (var i = Math.floor(x * w); i < Math.min(w, Math.ceil((x + rw) * w)); i++) {
            var k = (j * w + i) * 4
            sum += 0.2126 * linear(px[k]) + 0.7152 * linear(px[k + 1]) + 0.0722 * linear(px[k + 2]); n++
        }
    return n ? sum / n : -1
}

// up to three colours it is really made of, the strongest first and each of another hue; [] on a grey screen
function colours(px, w, h) {
    var bins = [], out = []
    for (var b = 0; b < 12; b++) bins.push({ n: 0, r: 0, g: 0, b: 0, hue: b })
    if (!px || px.length < w * h * 4) return out
    for (var k = 0; k < w * h * 4; k += 4) {
        var r = px[k] / 255, g = px[k + 1] / 255, bl = px[k + 2] / 255
        var hi = Math.max(r, g, bl), c = hi - Math.min(r, g, bl)
        if (c < 0.10) continue
        var hue = hi === r ? ((g - bl) / c + 6) % 6 : hi === g ? (bl - r) / c + 2 : (r - g) / c + 4
        var at = bins[Math.floor(hue * 2) % 12]
        at.n += c; at.r += r * c; at.g += g * c; at.b += bl * c
    }
    bins.sort(function (p, q) { return q.n - p.n })
    for (var i = 0; i < bins.length && out.length < 3; i++) {
        var q = bins[i]
        if (q.n < w * h * 0.004) break
        if (out.every(function (o) { var d = Math.abs(o.hue - q.hue); return Math.min(d, 12 - d) > 1 })) out.push({ hue: q.hue, r: q.r / q.n, g: q.g / q.n, b: q.b / q.n })
    }
    return out
}
