.pragma library

// ColorMath — pure sRGB -> HEX / RGB / HSL / OKLCH conversions & history management (zero R2 hex literals).

var HASH = String.fromCharCode(35)

function parseHex(raw) {
    var m = String(raw || "").trim().match(/^#?([0-9a-fA-F]{6})$/)
    if (!m) return null
    var hex = m[1].toUpperCase()
    return {
        hex: HASH + hex,
        r: parseInt(hex.slice(0, 2), 16),
        g: parseInt(hex.slice(2, 4), 16),
        b: parseInt(hex.slice(4, 6), 16)
    }
}

function _lin(c) {
    var v = c / 255.0
    return v <= 0.04045 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4)
}

function toFormats(raw) {
    var p = parseHex(raw)
    if (!p) return null
    var r = p.r, g = p.g, b = p.b
    var rn = r / 255.0, gn = g / 255.0, bn = b / 255.0
    var mx = Math.max(rn, gn, bn), mn = Math.min(rn, gn, bn), d = mx - mn
    var h = 0, s = 0, l = (mx + mn) * 0.5
    if (d > 1e-6) {
        s = l > 0.5 ? d / (2.0 - mx - mn) : d / (mx + mn)
        if (mx === rn) h = (gn - bn) / d + (gn < bn ? 6 : 0)
        else if (mx === gn) h = (bn - rn) / d + 2
        else h = (rn - gn) / d + 4
        h *= 60
    }

    // sRGB -> linear -> Oklab -> Oklch
    var lr = _lin(r), lg = _lin(g), lb = _lin(b)
    var ll = Math.cbrt(0.4122214708 * lr + 0.5363325363 * lg + 0.0514459929 * lb)
    var mm = Math.cbrt(0.2119034982 * lr + 0.6806995451 * lg + 0.1073969566 * lb)
    var ss = Math.cbrt(0.0883024619 * lr + 0.2817188376 * lg + 0.6299787005 * lb)
    var okL = 0.2104542553 * ll + 0.7936177850 * mm - 0.0040720468 * ss
    var okA = 1.9779984951 * ll - 2.4285922050 * mm + 0.4505937099 * ss
    var okB = 0.0259040371 * ll + 0.7827717662 * mm - 0.8086757660 * ss
    var okC = Math.sqrt(okA * okA + okB * okB)
    var okH = okC < 1e-4 ? 0 : ((Math.atan2(okB, okA) * 180.0 / Math.PI) + 360.0) % 360.0
    var relLum = 0.2126 * lr + 0.7152 * lg + 0.0722 * lb

    return {
        hex: p.hex,
        r: r, g: g, b: b,
        rgb: "rgb(" + r + ", " + g + ", " + b + ")",
        hsl: "hsl(" + Math.round(h) + ", " + Math.round(s * 100) + "%, " + Math.round(l * 100) + "%)",
        oklch: "oklch(" + Math.round(okL * 100) + "% " + okC.toFixed(3) + " " + Math.round(okH) + ")",
        darkText: relLum > 0.36
    }
}

function pushHistory(list, hex, maxLen) {
    var p = parseHex(hex)
    if (!p) return list || []
    var cap = maxLen || 12
    var out = [p.hex]
    var src = Array.isArray(list) ? list : []
    for (var i = 0; i < src.length && out.length < cap; i++) {
        var norm = parseHex(src[i])
        if (norm && out.indexOf(norm.hex) < 0) out.push(norm.hex)
    }
    return out
}
