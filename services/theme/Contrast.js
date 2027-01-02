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

// c as words on a veil of itself (alpha a) over each bg: a chosen chip, a fault's well. Unchanged while it can be read.
function tintInk(c, a, bgs, target) {
    var on = bgs.map(function (b) { return blend(c, a, b) }), f = floorColor(c, on, target)
    return worst(f, on) > worst(c, on) ? f : { r: c.r, g: c.g, b: c.b }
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

// The fill of a glass drop (Plates.js), a button on see-through glass. Over a calm wall it is a light veil of the text colour;
// as the wall nears the text's lightness (inkLuma) it turns into a veil of the base, so small grey and amber words stay
// >= 4.5:1. lift: how much lighter it is made by the pointer. -> { r, g, b, a }
function glassDrop(text, base, inkLuma, lift) {
    var s = Math.max(0, Math.min(1, (Number(inkLuma) - 0.06) / 0.3)) || 0
    var up = 0.10 * (1 - s) + (lift || 0) * (1 - 0.5 * s), down = 0.80 * s
    var a = 1 - (1 - up) * (1 - down), t = a > 0 ? up / a : 0
    return { r: base.r + (text.r - base.r) * t, g: base.g + (text.g - base.g) * t, b: base.b + (text.b - base.b) * t, a: a }
}

// Estimate the background behind a desktop widget from the zone's linear luminance.
// Composite in sRGB, matching the shell. Never change the user's fill or opacity.
function widgetBackground(luma, fill) {
    var v = luma <= 0.0031308 ? 12.92 * luma : 1.055 * Math.pow(luma, 1 / 2.4) - 0.055
    return blend(fill, fill.a, { r: v, g: v, b: v })
}

function widgetInk(fg, bg) {
    // Tiny labels need extra headroom on mid-tone walls where even black barely passes.
    var y = luminance(bg) + 0.05
    var target = Math.min(5.5, Math.max(y / 0.05, 1.05 / y) - 0.001)
    var c = floorColor(fg, [bg], target)
    c.a = fg.a < 1 ? floorAlpha(c, fg.a, [bg], target) : 1
    return c
}

function _gray(l) {
    var v = l <= 0.0031308 ? 12.92 * l : 1.055 * Math.pow(l, 1 / 2.4) - 0.055
    v = Math.max(0, Math.min(1, v))
    return { r: v, g: v, b: v }
}

// A frameless widget sits straight on the wallpaper. stats: { mean, lo, hi } linear luminance under the widget
// (WallZonesService.rectStats). Two pairings are tried: the theme's own (ink over a base-tinted veil) and its inverse
// (base-coloured ink over a text-tinted veil); each takes the smallest veil alpha at which its ink reaches target on
// both the darkest and the brightest wallpaper patch under the widget. The lighter-handed one wins (the theme's on a
// tie), so a calm wallpaper gets no veil at all. -> { inverse, veil, alpha, background } where background is the
// worst patch under the veil, the one to floor the ink roles against (widgetInk).
// ownOnly: keep the given ink (callers that cannot re-ink their content, like bar modules on Theme.text)
function framelessPlan(stats, text, base, target, maxAlpha, ownOnly) {
    var t = target || 4.5, cap = maxAlpha === undefined ? 0.82 : maxAlpha
    var lo = _gray(Math.min(stats.lo, stats.hi)), hi = _gray(Math.max(stats.lo, stats.hi))
    function need(ink, veil) {
        for (var a = 0; a <= cap + 0.0001; a += 0.02) {
            var b1 = blend(veil, a, lo), b2 = blend(veil, a, hi)
            if (ratio(ink, b1) >= t && ratio(ink, b2) >= t) return a
        }
        return Infinity
    }
    function plan(ink, veil, inverse) {
        var a = need(ink, veil), al = isFinite(a) ? a : cap
        var b1 = blend(veil, al, lo), b2 = blend(veil, al, hi)
        return { inverse: inverse, veil: veil, alpha: al, ok: isFinite(a), background: ratio(ink, b1) < ratio(ink, b2) ? b1 : b2 }
    }
    var own = plan(text, base, false)
    if (ownOnly) return own
    var inv = plan(base, text, true)
    if (own.ok !== inv.ok) return own.ok ? own : inv
    return inv.alpha + 0.06 < own.alpha ? inv : own
}

// Frameless and translucent widgets add NO backing (no veil, scrim or raised opacity): only the foreground adapts.
// stats: { mean, lo, hi } linear luminance of the wall under the widget; fill: the user's real fill { r, g, b, a }
// (a = 0 when frameless). Tries the theme's ink and its inverse against the darkest and brightest patch seen through
// the fill and keeps the one whose worst ratio is higher (the theme's on a tie). -> { inverse, ink, ratio, contour,
// background }: background is the patch to floor ink roles against (widgetInk), kept on the ink's side of mid-grey so
// flooring pushes toward the right pole; contour is true when no single ink reaches target on every patch (a mixed
// wall): faces then outline glyphs thinly in the opposite ink. Never promises one colour passes on arbitrary pixels.
function foregroundPlan(stats, text, base, fill, target) {
    var t = target || 4.5
    var s = stats || {}
    var f = fill || { r: 0, g: 0, b: 0, a: 0 }
    var fa = Math.max(0, Math.min(1, Number(f.a) || 0))
    var lo = Number(s.lo), hi = Number(s.hi), m = Number(s.mean)
    if (!isFinite(lo)) lo = isFinite(m) ? m : 0.15
    if (!isFinite(hi)) hi = isFinite(m) ? m : 0.15
    var bLo = blend(f, fa, _gray(Math.min(lo, hi))), bHi = blend(f, fa, _gray(Math.max(lo, hi)))
    var own = Math.min(ratio(text, bLo), ratio(text, bHi))
    var inv = Math.min(ratio(base, bLo), ratio(base, bHi))
    var inverse = inv > own + 0.05
    var ink = inverse ? base : text
    var r = inverse ? inv : own
    var light = luminance(ink) > 0.18
    var worstBg = ratio(ink, bLo) < ratio(ink, bHi) ? bLo : bHi
    var wl = luminance(worstBg)
    var background = light ? (wl < 0.17 ? worstBg : _gray(0.17)) : (wl > 0.19 ? worstBg : _gray(0.19))
    return { inverse: inverse, ink: ink, ratio: r, contour: r < t, background: background }
}
