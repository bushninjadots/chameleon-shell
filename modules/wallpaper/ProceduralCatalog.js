.pragma library
// ProceduralCatalog — the procedural wallpaper kept from the pen.dev sandbox (src/config/wallpapers.js): Faultline only,
// as style + params, and the resolver modules/wallpaper/ProceduralWallpaperContent.qml uses. The other six styles
// (contours, planes, field, grid, terrain, daybreak) were removed in the pen trim. Pure JS: tools/pen-wall-check.mjs
// loads it in vm.
//   layout.wallProcedural        "" (off) | "faultline" | the entry name "Faultline"; a removed style resolves to null
//   layout.wallProceduralParams  optional object over the entry: { seed, hue, hueSpread, saturation, scale, fps }.
//                                hue may be "signal" | "nominal" to follow that Theme token.
// Static: the picture is fixed by the seed (no drift); the shader only redraws while the pointer lens or an event ripple
// is easing, at fps.

var STYLES = ["faultline"]

var BASE = { seed: 7, hue: 205, hueSpread: 60, saturation: 0.55, bands: 9, scale: 1 }

// frame cap while the lens / ripple eases, and render resolution (dots need native pixels)
var RENDER = { faultline: { fps: 30, renderScale: 1 } }

var ENTRIES = [
    { name: "Faultline", style: "faultline", params: { seed: 39, hue: 13, saturation: 0.86 } }
]

var STYLE_DEFAULT = { faultline: "Faultline" }

function names() { return ENTRIES.map(function (e) { return e.name }) }
function isStyle(s) { return STYLES.indexOf(String(s)) >= 0 }

function entry(name) {
    var key = String(name || "").toLowerCase().trim()
    for (var i = 0; i < ENTRIES.length; i++)
        if (ENTRIES[i].name.toLowerCase() === key) return ENTRIES[i]
    return null
}

function num(v, lo, hi, fallback) {
    var n = Number(v)
    if (typeof v === "boolean" || v === null || v === "" || !isFinite(n)) return fallback
    return Math.max(lo, Math.min(hi, n))
}

// choice + params -> { style, name, seed, hue, hueFrom, hueSpread, saturation, bands, scale, fps, renderScale } or null
function resolve(choice, params) {
    var p = (params && typeof params === "object" && !Array.isArray(params)) ? params : {}
    var c = String(choice || "").trim()
    if (!c) return null
    var e = entry(c) || (isStyle(c.toLowerCase()) ? entry(STYLE_DEFAULT[c.toLowerCase()]) : null)
    if (!e) return null
    var style = e.style
    var src = {}, k
    for (k in BASE) src[k] = BASE[k]
    for (k in RENDER[style]) src[k] = RENDER[style][k]
    for (k in e.params) src[k] = e.params[k]
    var hueFrom = (p.hue === "signal" || p.hue === "nominal") ? p.hue : ""
    return {
        style: style,
        name: e.name,
        seed: num(p.seed, 0, 100000, src.seed),
        hue: hueFrom ? src.hue : num(p.hue, -720, 720, src.hue),
        hueFrom: hueFrom,
        hueSpread: num(p.hueSpread, 0, 360, src.hueSpread),
        saturation: num(p.saturation, 0, 1, src.saturation),
        bands: Math.round(num(p.bands, 2, 32, src.bands)),
        scale: num(p.scale, 0.2, 5, src.scale),
        fps: Math.round(num(p.fps, 1, 60, src.fps)),
        renderScale: num(p.renderScale, 0.25, 1, src.renderScale)
    }
}

// the hue (degrees) of a QML color, for hueFrom; -1 (achromatic) falls back to the entry's own hue
function hueOf(color, fallback) {
    var h = color && typeof color.hslHue === "number" ? color.hslHue : -1
    return h < 0 ? fallback : h * 360
}
