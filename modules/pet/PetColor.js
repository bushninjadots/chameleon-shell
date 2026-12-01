.pragma library
// PetColor — keeps the wallpaper colour the pet picks up readable and still "ours" (25% theme tertiary mixed back).
// Colours are { r, g, b } in 0..1. Checked by tools/pet-check.mjs.

var S_MIN = 0.45, L_MIN = 0.45, L_MAX = 0.72, THEME_SHARE = 0.25, GREY = 0.08

function hsl(c) {
    var mx = Math.max(c.r, c.g, c.b), mn = Math.min(c.r, c.g, c.b), l = (mx + mn) / 2, d = mx - mn, h = 0, s = 0
    if (d > 1e-9) {
        s = d / (1 - Math.abs(2 * l - 1))
        if (mx === c.r) h = ((c.g - c.b) / d) % 6
        else if (mx === c.g) h = (c.b - c.r) / d + 2
        else h = (c.r - c.g) / d + 4
        h *= 60; if (h < 0) h += 360
    }
    return { h: h, s: s, l: l }
}
function rgb(h, s, l) {
    var C = (1 - Math.abs(2 * l - 1)) * s, X = C * (1 - Math.abs((h / 60) % 2 - 1)), m = l - C / 2, r = 0, g = 0, b = 0
    if (h < 60) { r = C; g = X } else if (h < 120) { r = X; g = C } else if (h < 180) { g = C; b = X }
    else if (h < 240) { g = X; b = C } else if (h < 300) { r = X; b = C } else { r = C; b = X }
    return { r: r + m, g: g + m, b: b + m }
}
function mix(a, b, t) { return { r: a.r + (b.r - a.r) * t, g: a.g + (b.g - a.g) * t, b: a.b + (b.b - a.b) * t } }

function readable(c, tertiary) {
    var p = hsl(c), t = hsl(tertiary)
    var h = p.s < GREY ? t.h : p.h                      // grey/black/white wallpaper: keep the theme hue
    var out = rgb(h, Math.max(S_MIN, p.s), Math.max(L_MIN, Math.min(L_MAX, p.l)))
    return mix(out, tertiary, THEME_SHARE)
}

function camo(c, surface, night) { return mix(c, surface, night ? 0.92 : 0.85) }
