.pragma library
// ProceduralCatalog — the pen.dev sandbox's procedural wallpapers (src/config/wallpapers.js) as style + params, and
// the resolver modules/wallpaper/ProceduralWallpaperContent.qml uses. Pure JS: tools/pen-wall-check.mjs loads it in vm.
//   layout.wallProcedural        "" (off) | a style (contours|planes|field|grid|terrain|faultline|daybreak) | an entry name ("Synth Horizon")
//   layout.wallProceduralParams  optional object over the entry: { entry, seed, hue, hueSpread, saturation, bands, scale,
//                                speed, fps, renderScale }. hue may be "signal" | "nominal" to follow that Theme token.

var STYLES = ["contours", "planes", "field", "grid", "terrain", "faultline", "daybreak"]

// sandbox defaults (src/config/defaults.js wallpaper) + port-only render knobs
var BASE = { seed: 7, hue: 205, hueSpread: 60, saturation: 0.55, bands: 9, scale: 1, speed: 1 }

// per style: frame cap and render resolution (fraction of the screen; upscaled smoothly). Contours ran at 15 fps on a
// half-size canvas in the sandbox; the line styles need more pixels.
var RENDER = {
    contours: { fps: 15, renderScale: 0.5 },
    planes: { fps: 20, renderScale: 0.75 },
    field: { fps: 30, renderScale: 0.5 },
    grid: { fps: 30, renderScale: 1 },
    terrain: { fps: 30, renderScale: 0.75 },
    faultline: { fps: 15, renderScale: 1 },     // dots need native pixels
    daybreak: { fps: 15, renderScale: 1 }
}

// the procedural entries of the sandbox wallpaper library, in its order
var ENTRIES = [
    { name: "Overcast Route", style: "terrain", params: { seed: 14, hue: 205, saturation: 0.14 } },
    { name: "Synth Horizon", style: "grid", params: { seed: 3, hue: 185 } },
    { name: "Contour Indigo", style: "contours", params: { seed: 7, hue: 205, hueSpread: 60, saturation: 0.55, bands: 9 } },
    { name: "Shard Field", style: "planes", params: { seed: 23, hue: 220, hueSpread: 40, saturation: 0.35 } },
    { name: "Flow Rose", style: "field", params: { seed: 11, hue: 340, hueSpread: 80, saturation: 0.5 } },
    { name: "Contour Ember", style: "contours", params: { seed: 42, hue: 12, hueSpread: 35, saturation: 0.7, bands: 12 } },
    { name: "Signal Planes", style: "planes", params: { seed: 5, hue: 52, hueSpread: 180, saturation: 0.85 } },
    { name: "Ultraviolet Grid", style: "grid", params: { seed: 9, hue: 265 } },
    { name: "Flow Moss", style: "field", params: { seed: 77, hue: 95, hueSpread: 60, saturation: 0.45 } },
    { name: "Faultline", style: "faultline", params: { seed: 39, hue: 13, saturation: 0.86, speed: 0.6 } },
    { name: "Daybreak", style: "daybreak", params: { seed: 27, hue: 227, saturation: 0.78, speed: 0.45 } }
]

// the entry a bare style name picks (the first library entry of that style)
var STYLE_DEFAULT = { contours: "Contour Indigo", planes: "Shard Field", field: "Flow Rose", grid: "Synth Horizon", terrain: "Overcast Route",
                      faultline: "Faultline", daybreak: "Daybreak" }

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

// choice + params -> { style, name, seed, hue, hueFrom, hueSpread, saturation, bands, scale, speed, fps, renderScale } or null
function resolve(choice, params) {
    var p = (params && typeof params === "object" && !Array.isArray(params)) ? params : {}
    var c = String(choice || "").trim()
    if (!c) return null
    var e = entry(p.entry) || entry(c)
    var style = e ? e.style : (isStyle(c.toLowerCase()) ? c.toLowerCase() : "")
    if (!style) return null
    if (e && isStyle(c.toLowerCase()) && e.style !== c.toLowerCase()) { style = c.toLowerCase(); e = null }
    if (!e) e = entry(STYLE_DEFAULT[style])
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
        speed: num(p.speed, 0, 5, src.speed),
        fps: Math.round(num(p.fps, 1, 60, src.fps)),
        renderScale: num(p.renderScale, 0.25, 1, src.renderScale)
    }
}

// the hue (degrees) of a QML color, for hueFrom; -1 (achromatic) falls back to the entry's own hue
function hueOf(color, fallback) {
    var h = color && typeof color.hslHue === "number" ? color.hslHue : -1
    return h < 0 ? fallback : h * 360
}
