.pragma library
// ProceduralCatalog — the procedural wallpapers: Faultline (kept from the pen.dev sandbox, src/config/wallpapers.js),
// Silk (the live SilkField ribbons, components/SilkField.qml) and Koi (ASCII koi in a pond, modules/wallpaper/koi, a port
// of pursurer/ascii-koi, MIT), as style + params, and the resolver
// modules/wallpaper/ProceduralWallpaperContent.qml uses. The other six styles
// (contours, planes, field, grid, terrain, daybreak) were removed in the pen trim. Pure JS: tools/pen-wall-check.mjs
// loads it in vm.
//   layout.wallProcedural        "" (off) | "faultline" | "silk" | "koi" | an entry name; a removed style resolves to null
//   layout.wallProceduralParams  optional object over the entry: { seed, hue, hueSpread, saturation, scale, fps }.
//                                hue may be "signal" | "nominal" to follow that Theme token.
//                                Silk adds { look, palette, crestHue, bodyHue, glowHue, vivid, speed, music, idleFps }: palette "theme" follows
//                                Matugen, a PALETTES key picks its hues, "custom" uses the three hues as given.
//                                Koi adds { count, palette, speed, idleFps, cell }: palette "theme" tints the markings from
//                                Theme.prism*, a KOI_PALETTES key uses its fixed colours (HSL numbers, never hex).
//                                ASCII adds { look, palette, charset, speed, cellSize, density, scale, idleFps }: look is an
//                                ASCII_LOOKS key, palette "look" = the look's own colours, "theme" = Theme.prism*, or an
//                                ASCII_PALETTES key; charset "look" = the look's own ramp or an ASCII_CHARSETS key;
//                                cellSize "sm" | "md" | "lg" | "xl" (Theme.size*).
// Faultline is static: the picture is fixed by the seed (no drift); the shader only redraws while the pointer lens or an
// event ripple is easing, at fps. Silk is live: its ribbons drift at fps while the screen is uncovered.

var STYLES = ["faultline", "silk", "koi", "ascii"]

var BASE = { seed: 7, hue: 205, hueSpread: 60, saturation: 0.55, bands: 9, scale: 1 }

// frame cap while the lens / ripple eases, and render resolution (dots need native pixels)
var RENDER = { faultline: { fps: 30, renderScale: 1 }, silk: { fps: 30, renderScale: 1 }, koi: { fps: 30, renderScale: 1 }, ascii: { fps: 30, renderScale: 1 } }

var ENTRIES = [
    { name: "Faultline", style: "faultline", params: { seed: 39, hue: 13, saturation: 0.86 } },
    { name: "Silk", style: "silk", params: {} },
    { name: "Koi", style: "koi", params: {} },
    { name: "ASCII", style: "ascii", params: {} }
]

var STYLE_DEFAULT = { faultline: "Faultline", silk: "Silk", koi: "Koi", ascii: "ASCII" }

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
        silk: style === "silk" ? silk(p) : null,
        koi: style === "koi" ? koi(p) : null,
        ascii: style === "ascii" ? ascii(p) : null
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

// ── Koi ──
// Koi colour schemes as HSL [hue°, saturation, lightness]; each koi takes the next scheme in turn. red = the saddles,
// white = the skin, black = sanke spots. classic is upstream's four waters (vermilion, gold, sakura, kohaku).
var KOI_WHITE = [40, 0.4, 0.94], KOI_BLACK = [30, 0.09, 0.09]
var KOI_PALETTES = {
    classic: { label: "CLASSIC", schemes: [
        { red: [13, 0.8, 0.56], white: KOI_WHITE, black: KOI_BLACK },
        { red: [7, 0.71, 0.49], white: KOI_WHITE, black: KOI_BLACK },
        { red: [38, 0.78, 0.55], white: [204, 0.18, 0.89], black: [34, 0.4, 0.27] },
        { red: [2, 0.76, 0.72], white: [33, 0.69, 0.94], black: [276, 0.08, 0.25] } ] },
    ogon: { label: "OGON", schemes: [
        { red: [42, 0.85, 0.55], white: [48, 0.55, 0.86], black: [34, 0.4, 0.27] },
        { red: [28, 0.8, 0.52], white: [210, 0.12, 0.9], black: [30, 0.2, 0.2] },
        { red: [45, 0.9, 0.62], white: [40, 0.3, 0.95], black: KOI_BLACK } ] },
    sakura: { label: "SAKURA", schemes: [
        { red: [350, 0.7, 0.7], white: [33, 0.69, 0.94], black: [276, 0.08, 0.25] },
        { red: [2, 0.76, 0.72], white: KOI_WHITE, black: [300, 0.08, 0.22] },
        { red: [330, 0.55, 0.66], white: [20, 0.5, 0.95], black: KOI_BLACK } ] },
    mono: { label: "MONO", schemes: [
        { red: [220, 0.05, 0.42], white: [220, 0.06, 0.92], black: [220, 0.06, 0.1] },
        { red: [220, 0.05, 0.6], white: [40, 0.08, 0.95], black: [220, 0.06, 0.16] } ] }
}
var KOI_PALETTE_KEYS = ["theme", "classic", "ogon", "sakura", "mono"]
// colours that are not the koi's: [dark water, light water] each. The cat paw is black fur with a lighter rim.
var KOI_FIXED = {
    eye: [[30, 0.07, 0.06], [30, 0.11, 0.11]],
    food: [[31, 0.57, 0.55], [28, 0.58, 0.37]],
    foodTop: [[35, 0.8, 0.72], [32, 0.5, 0.55]],
    fur: [[216, 0.14, 0.07], [30, 0.07, 0.06]],
    tex: [[210, 0.1, 0.19], [30, 0.08, 0.2]],
    rim: [[203, 0.08, 0.62], [33, 0.07, 0.31]]
}
var KOI = { count: 9, palette: "classic", speed: 1, idleFps: 10, cell: 1 }

// Koi params -> { count, palette, theme, schemes, fixed, speed, idleFps, cell }; theme = true: the host fills schemes
// with themeSchemes(Theme.prismPrimary / Secondary / Tertiary)
function koi(p) {
    var pal = KOI_PALETTE_KEYS.indexOf(String(p.palette)) >= 0 ? String(p.palette) : KOI.palette
    return {
        count: Math.round(num(p.count, 1, 24, KOI.count)),
        palette: pal,
        theme: pal === "theme",
        schemes: pal === "theme" ? KOI_PALETTES.classic.schemes : KOI_PALETTES[pal].schemes,
        fixed: KOI_FIXED,
        speed: num(p.speed, 0.25, 3, KOI.speed),
        idleFps: Math.round(num(p.idleFps, 2, 30, KOI.idleFps)),
        cell: num(p.cell, 0.7, 1.6, KOI.cell)
    }
}

// the theme's prism colours as koi schemes: each colour's hue and saturation for the saddles, lightness kept where a
// koi marking reads on both light and dark water; an achromatic colour gives grey saddles
function themeSchemes(cols) {
    var out = []
    for (var i = 0; i < cols.length; i++) {
        var c = cols[i], h = c && c.h >= 0 ? c.h : 13
        var s = c && c.h >= 0 ? Math.max(0.55, Math.min(0.9, c.s)) : 0
        var l = Math.max(0.48, Math.min(0.62, c ? c.l : 0.55))
        out.push({ red: [h, s, l], white: KOI_WHITE, black: KOI_BLACK })
    }
    return out.length ? out : KOI_PALETTES.classic.schemes
}

// ── ASCII ──
// Character-cell looks drawn by modules/wallpaper/ascii (one GPU field pass + one glyph pass). Each look names its source:
// ascii.rest (bas3line/ascii, MIT) kit looks, ASCIIGround (Eoic/ASCIIGround, MIT) patterns, or written here. id = the
// shader's look switch (ascii-field.frag); ramp = its own characters faint to strong; palette = its own colours.
var ASCII_LOOKS = [
    { key: "perlin",  id: 0,  label: "DRIFT",    hint: "Fractal noise drifting (ASCIIGround)",  src: "asciiground", palette: "dusk",   ramp: " .:-=+*#%@" },
    { key: "rain",    id: 1,  label: "RAIN",     hint: "Falling character streams (ASCIIGround)", src: "asciiground", palette: "night", ramp: " .:-=+*#%@" },
    { key: "static",  id: 2,  label: "STATIC",   hint: "Faint flickering static (ASCIIGround)",  src: "asciiground", palette: "mono",   ramp: " .:-=+*#%@" },
    { key: "sea",     id: 3,  label: "NIGHT SEA", hint: "Moonlit swell to the horizon (ascii.rest)", src: "ascii.rest", palette: "ocean", ramp: " .-~=≈" },
    { key: "plasma",  id: 4,  label: "PLASMA",   hint: "Soft interference blobs (ascii.rest)",   src: "ascii.rest",  palette: "sunset", ramp: " .:-=+*#%@" },
    { key: "aurora",  id: 5,  label: "AURORA",   hint: "Northern lights over a fjord (ascii.rest)", src: "ascii.rest", palette: "aurora", ramp: " .:|!I" },
    { key: "embers",  id: 6,  label: "EMBERS",   hint: "A fire with sparks curling up (ascii.rest)", src: "ascii.rest", palette: "ember", ramp: " .:-=+*#%@" },
    { key: "snow",    id: 7,  label: "SNOW",     hint: "Snow falling over hills",                src: "original",    palette: "ice",    ramp: " .·+*" },
    { key: "galaxy",  id: 8,  label: "GALAXY",   hint: "A spiral galaxy turning slowly (ascii.rest)", src: "ascii.rest", palette: "space", ramp: " .·:-=+*#@" },
    { key: "warp",    id: 9,  label: "WARP",     hint: "Stars streaming past",                   src: "original",    palette: "night",  ramp: " .·+*" },
    { key: "matrix",  id: 10, label: "CODE RAIN", hint: "Glyph columns falling (ascii.rest)",    src: "ascii.rest",  palette: "matrix", ramp: " .:+*" },
    { key: "lava",    id: 11, label: "LAVA LAMP", hint: "Blobs rising and sinking (ascii.rest)", src: "ascii.rest",  palette: "ember",  ramp: " .:-=+*#%@" }
]
// colour stops as [hue°, saturation]: faint, body, highlight. Lightness comes from the theme (dark: light glyphs on the
// base, light: dark glyphs), so every set reads on both. "theme" is not listed: it follows Theme.prism*.
var ASCII_PALETTES = {
    ocean:  { label: "OCEAN",  stops: [[218, 0.42], [202, 0.55], [190, 0.38]] },
    night:  { label: "NIGHT",  stops: [[232, 0.32], [214, 0.42], [205, 0.25]] },
    ember:  { label: "EMBER",  stops: [[352, 0.6], [16, 0.82], [40, 0.9]] },
    aurora: { label: "AURORA", stops: [[272, 0.45], [150, 0.62], [168, 0.55]] },
    matrix: { label: "MATRIX", stops: [[145, 0.45], [132, 0.62], [115, 0.5]] },
    ice:    { label: "ICE",    stops: [[218, 0.22], [204, 0.3], [196, 0.18]] },
    dusk:   { label: "DUSK",   stops: [[262, 0.38], [318, 0.42], [28, 0.6]] },
    sunset: { label: "SUNSET", stops: [[330, 0.48], [14, 0.68], [42, 0.8]] },
    space:  { label: "SPACE",  stops: [[248, 0.32], [224, 0.4], [38, 0.45]] },
    mono:   { label: "MONO",   stops: [[220, 0.04], [220, 0.04], [220, 0.04]] }
}
var ASCII_PALETTE_KEYS = ["look", "theme", "ocean", "night", "ember", "aurora", "matrix", "ice", "dusk", "sunset", "space", "mono"]
// ramps faint to strong (the first is the blank); at most 16 characters (one atlas row)
var ASCII_CHARSETS = {
    classic: { label: "CLASSIC", ramp: " .:-=+*#%@" },
    dots:    { label: "DOTS",    ramp: " .·:•●" },
    lines:   { label: "LINES",   ramp: " .-~=≈" },
    blocks:  { label: "BLOCKS",  ramp: " ░▒▓█" },
    fine:    { label: "FINE",    ramp: " .'`^,:;!i+?*%#" }
}
var ASCII_CHARSET_KEYS = ["look", "classic", "dots", "lines", "blocks", "fine"]
var ASCII_CELLS = ["sm", "md", "lg", "xl"]
var ASCII = { look: "aurora", palette: "look", charset: "look", speed: 1, cellSize: "md", density: 1, scale: 1, idleFps: 15 }

function asciiLook(key) {
    for (var i = 0; i < ASCII_LOOKS.length; i++) if (ASCII_LOOKS[i].key === key) return ASCII_LOOKS[i]
    return null
}

// ASCII params -> { look, id, palette, theme, stops, charset, ramp, speed, cellSize, density, scale, seed, idleFps };
// theme = true: the host fills the stops from Theme.prismSecondary / prismPrimary / prismTertiary
function ascii(p) {
    var lk = asciiLook(String(p.look)) || asciiLook(ASCII.look)
    var pal = ASCII_PALETTE_KEYS.indexOf(String(p.palette)) >= 0 ? String(p.palette) : ASCII.palette
    var used = pal === "look" ? lk.palette : pal
    var cs = ASCII_CHARSET_KEYS.indexOf(String(p.charset)) >= 0 ? String(p.charset) : ASCII.charset
    return {
        look: lk.key,
        id: lk.id,
        palette: pal,
        theme: used === "theme",
        stops: used === "theme" ? null : ASCII_PALETTES[used].stops,
        charset: cs,
        ramp: cs === "look" ? lk.ramp : ASCII_CHARSETS[cs].ramp,
        speed: num(p.speed, 0, 3, ASCII.speed),
        cellSize: ASCII_CELLS.indexOf(String(p.cellSize)) >= 0 ? String(p.cellSize) : ASCII.cellSize,
        density: num(p.density, 0.25, 2, ASCII.density),
        scale: num(p.scale, 0.5, 2, ASCII.scale),
        seed: Math.round(num(p.seed, 0, 100000, 7)),
        idleFps: Math.round(num(p.idleFps, 5, 60, ASCII.idleFps))
    }
}
