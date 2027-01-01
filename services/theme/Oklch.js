.pragma library

// Oklch — perceptual colour for the token layer (services/Theme.qml, theme.palette "oklch"). Colours are plain
// { r, g, b, a } in 0..1 (Qt colours work as input). Checked by tools/oklch-check.mjs.
//   shift()    the colour fine-tuning sliders in OKLCH: hue turns and chroma scales accents, contrast spreads lightness
//   ladder()   base / surface / elevated at even perceptual steps, faintly tinted toward the wallpaper's hue
//   accents()  signal set apart from the decorative prism (more vivid, lighter); prism hues kept >= MIN_GAP apart
//   mix()      a → b at t through OKLab (the theme glide): no grey or brown dip between two saturated colours
//   semantics() nominal / warning kept in their meaning's hue band but away from the signal (hue and lightness)

var MIN_GAP = 35          // degrees between prism hues
var SEM_GAP = 40          // degrees between the signal and a semantic colour
var BANDS = { nominal: [118, 178], warning: [62, 95] }   // OKLCH hue ranges that still read "healthy" (chartreuse → mint) / "fault" (amber)
var LADDER = [0.17, 0.24, 0.31]   // wider steps: panels read as distinct planes instead of one near-black slab
var LADDER_LIGHT = [0.925, 0.96, 0.99]   // light mode: grey bar, lighter panel, near-white card (raised = lighter in both)
var LADDER_C = 0.012

function _lin(c) { return c <= 0.04045 ? c / 12.92 : Math.pow((c + 0.055) / 1.055, 2.4) }
function _gam(c) { return c <= 0.0031308 ? c * 12.92 : 1.055 * Math.pow(c, 1 / 2.4) - 0.055 }

function toOklch(c) {
    var r = _lin(c.r), g = _lin(c.g), b = _lin(c.b)
    var l = Math.cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b)
    var m = Math.cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b)
    var s = Math.cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b)
    var L = 0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s
    var A = 1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s
    var B = 0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s
    var h = Math.atan2(B, A) * 180 / Math.PI
    return { l: L, c: Math.sqrt(A * A + B * B), h: h < 0 ? h + 360 : h, a: c.a === undefined ? 1 : c.a }
}

function _raw(o) {
    var hr = o.h * Math.PI / 180, A = o.c * Math.cos(hr), B = o.c * Math.sin(hr)
    var l = Math.pow(o.l + 0.3963377774 * A + 0.2158037573 * B, 3)
    var m = Math.pow(o.l - 0.1055613458 * A - 0.0638541728 * B, 3)
    var s = Math.pow(o.l - 0.0894841775 * A - 1.2914855480 * B, 3)
    return [4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s,
            -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s,
            -0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s]
}
function _inGamut(v) { return v[0] >= -1e-4 && v[0] <= 1.0001 && v[1] >= -1e-4 && v[1] <= 1.0001 && v[2] >= -1e-4 && v[2] <= 1.0001 }
function _clamp01(x) { return Math.max(0, Math.min(1, x)) }

// back to sRGB; out-of-gamut colours lose chroma (hue and lightness kept) until they fit
function fromOklch(o) {
    var p = { l: _clamp01(o.l), c: Math.max(0, o.c), h: o.h }
    var v = _raw(p)
    if (!_inGamut(v)) {
        var lo = 0, hi = p.c
        for (var i = 0; i < 24; i++) { var mid = (lo + hi) / 2; if (_inGamut(_raw({ l: p.l, c: mid, h: p.h }))) lo = mid; else hi = mid }
        v = _raw({ l: p.l, c: lo, h: p.h })
    }
    return { r: _clamp01(_gam(_clamp01(v[0]))), g: _clamp01(_gam(_clamp01(v[1]))), b: _clamp01(_gam(_clamp01(v[2]))), a: o.a === undefined ? 1 : o.a }
}

function hueDist(a, b) { var d = Math.abs(a - b) % 360; return d > 180 ? 360 - d : d }
function _signedGap(from, to) { var d = ((to - from) % 360 + 540) % 360 - 180; return d }   // -180..180

// hsl: { hue (deg), saturation (-1..1), contrast (-1..1) }; accent: hue + chroma apply (surfaces / text: contrast only)
function shift(c, hsl, accent) {
    var h = (hsl && hsl.hue) || 0, s = (hsl && hsl.saturation) || 0, k = (hsl && hsl.contrast) || 0
    if (!h && !s && !k) return { r: c.r, g: c.g, b: c.b, a: c.a === undefined ? 1 : c.a }
    var o = toOklch(c)
    if (accent) { o.h = ((o.h + h) % 360 + 360) % 360; o.c = o.c * Math.max(0, 1 + s) }
    o.l = _clamp01(0.55 + (o.l - 0.55) * (1 + k))
    return fromOklch(o)
}

// the chassis ladder from the base token's hue: even perceptual steps whatever the wallpaper's hue
function ladder(base, light, adjustments) {
    var h = toOklch(base).h, out = [], steps = light ? LADDER_LIGHT : LADDER
    // Shift the whole ramp back into gamut together. Independent clipping
    // flattens the two lightest surfaces even at modest positive contrast.
    var k = Math.max(-0.75, Math.min(1, Number(adjustments && adjustments.contrast) || 0))
    var levels = steps.map(function (l) { return 0.55 + (l - 0.55) * (1 + k) })
    var offset = light ? Math.min(0, 0.99 - levels[2]) : Math.max(0, 0.135 - levels[0])
    for (var i = 0; i < steps.length; i++) out.push(fromOklch({ l: levels[i] + offset, c: light ? LADDER_C * 0.7 : LADDER_C, h: h, a: 1 }))
    return out
}

// t = { signal, primary, secondary?, tertiary? } (any may be null). Returns the same keys.
// When signal and primary are one colour (Matugen writes both from primary) the signal becomes the vivid version
// (mid lightness, high chroma) and the prism a softer one at its own lightness, so focus reads apart from decoration. Prism hues closer than MIN_GAP turn away.
function accents(t, light) {
    var out = { signal: t.signal, primary: t.primary, secondary: t.secondary, tertiary: t.tertiary }
    var sig = toOklch(t.signal), pri = toOklch(t.primary || t.signal)
    var same = !!t.primary && Math.abs(sig.l - pri.l) < 0.02 && Math.abs(sig.c - pri.c) < 0.02 && hueDist(sig.h, pri.h) < 4
    if (t.seed && !light) {
        // Lift dark wallpaper colours before gamut mapping. Keep naturally light pastels light.
        var seed = toOklch(t.seed)
        var vivid = _clamp01((seed.c - 0.06) / 0.12)
        seed.c *= Math.max(0, 1 + (t.adjustments.saturation || 0))
        seed.h += t.adjustments.hue || 0
        seed.l = _clamp01(0.55 + (seed.l - 0.55) * (1 + (t.adjustments.contrast || 0)))
        seed.l = Math.max(0.56, Math.min(seed.l, 0.88 - vivid * 0.25))
        out.primary = fromOklch(seed)
        pri = toOklch(out.primary)
        seed.l = Math.max(0.64, seed.l + 0.04)
        out.signal = fromOklch(seed)
    } else if (light && t.hint && Math.max(sig.c, pri.c) < 0.02 && toOklch(t.hint).c >= 0.015) {
        // from a dark wallpaper Matugen's fidelity and content schemes make the light primary black, and grey once it is lightened:
        // the hue is asked of the wallpaper itself. One without a hue stays grey
        var wall = toOklch(t.hint), adj = t.adjustments || {}, most = Math.max(0, 1 + (adj.saturation || 0))
        out.signal = fromOklch({ l: 0.5, c: 0.13 * most, h: wall.h + (adj.hue || 0), a: 1 })
        pri = { l: 0.54, c: 0.085 * most, h: wall.h + (adj.hue || 0), a: 1 }
        out.primary = fromOklch(pri); pri = toOklch(out.primary)
    } else if (same) {
        // light pastels sit on the gamut edge (no room for chroma): the signal moves to mid lightness to get vivid
        out.signal = light ? fromOklch({ l: Math.max(0.46, Math.min(0.54, pri.l)), c: Math.max(pri.c * 1.3, 0.15), h: pri.h, a: 1 })   // light chassis: a darker vivid
                       : fromOklch({ l: Math.max(0.66, Math.min(0.74, pri.l)), c: Math.max(pri.c * 1.3, 0.15), h: pri.h, a: 1 })
        pri = { l: pri.l, c: pri.c * 0.8, h: pri.h, a: 1 }
        out.primary = fromOklch(pri)
    }
    var dir = 1
    if (t.secondary) {
        var se = toOklch(t.secondary)
        dir = _signedGap(pri.h, se.h) < 0 ? -1 : 1
        // a turned hue is a new colour in the palette: quieter (0.7 chroma) so it accompanies instead of competing
        if (hueDist(se.h, pri.h) < MIN_GAP) { se.h = (pri.h + dir * MIN_GAP + 360) % 360; se.c = Math.max(se.c * 0.7, 0.06) }
        out.secondary = fromOklch(se)
        t._secH = se.h
    }
    if (t.tertiary) {
        var te = toOklch(t.tertiary)
        var nearP = hueDist(te.h, pri.h) < MIN_GAP, nearS = t._secH !== undefined && hueDist(te.h, t._secH) < MIN_GAP
        if (nearP || nearS) { te.h = (pri.h - dir * 2 * MIN_GAP + 360) % 360; te.c = Math.max(te.c * 0.7, 0.07) }
        out.tertiary = fromOklch(te)
    }
    // light chassis: a prism hue brighter than L 0.58 (yellows, pastels) fades into it; darken to keep the rim visible
    if (light) ["primary", "secondary", "tertiary"].forEach(function (k) {
        if (!out[k]) return
        var o = toOklch(out[k]); if (o.l > 0.58) { o.l = 0.58; out[k] = fromOklch(o) }
    })
    return out
}

// t = { signal, nominal, warning }. A semantic colour closer than SEM_GAP to the signal's hue moves to the far end of
// its band; nominal also keeps >= 0.12 lightness from the signal so the two differ without colour vision.
function semantics(t) {
    var sig = toOklch(t.signal), out = { nominal: t.nominal, warning: t.warning }
    var keys = ["nominal", "warning"]
    for (var i = 0; i < keys.length; i++) {
        var k = keys[i], o = toOklch(t[k]), band = BANDS[k]
        if (sig.c < 0.04 || hueDist(o.h, sig.h) >= SEM_GAP) continue      // a grey signal or already apart
        o.h = hueDist(band[0], sig.h) > hueDist(band[1], sig.h) ? band[0] : band[1]
        if (k === "nominal" && Math.abs(o.l - sig.l) < 0.12) o.l = sig.l + 0.12 <= 0.95 ? sig.l + 0.12 : sig.l - 0.12
        out[k] = fromOklch(o)
    }
    return out
}

function mix(a, b, t) {
    var p = toOklch(a), r = toOklch(b), pr = p.h * Math.PI / 180, rr = r.h * Math.PI / 180
    var A = p.c * Math.cos(pr) + (r.c * Math.cos(rr) - p.c * Math.cos(pr)) * t
    var B = p.c * Math.sin(pr) + (r.c * Math.sin(rr) - p.c * Math.sin(pr)) * t
    var h = Math.atan2(B, A) * 180 / Math.PI
    return fromOklch({ l: p.l + (r.l - p.l) * t, c: Math.sqrt(A * A + B * B), h: h < 0 ? h + 360 : h, a: p.a + (r.a - p.a) * t })
}

// Style the Matugen result after extraction and slider adjustments. The preview
// and the live theme use the same ramp. Semantic status hues stay independent.
var STYLES = ["original", "obsidian", "aurora", "prismatic", "ink", "holographic"]
function styled(name, ramp, accents, light) {
    var plain = { ramp: ramp, accents: accents }
    if (!ramp || !accents || STYLES.indexOf(name) <= 0) return plain
    var sig = toOklch(accents.signal)
    function tone(l, c, turn) {
        return fromOklch({ l: l, c: c, h: (sig.h + turn + 360) % 360, a: 1 })
    }
    // Preserve a monochrome extraction and the user's saturation control.
    var vivid = Math.min(1, sig.c / 0.12)
    var scale = light ? 0.58 : 1
    var tint = { obsidian: 0.009, aurora: 0.038, prismatic: 0.019, ink: 0, holographic: 0.027 }[name]
    var surfaces = ramp.map(function (value, i) {
        var l = toOklch(value).l
        if (name === "obsidian") l -= light ? 0.045 : 0.052
        if (name === "ink") l += light ? -0.02 : 0.035
        var twist = name === "aurora" ? -55 + i * 36 : name === "holographic" ? 65 - i * 40 : 0
        return tone(l, tint * scale * vivid, twist)
    })
    var out = { signal: accents.signal }
    if (name === "ink") {
        out.primary = tone(light ? 0.36 : 0.84, 0, 0)
        out.secondary = tone(light ? 0.48 : 0.68, 0, 0)
        out.tertiary = tone(light ? 0.24 : 0.94, 0, 0)
    } else {
        var turns = { obsidian: [0, -32, 38], aurora: [-12, -76, 52],
                      prismatic: [0, 120, -120], holographic: [18, -64, 106] }[name]
        var chroma = { obsidian: 0.085, aurora: 0.145, prismatic: 0.215, holographic: 0.12 }[name] * vivid
        var l = light ? 0.49 : name === "holographic" ? 0.87 : 0.77
        out.primary = tone(l, chroma, turns[0])
        out.secondary = tone(l - 0.07, chroma * 0.9, turns[1])
        out.tertiary = tone(l + 0.06, chroma, turns[2])
        out.signal = tone(sig.l, sig.c * (name === "aurora" ? 0.82 : 1.15), 0)
    }
    return { ramp: surfaces, accents: out }
}
