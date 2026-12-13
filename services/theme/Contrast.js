.pragma library

// Contrast — WCAG 2.x contrast for the token layer (services/Theme.qml): text roles keep >= 4.5:1 on every chassis
// surface (base / surface / elevated) whatever Matugen writes. Colours are plain { r, g, b } in 0..1 (Qt colours
// work too). Checked by tools/contrast-check.mjs.

function _lin(c) { return c <= 0.03928 ? c / 12.92 : Math.pow((c + 0.055) / 1.055, 2.4) }
function luminance(c) { return 0.2126 * _lin(c.r) + 0.7152 * _lin(c.g) + 0.0722 * _lin(c.b) }
function ratio(a, b) {
    var la = luminance(a), lb = luminance(b)
    return (Math.max(la, lb) + 0.05) / (Math.min(la, lb) + 0.05)
}
// fg at alpha a over an opaque bg
function blend(fg, a, bg) { return { r: fg.r * a + bg.r * (1 - a), g: fg.g * a + bg.g * (1 - a), b: fg.b * a + bg.b * (1 - a) } }

function worst(fg, bgs) {
    var w = Infinity
    for (var i = 0; i < bgs.length; i++) w = Math.min(w, ratio(fg, bgs[i]))
    return w
}

// Move fg toward white (dark backgrounds) or black (light ones) in small steps until it reaches `target` against
// every background, keeping its hue; returns fg unchanged when it already passes.
function floorColor(fg, bgs, target) {
    var t = target || 4.5
    var c = { r: fg.r, g: fg.g, b: fg.b }
    if (!bgs || !bgs.length || worst(c, bgs) >= t) return c
    var avg = 0
    for (var i = 0; i < bgs.length; i++) avg += luminance(bgs[i])
    var toward = avg / bgs.length < 0.18 ? 1 : 0          // dark chassis: lighten; light chassis: darken
    for (var s = 1; s <= 40; s++) {
        var k = s / 40
        var n = { r: c.r + (toward - c.r) * k, g: c.g + (toward - c.g) * k, b: c.b + (toward - c.b) * k }
        if (worst(n, bgs) >= t) return n
    }
    return { r: toward, g: toward, b: toward }
}

// the smallest alpha (>= minAlpha) at which fg over each bg reaches target; 1 when even opaque cannot
function floorAlpha(fg, minAlpha, bgs, target) {
    var t = target || 4.5
    for (var a = Math.max(0, minAlpha); a <= 1.0001; a += 0.01) {
        var ok = true
        for (var i = 0; i < bgs.length && ok; i++) ok = ratio(blend(fg, a, bgs[i]), bgs[i]) >= t
        if (ok) return Math.min(1, a)
    }
    return 1
}

function zoneScrimAlpha(mode, luma) {
    if (mode === "scrim") return 0.70
    if (mode === "auto") return Math.max(0, Math.min(0.68, (Number(luma) - 0.28) * 1.45))
    return 0.0
}

function zoneGlassFloor(mode, luma) { return Math.min(0.85, zoneScrimAlpha(mode, luma) * 1.06) }
