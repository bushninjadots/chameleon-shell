.pragma library
.import "Oklch.js" as Ok

// WallInk — the colours of a widget that lies straight on the wallpaper, made from the wallpaper right under it
// (WallZonesService.rectTint): its words nearly white or nearly black in the wallpaper's own hue, their shade the
// wallpaper's own dark, and accents with more of it. A grey wallpaper gives neutral ones. Checked by tools/wall-ink-check.mjs.

// cells: 0xRRGGBB, all of the wallpaper or a part of it. -> { a, b, c }: the middle of the colours, strong ones counting more
function middle(cells) {
    var a = 0, b = 0, all = 0
    for (var i = 0; i < cells.length; i++) {
        var n = Number(cells[i]) || 0
        var o = Ok.toOklch({ r: (n >> 16 & 255) / 255, g: (n >> 8 & 255) / 255, b: (n & 255) / 255 })
        var w = 0.02 + o.c, h = o.h * Math.PI / 180
        a += w * o.c * Math.cos(h); b += w * o.c * Math.sin(h); all += w
    }
    if (!all) return { a: 0, b: 0, c: 0 }
    a /= all; b /= all
    return { a: a, b: b, c: Math.sqrt(a * a + b * b) }
}

// the hue to write in: that of the part under the widget; where it has next to none, the whole wallpaper's comes in
function tint(under, whole) {
    var u = middle(under), k = Math.max(0, Math.min(1, u.c / 0.03)), w = k < 1 ? middle(whole) : u
    var a = u.a * k + w.a * (1 - k), b = u.b * k + w.b * (1 - k), h = Math.atan2(b, a) * 180 / Math.PI
    return { h: h < 0 ? h + 360 : h, c: Math.sqrt(a * a + b * b) }
}

// light: light words (on a dark ground or over their shade), else dark ones. -> { text, accent, second, shade }
function inks(t, light) {
    var c = Math.max(0, t.c)
    function at(l, most, share) { return Ok.fromOklch({ l: l, c: Math.min(most, c * share), h: t.h, a: 1 }) }
    return light ? { text: at(0.94, 0.07, 0.9), accent: at(0.8, 0.15, 2.2), second: at(0.7, 0.1, 1.4), shade: at(0.22, 0.07, 0.9) }
        : { text: at(0.24, 0.08, 0.9), accent: at(0.45, 0.16, 2.2), second: at(0.52, 0.1, 1.4), shade: at(0.96, 0.03, 0.4) }
}
