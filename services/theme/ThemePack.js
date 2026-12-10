.pragma library

// ThemePack — parser & validator for JSON theme packs (adapted from ForeverAlkash/rice common/Themes.qml).
// Supports #rgb/#rgba/#rrggbb[aa], oklch(L% C H [/ A]) with sRGB gamut clamping, hsl()/hsla(),
// recursive var(--name) tokens, shape metrics, and strict Hyprland decoration key whitelisting.

var HYPR_WHITELIST = [
    "decoration:rounding", "general:col.active_border", "general:col.inactive_border", "general:border_size",
    "decoration:shadow:enabled", "decoration:shadow:color", "decoration:shadow:range", "decoration:shadow:render_power",
    "plugin:hyprbars:enabled", "plugin:hyprbars:bar_height", "plugin:hyprbars:bar_color", "plugin:hyprbars:bar_text_font",
    "plugin:hyprbars:bar_text_size", "plugin:hyprbars:bar_text_weight", "plugin:hyprbars:bar_text_align",
    "plugin:hyprbars:bar_padding", "plugin:hyprbars:bar_precedence_over_border", "plugin:hyprbars:col.text"
]

function _clamp01(v) { return Math.max(0, Math.min(1, Number(v) || 0)) }
function _hex2(n) { var s = Math.round(_clamp01(n) * 255).toString(16); return s.length < 2 ? "0" + s : s }
function _qtHex(r, g, b, a) {
    var alpha = a === undefined ? 1 : _clamp01(a)
    if (alpha >= 0.999) return "#" + _hex2(r) + _hex2(g) + _hex2(b)
    return "#" + _hex2(alpha) + _hex2(r) + _hex2(g) + _hex2(b)
}

function oklchToRgba(L, C, h, a) {
    var rad = h * Math.PI / 180
    function lin(chr) {
        var A = chr * Math.cos(rad), B = chr * Math.sin(rad)
        var l_ = L + 0.3963377774 * A + 0.2158037573 * B
        var m_ = L - 0.1055613458 * A - 0.0638541728 * B
        var s_ = L - 0.0894841775 * A - 1.2914855480 * B
        var l = l_ * l_ * l_, m = m_ * m_ * m_, s = s_ * s_ * s_
        return [
            4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s,
           -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s,
           -0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s
        ]
    }
    var rgb = lin(C)
    function oob(v) { return v[0] < 0 || v[0] > 1 || v[1] < 0 || v[1] > 1 || v[2] < 0 || v[2] > 1 }
    if (oob(rgb)) {
        var lo = 0, hi = C
        for (var i = 0; i < 20; i++) {
            var mid = (lo + hi) / 2
            if (oob(lin(mid))) hi = mid; else lo = mid
        }
        rgb = lin(lo)
    }
    function gam(v) { return v <= 0.0031308 ? 12.92 * v : 1.055 * Math.pow(v, 1 / 2.4) - 0.055 }
    return _qtHex(_clamp01(gam(rgb[0])), _clamp01(gam(rgb[1])), _clamp01(gam(rgb[2])), a)
}

function hslToRgba(H, S, L, a) {
    var h = ((Number(H) % 360) + 360) % 360 / 360
    var s = _clamp01(S / 100), l = _clamp01(L / 100)
    if (s === 0) return _qtHex(l, l, l, a)
    function q2rgb(p, q, t) {
        if (t < 0) t += 1; if (t > 1) t -= 1
        if (t < 1 / 6) return p + (q - p) * 6 * t
        if (t < 1 / 2) return q
        if (t < 2 / 3) return p + (q - p) * (2 / 3 - t) * 6
        return p
    }
    var q = l < 0.5 ? l * (1 + s) : l + s - l * s
    var p = 2 * l - q
    return _qtHex(q2rgb(p, q, h + 1 / 3), q2rgb(p, q, h), q2rgb(p, q, h - 1 / 3), a)
}

function parseColor(str, colors, depth) {
    var s = String(str || "").trim()
    var d = depth || 0
    var m = s.match(/^var\(--([\w-]+)\)$/)
    if (m) return d < 8 && colors && colors[m[1]] !== undefined ? parseColor(colors[m[1]], colors, d + 1) : undefined
    m = s.match(/^oklch\(\s*([\d.]+)%\s+([\d.]+)\s+([\d.]+)\s*(?:\/\s*([\d.]+)\s*)?\)$/i)
    if (m) return oklchToRgba(Number(m[1]) / 100, Number(m[2]), Number(m[3]), m[4] === undefined ? 1 : Number(m[4]))
    m = s.match(/^hsla?\(\s*([\d.]+)\s*,\s*([\d.]+)%\s*,\s*([\d.]+)%\s*(?:,\s*([\d.]+)\s*)?\)$/i)
    if (m) return hslToRgba(Number(m[1]), Number(m[2]), Number(m[3]), m[4] === undefined ? 1 : Number(m[4]))
    m = s.match(/^#([0-9a-f]{3}|[0-9a-f]{4}|[0-9a-f]{6}|[0-9a-f]{8})$/i)
    if (!m) return undefined
    var h = m[1], byteAt = function (i) { return parseInt(h.slice(i, i + 2), 16) / 255 }
    if (h.length <= 4) {
        var n = function (i) { return parseInt(h[i] + h[i], 16) / 255 }
        return _qtHex(n(0), n(1), n(2), h.length === 4 ? n(3) : 1)
    }
    return _qtHex(byteAt(0), byteAt(2), byteAt(4), h.length === 8 ? byteAt(6) : 1)
}

function _named(val, colors) {
    if (typeof val !== "string") return undefined
    var key = val.trim()
    return colors && colors[key] !== undefined ? parseColor(colors[key], colors, 0) : parseColor(key, colors, 0)
}

// fallback: token name → colour string for roles the pack leaves out; the caller passes live Theme values so no
// palette is duplicated here (missing roles stay undefined without one).
function parseThemePack(jsonText, fallback) {
    var fb = fallback && typeof fallback === "object" ? fallback : {}
    var j = null
    try { j = JSON.parse(String(jsonText || "")) } catch (e) { return { error: "invalid JSON" } }
    if (!j || typeof j !== "object" || !j.colors || typeof j.colors !== "object" || !j.map || typeof j.map !== "object")
        return { error: "theme JSON must contain objects \"colors\" and \"map\"" }
    var roleMap = {}
    for (var k in j.map) {
        if (!Object.prototype.hasOwnProperty.call(j.map, k)) continue
        var c = _named(j.map[k], j.colors)
        if (c !== undefined) roleMap[k] = c
    }
    var spectrum = []
    var acc = Array.isArray(j.accents) ? j.accents : []
    for (var i = 0; i < acc.length; i++) {
        var ac = _named(acc[i], j.colors)
        if (ac !== undefined) spectrum.push(ac)
    }
    if (spectrum.length === 0 && roleMap.primary) spectrum.push(roleMap.primary)
    var shape = j.shape && typeof j.shape === "object" ? j.shape : {}
    var hyprland = {}
    var rawH = j.hyprland && typeof j.hyprland === "object" ? j.hyprland : {}
    for (var hk in rawH) {
        if (HYPR_WHITELIST.indexOf(hk) >= 0) hyprland[hk] = String(rawH[hk])
    }
    var metricsRaw = j.metrics && typeof j.metrics === "object" ? j.metrics : {}
    var tokens = {
        chassisBase: roleMap.background || roleMap.surfaceLowest || fb.chassisBase,
        chassisSurface: roleMap.surfaceContainer || roleMap.surface || fb.chassisSurface,
        chassisElevated: roleMap.surfaceHighest || roleMap.surfaceHigh || fb.chassisElevated,
        strokeHairline: roleMap.border || roleMap.outlineVariant || fb.strokeHairline,
        textPrimary: roleMap.fg || fb.textPrimary,
        textMuted: roleMap.fgDim || roleMap.outline || fb.textMuted,
        accentSignal: roleMap.primary || fb.accentSignal,
        accentNominal: roleMap.ok || roleMap.tertiary || fb.accentNominal,
        accentWarning: roleMap.warn || roleMap.danger || fb.accentWarning,
        prismPrimary: spectrum[0] || roleMap.grad1 || roleMap.primary || fb.prismPrimary,
        prismTertiary: spectrum[1] || roleMap.grad2 || roleMap.tertiary || fb.prismTertiary,
        prismSecondary: spectrum[2] || roleMap.grad3 || roleMap.secondary || fb.prismSecondary
    }
    return {
        error: "",
        name: String(j.name || "custom"),
        description: String(j.description || ""),
        tokens: tokens,
        roleMap: roleMap,
        spectrum: spectrum,
        shape: {
            rounding: shape.rounding !== undefined ? Number(shape.rounding) : 1,
            border: Math.max(0, Math.round(shape.border !== undefined ? Number(shape.border) : 1)),
            flat: shape.flat === true,
            labels: shape.labels === true,
            alpha: shape.alpha !== undefined ? _clamp01(shape.alpha) : 1,
            glow: shape.glow !== undefined ? Math.max(0, Number(shape.glow)) : 1,
            blur: shape.blur === true
        },
        metrics: {
            pageWidth: Number(metricsRaw.pageWidth) || 1260,
            pageGap: Number(metricsRaw.pageGap) || 14,
            columns: Array.isArray(metricsRaw.columns) && metricsRaw.columns.length >= 3 ? metricsRaw.columns.slice(0, 3).map(Number) : [372, 395, 325],
            drawerWidth: Number(metricsRaw.drawerWidth) || 420,
            notifWidth: Number(metricsRaw.notifWidth) || 400
        },
        font: j.font && typeof j.font === "object" ? j.font : {},
        hyprland: hyprland
    }
}

function validateThemeUrl(rawUrl) {
    var u = String(rawUrl || "").trim()
    if (!u || /[\s\x00-\x1f]/.test(u)) return { ok: false, error: "empty or invalid URL characters" }
    if (u.indexOf("https://") !== 0) return { ok: false, error: "only https:// theme URLs are permitted" }
    var noQuery = u.split("?")[0].split("#")[0]
    if (noQuery.indexOf("..") >= 0) return { ok: false, error: "path traversal not permitted in theme URL" }
    var segs = noQuery.split("/")
    var base = segs[segs.length - 1] || ""
    if (!/^[\w.-]+\.json$/.test(base) || base.charAt(0) === ".")
        return { ok: false, error: "URL must end with a valid .json filename" }
    return { ok: true, url: u, fileName: base, themeName: base.slice(0, -5), error: "" }
}
