.pragma library
// Oklab.js — colour mixing in OKLab (Björn Ottosson): perceptually even midpoints, no muddy grey or brown that a
// straight sRGB blend gives between two saturated Matugen colours (master-spec §1 "fluid state"). Same maths as
// shaders/prism-rim.frag.

function toLinear(v) { return v <= 0.04045 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4) }
function toSrgb(v) { v = Math.max(0, v); return v <= 0.0031308 ? v * 12.92 : 1.055 * Math.pow(v, 1 / 2.4) - 0.055 }

function toLab(c) {
    var r = toLinear(c.r), g = toLinear(c.g), b = toLinear(c.b)
    var l = Math.cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b)
    var m = Math.cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b)
    var s = Math.cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b)
    return [0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
            1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
            0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s]
}
function fromLab(L, A, B) {
    var l = L + 0.3963377774 * A + 0.2158037573 * B
    var m = L - 0.1055613458 * A - 0.0638541728 * B
    var s = L - 0.0894841775 * A - 1.2914855480 * B
    l = l * l * l; m = m * m * m; s = s * s * s
    return [toSrgb(4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s),
            toSrgb(-1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s),
            toSrgb(-0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s)]
}

// a -> b at t (0..1), alpha linear; returns [r, g, b, a] in 0..1 (the caller makes the Qt colour)
function mix(a, b, t) {
    var p = toLab(a), q = toLab(b)
    var o = fromLab(p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t, p[2] + (q[2] - p[2]) * t)
    var cl = function (v) { return Math.max(0, Math.min(1, v)) }
    return [cl(o[0]), cl(o[1]), cl(o[2]), a.a + (b.a - a.a) * t]
}
