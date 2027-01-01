.pragma library
.import "../theme/Oklch.js" as Ok
.import "../hypr/HyprOptions.js" as Options

// ShadowLook — the looks of a shadow, and what each one is on the wallpaper of the moment. One set of numbers for app windows
// (Hyprland draws those: decoration:shadow, 0.57) and for desktop widgets (components/SoftShadow.qml), so they match.
// Pure, checked by tools/shadow-check.mjs.

var LOOKS = ["auto", "soft", "halo", "hard", "off"]
// range: px it fades over · power: how fast · scale: of the window · x, y: where it falls · alpha: how dark at the edge
// near: a second, tight shadow right at the edge, for widgets only (Hyprland draws one a window, and that with `power`)
var KINDS = {
    soft: { range: 88, power: 3, scale: 0.98, x: 0, y: 26, alpha: 0.72 },
    halo: { range: 68, power: 3, scale: 1, x: 0, y: 0, alpha: 0.44 },
    hard: { range: 0, power: 1, scale: 1, x: 12, y: 12, alpha: 0.78 }
}
// the same on a widget: it is smaller than a window, lies closer to the wallpaper, and SoftShadow fades more evenly than Hyprland
var ON_WIDGET = {
    soft: { range: 76, scale: 1, x: 0, y: 18, alpha: 0.62, near: 0.24 },
    halo: { range: 84, scale: 1, x: 0, y: 0, alpha: 0.54, near: 0 },
    hard: { range: 0, scale: 1, x: 9, y: 9, alpha: 0.72, near: 0 }
}
// and under a bar or a panel: those are thin, and lie right on top of windows
var ON_PANEL = {
    soft: { range: 72, scale: 1, x: 0, y: 14, alpha: 0.56, near: 0.1 },
    halo: { range: 60, scale: 1, x: 0, y: 0, alpha: 0.5, near: 0 },
    hard: { range: 0, scale: 1, x: 7, y: 7, alpha: 0.72, near: 0 }
}
var LIMITS = { size: [0.4, 1.8], strength: [0.2, 1.6], drop: [0, 2], side: [-2, 2] }
// The parts of the desktop that can each have a shadow of their own (layout.shadows.parts); what a part does not choose is as for all
var PANELS = ["bar", "popups", "control", "launcher", "notes", "dock", "panels"]
var PARTS = ["windows", "widgets", "words"].concat(PANELS)
var BRIGHT = 0.18      // linear luminance: a darker wallpaper than this swallows a dark shadow

function look(v, fallback) { return LOOKS.indexOf(v) >= 0 ? v : fallback || "auto" }
function dial(name, v) {
    var n = Number(v), l = LIMITS[name]
    return v === undefined || v === null || v === "" || !isFinite(n) ? (name === "side" ? 0 : 1) : Math.max(l[0], Math.min(l[1], n))
}
// the look to draw: "auto" is a soft dark shadow on a bright wallpaper, a glow in its own colour on a dark one
function kind(v, luma) { var l = look(v); return l === "auto" ? (Number(luma) > BRIGHT ? "soft" : "halo") : l }

// tint: the wallpaper's hue { h, c } (WallInk.tint). panel: under a bar or a panel the glow is nearly grey: a coloured one around
// every open panel looked like the accent, which says what has the focus. -> { r, g, b }, 0..1
function colour(kindName, luma, tint, panel) {
    var h = tint ? tint.h : 0, c = Math.max(0, tint ? tint.c : 0)
    function at(l, most, share) { var o = Ok.fromOklch({ l: l, c: Math.min(most, c * share), h: h, a: 1 }); return { r: o.r, g: o.g, b: o.b } }
    if (kindName === "halo") return panel ? at(0.55, 0.03, 0.4) : at(0.72, 0.16, 2.4)
    if (kindName === "hard" && !(Number(luma) > BRIGHT)) return at(0.6, 0.14, 2.2)      // black on black is nothing
    return at(0.13, 0.04, 0.6)
}

// A widget's own choice on top of the one for all: "auto" takes that look, and the dials multiply
function together(w, all) {
    var o = {}, a = all || {}
    w = w || {}
    var own = look(w.shadow)
    for (var k in w) o[k] = w[k]
    o.shadow = own === "auto" ? look(a.look) : own
    o.shadowSize = dial("size", w.shadowSize) * dial("size", a.size)
    o.shadowStrength = dial("strength", w.shadowStrength) * dial("strength", a.strength)
    o.shadowDrop = dial("drop", w.shadowDrop) * dial("drop", a.drop)
    o.shadowSide = dial("side", w.shadowSide) + dial("side", a.side)
    return o
}
// One part's: its own choice on top of the one for all, in the same way. -> { look, size, strength, drop, side }, and the rest of `shadows`.
// panels: false is an older switch that took the shadow from all bars and panels
function forPart(shadows, id) {
    var all = shadows || {}, own = (all.parts || {})[id] || {}, o = {}
    var t = together({ shadow: own.look, shadowSize: own.size, shadowStrength: own.strength, shadowDrop: own.drop, shadowSide: own.side }, all)
    for (var k in all) o[k] = all[k]
    o.look = own.look === undefined && all.panels === false && PANELS.indexOf(id) >= 0 ? "off" : t.shadow
    o.size = t.shadowSize; o.strength = t.shadowStrength; o.drop = t.shadowDrop; o.side = t.shadowSide
    return o
}

// want: { look, size, strength, drop }. lit: the mouse is a lamp there, so that a dark shadow shows. -> null when there is none, else everything a drawer needs
function resolve(want, luma, tint, widget, lit) {
    var w = want || {}, name = lit && look(w.look) === "auto" ? "soft" : kind(w.look, luma), k = (widget === "panel" ? ON_PANEL : widget ? ON_WIDGET : KINDS)[name]
    if (!k) return null
    var size = dial("size", w.size), drop = dial("drop", w.drop), hard = name === "hard"
    var side = Math.round(dial("side", w.side) * (hard ? k.x : k.y || 14) * Math.min(1.3, size))
    return {
        kind: name, sharp: hard, power: k.power || 1, scale: k.scale,
        range: hard ? 0 : Math.round(Math.max(4, Math.min(100, k.range * size))),        // Hyprland stops at 100
        x: Math.round(hard ? k.x * size * drop : 0) + side, side: side,       // side: the part of x that no light moves
        y: Math.round(name === "halo" ? Math.max(0, drop - 1) * 28 : (hard ? k.y : k.y * Math.min(1.3, size)) * drop),
        alpha: Math.min(1, k.alpha * dial("strength", w.strength)),
        near: Math.min(0.6, (k.near || 0) * dial("strength", w.strength)),
        colour: colour(name, luma, tint, widget === "panel")
    }
}

// ── bars and panels ── Hyprland frosts what lies behind a glass window wherever that is less clear than ignore_alpha. The panel is
// to be frosted, its shadow in the same window is not: so the line goes between the two. opacities: those of the bars.
var FROST = 0.05
function frostFrom(opacities) {
    var low = opacities.reduce(function (m, o) { var n = Number(o); return o !== null && isFinite(n) ? Math.min(m, n) : m }, 1)
    return Math.round(Math.max(FROST, Math.min(0.41, low - 0.08)) * 100) / 100
}
// a panel's shadow (resolve(…, "panel")), no darker than stays under that line. A hard one lies so close that frost does not show
function forPanel(s, frost) {
    if (!s || s.sharp) return s
    var peak = 0.93 * s.alpha + s.near, k = Math.min(1, Math.max(0, frost - 0.02) / peak), o = {}
    for (var key in s) o[key] = s[key]
    o.alpha = s.alpha * k; o.near = s.near * k
    return o
}

// shadows: ShellState.layout.shadows, s: resolve() of it, rgba: a function that writes { r, g, b }, alpha for Hyprland.
// The unfocused windows' shadow is half as strong, or none. Without `enabled`: whoever asks knows whether it is on.
function hyprOptions(shadows, s, rgba) {
    if (!s) return {}
    return { range: s.range, render_power: s.power, sharp: s.sharp, scale: s.scale, offset: s.x + " " + s.y,
             color: rgba(s.colour, s.alpha), color_inactive: rgba(s.colour, (shadows || {}).focusedOnly === true ? 0 : s.alpha * 0.5) }
}

// apps without a shadow, as window classes; a regular expression that names exactly them
function skipped(shadows) {
    var l = (shadows || {}).skip
    return Array.isArray(l) ? l.filter(function (c, i) { return typeof c === "string" && c !== "" && l.indexOf(c) === i }) : []
}
function classRegex(list) { return "^(" + list.map(function (c) { return c.replace(/[\\^$.*+?()[\]{}|]/g, "\\$&") }).join("|") + ")$" }
// Hyprland window rules, applied in order: the shell's come last, so they win over a no_shadow in the user's own files.
// Naming a rule again changes it, so the same lines work in the saved file and live.
function ruleLua(shadows, on) {
    var skip = skipped(shadows)
    return ['pcall(hl.window_rule, { name = "chameleon-shadow", enabled = ' + (on ? "true" : "false") + ', match = { class = ".+" }, no_shadow = false })',
            'pcall(hl.window_rule, { name = "chameleon-shadow-skip", enabled = ' + (on && skip.length ? "true" : "false") + ", match = { class = "
                + Options.toLua(skip.length ? classRegex(skip) : "^$") + " }, no_shadow = true })"]
}
function toggled(shadows, cls, on) {
    var rest = skipped(shadows).filter(function (c) { return c !== cls })
    return on ? rest : rest.concat([cls])
}

// what a widget saves about its shadow, all of it, so that giving it to another widget also takes back what that one had
function ofWidget(w) { return { shadow: look((w || {}).shadow), shadowSize: dial("size", (w || {}).shadowSize), shadowStrength: dial("strength", (w || {}).shadowStrength), shadowDrop: dial("drop", (w || {}).shadowDrop), shadowSide: dial("side", (w || {}).shadowSide) } }

// ── widgets without a panel ── their shadow has the shape of their letters and drawings (components/TextShade.qml)
// by itself (auto) all but the visualiser have one: that can be as wide as the screen and never stands still
function byItself(type) { return type !== "visualizer" }
// want: the widget. shade: the wallpaper's own dark (WallInk). -> null, or { shade, strength, reach, lift, x, y }
// calm: the words can be read there without help, so theirs may be a real shadow, darker than the wallpaper
function letters(want, shade, tint, calm) {
    var w = want || {}, l = look(w.shadow)
    if (l === "off" || l === "auto" && !byItself(w.type)) return null
    var size = dial("size", w.shadowSize), strong = dial("strength", w.shadowStrength), drop = dial("drop", w.shadowDrop), side = Math.round(5 * dial("side", w.shadowSide))
    var pale = shade && shade.g > 0.5      // dark words on a bright wallpaper: they glow pale
    if (l === "halo") return { shade: Ok.fromOklch({ l: pale ? 0.97 : 0.52, c: Math.min(pale ? 0.03 : 0.16, Math.max(0, tint ? tint.c : 0) * 2.4), h: tint ? tint.h : 0, a: 1 }),
                               strength: Math.min(1, 0.7 * strong), reach: 16 * size, lift: 5.5, x: side, side: side, y: Math.round(Math.max(0, drop - 1) * 6) }
    if (l === "hard") return { shade: shade, strength: Math.min(1, 0.6 * strong), reach: 0.4, lift: 2.2, x: Math.round(2 * size * drop) + side, side: side, y: Math.round(2 * size * drop) }   // the letters again, as thin as they are
    if (pale && (l === "soft" || calm)) return { shade: Ok.fromOklch({ l: 0.27, c: Math.min(0.05, Math.max(0, tint ? tint.c : 0)), h: tint ? tint.h : 0, a: 1 }),
                                                 strength: Math.min(0.8, 0.42 * strong), reach: 9 * size, lift: 3.2, x: side, side: side, y: Math.round(6 * size * drop) }
    return { shade: shade, strength: Math.min(1, 0.85 * strong), reach: 13 * size, lift: 8, x: side, side: side, y: Math.round((l === "soft" ? 4 : 0) * drop + (l === "auto" ? (drop - 1) * 6 : 0)) }
}
