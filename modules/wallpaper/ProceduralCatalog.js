.pragma library
// ProceduralCatalog — the procedural wallpapers: Faultline (kept from the pen.dev sandbox, src/config/wallpapers.js) and
// Silk (the live SilkField ribbons, components/SilkField.qml), as style + params, and the resolver
// modules/wallpaper/ProceduralWallpaperContent.qml uses. The other six styles
// (contours, planes, field, grid, terrain, daybreak) were removed in the pen trim. Pure JS: tools/pen-wall-check.mjs
// loads it in vm.
//   layout.wallProcedural        "" (off) | "faultline" | "silk" | an entry name; a removed style resolves to null
//   layout.wallProceduralParams  optional object over the entry: { seed, hue, hueSpread, saturation, scale, fps }.
//                                hue may be "signal" | "nominal" to follow that Theme token.
//                                Silk adds { look, palette, crestHue, bodyHue, glowHue, vivid, speed, music, idleFps }: palette "theme" follows
//                                Matugen, a PALETTES key picks its hues, "custom" uses the three hues as given.
// Faultline is static: the picture is fixed by the seed (no drift); the shader only redraws while the pointer lens or an
// event ripple is easing, at fps. Silk is live: its ribbons drift at fps while the screen is uncovered.

var STYLES = ["faultline", "silk"]

var BASE = { seed: 7, hue: 205, hueSpread: 60, saturation: 0.55, bands: 9, scale: 1 }

// frame cap while the lens / ripple eases, and render resolution (dots need native pixels)
var RENDER = { faultline: { fps: 30, renderScale: 1 }, silk: { fps: 30, renderScale: 1 } }

var ENTRIES = [
    { name: "Faultline", style: "faultline", params: { seed: 39, hue: 13, saturation: 0.86 } },
    { name: "Silk", style: "silk", params: {} }
]

var STYLE_DEFAULT = { faultline: "Faultline", silk: "Silk" }

// Silk colour sets as hues (degrees): crest = the bright dot tips, body = the ribbon, glow = the fold light.
// "theme" is not listed: it follows Theme.prismPrimary / prismSecondary / prismTertiary.
var PALETTES = {
    ember:  { label: "EMBER",  crest: 32,  body: 8,   glow: 345, vivid: 0.85 },
    lagoon: { label: "LAGOON", crest: 172, body: 205, glow: 150, vivid: 0.75 },
    aurora: { label: "AURORA", crest: 140, body: 275, glow: 190, vivid: 0.8 },
    dusk:   { label: "DUSK",   crest: 320, body: 262, glow: 28,  vivid: 0.7 },
    mono:   { label: "MONO",   crest: 220, body: 220, glow: 220, vivid: 0.06 }
}
var PALETTE_KEYS = ["theme", "ember", "lagoon", "aurora", "dusk", "mono", "custom"]
// Silk looks: sea = perspective particle ocean, threads = fine flowing dotted lines, ribbons = the first four-ribbon look
var LOOKS = ["sea", "threads", "ribbons", "aurora", "contours", "vortex"]
var SILK = { look: "sea", palette: "theme", crestHue: 32, bodyHue: 8, glowHue: 345, vivid: 0.8, speed: 1, music: 1, idleFps: 15 }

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
        renderScale: num(p.renderScale, 0.25, 1, src.renderScale),
        silk: style === "silk" ? silk(p) : null
    }
}

function hueNum(v, fallback) { var n = num(v, -720, 720, fallback); return ((n % 360) + 360) % 360 }

// Silk params -> { palette, theme, crest, body, glow (hues), vivid, speed }; theme = true means follow Matugen
function silk(p) {
    var pal = PALETTE_KEYS.indexOf(String(p.palette)) >= 0 ? String(p.palette) : SILK.palette
    var set = PALETTES[pal] || null
    return {
        look: LOOKS.indexOf(String(p.look)) >= 0 ? String(p.look) : SILK.look,
        palette: pal,
        theme: pal === "theme",
        crest: set ? set.crest : hueNum(p.crestHue, SILK.crestHue),
        body: set ? set.body : hueNum(p.bodyHue, SILK.bodyHue),
        glow: set ? set.glow : hueNum(p.glowHue, SILK.glowHue),
        vivid: set ? set.vivid : num(p.vivid, 0, 1, SILK.vivid),
        speed: num(p.speed, 0, 3, SILK.speed),
        music: num(p.music, 0, 1.5, SILK.music),           // music reactivity: 0 off, 1 normal, 1.5 strong
        idleFps: Math.round(num(p.idleFps, 5, 60, SILK.idleFps))   // frame rate while only the slow drift moves
    }
}

// the hue (degrees) of a QML color, for hueFrom; -1 (achromatic) falls back to the entry's own hue
function hueOf(color, fallback) {
    var h = color && typeof color.hslHue === "number" ? color.hslHue : -1
    return h < 0 ? fallback : h * 360
}
