.pragma library
// WidgetVisuals — the Visual axis of desktop widgets (docs/superpowers/plans/2026-12-19-widget-visuals.md).
// Layout (the saved "style") says WHAT a widget shows; Visual says HOW its marks look. Pure: no QML, loads in node vm.
// Missing or unknown saved values resolve to the defaults here and are never written back (no migration).

var VISUALS = ["original", "inkform", "stencil", "technical", "halftone", "holographic", "editorial",
               "wireframe", "liquid-chrome", "brutalist", "particle"]
var TYPE_SCALES = ["inherit", "compact", "standard", "prominent"]
var MOTIONS = ["inherit", "off", "subtle", "full"]
var DETAILS = ["auto", "low", "high"]
var DEFAULTS = { visual: "original", typeScale: "inherit", motion: "inherit", detail: "auto" }
var ALLOWED = { visual: VISUALS, typeScale: TYPE_SCALES, motion: MOTIONS, detail: DETAILS }
var FIELDS = Object.keys(DEFAULTS)

// what each visual draws beyond its static form (dropped on software rendering, reduced motion or low detail)
var EFFECTS = {
    original: [], inkform: ["pointer"], stencil: [], technical: [], halftone: [],
    holographic: ["shader"], editorial: [], wireframe: [], "liquid-chrome": ["shader"], brutalist: [], particle: ["motion"]
}

function normalize(field, value) {
    var allowed = ALLOWED[field]
    if (!allowed) return undefined
    var v = typeof value === "string" ? value : ""
    return allowed.indexOf(v) >= 0 ? v : DEFAULTS[field]
}

// the four fields of a widget (or a bare fields object), normalized; the input is never mutated
function resolveVisual(widgetOrFields) {
    var src = widgetOrFields || {}
    var out = {}
    for (var i = 0; i < FIELDS.length; i++) out[FIELDS[i]] = normalize(FIELDS[i], src[FIELDS[i]])
    return out
}

// a visual-only (or other single-field) patch: null unless the field is known and the value allowed
function patch(field, value) {
    var allowed = ALLOWED[field]
    if (!allowed || allowed.indexOf(value) < 0) return null
    var p = {}
    p[field] = value
    return p
}

// "Apply visual to this display": patch every existing widget of one output's list; an empty list stays empty.
// null when the field or value is not allowed (nothing is written).
function applyToAll(list, field, value) {
    var p = patch(field, value)
    if (!p) return null
    return (Array.isArray(list) ? list : []).map(function (it) { return it ? Object.assign({}, it, p) : it })
}

// static form always; effects only where the renderer, motion policy and size allow; compact under 1.25x the minimum
function capabilities(type, layout, visual, spec) {
    var v = normalize("visual", visual)
    var sp = spec || {}
    return {
        type: String(type || ""), layout: String(layout || ""), visual: v,
        staticForm: true,
        effects: EFFECTS[v].slice(),
        compactBelow: { w: Math.round((Number(sp.minW) || 0) * 1.25), h: Math.round((Number(sp.minH) || 0) * 1.25) },
        compactVariant: v === "original" ? "" : v + "-compact"
    }
}

// Only visual renderer errors are session-wide. A missing widget or unavailable
// data must not disable a visual. A .pragma library shares this across frames.
var failedVisuals = []
var visualContexts = []

function attach(ctx) {
    if (visualContexts.indexOf(ctx) < 0) visualContexts.push(ctx)
    ctx.failed = failedVisuals
}

function detach(ctx) {
    var i = visualContexts.indexOf(ctx)
    if (i >= 0) visualContexts.splice(i, 1)
}

function failVisual(id) {
    if (VISUALS.indexOf(id) <= 0 || failedVisuals.indexOf(id) >= 0) return false
    failedVisuals = failedVisuals.concat([id])
    visualContexts.slice().forEach(function(ctx) { if (ctx) ctx.failed = failedVisuals })
    return true
}

function needsMask(id) {
    return id === "stencil" || id === "halftone" || id === "liquid-chrome"
}

// env: { reducedMotion, software, w, h, minW, minH, failed: [visual ids that could not load this session] }
function resolve(widgetData, env) {
    var e = env || {}
    var f = resolveVisual(widgetData)
    var fallback = ""
    var failed = Array.isArray(e.failed) ? e.failed : []
    var visual = f.visual
    if (failed.indexOf(visual) >= 0) { fallback = "visual " + visual + " failed to load: Original for this session"; visual = "original" }
    var w = Number(e.w) || 0, h = Number(e.h) || 0
    var compact = f.detail === "low" || (w > 0 && Number(e.minW) > 0 && w < Number(e.minW) * 1.25)
                  || (h > 0 && Number(e.minH) > 0 && h < Number(e.minH) * 1.25)
    var motionOn = !e.reducedMotion && f.motion !== "off"
    // every effect (pointer ink, shader glow, moving particles) is dropped with motion off or reduced: static forms only
    var effects = motionOn && !e.software && !compact && f.detail !== "low" && EFFECTS[visual].length > 0
    return {
        visual: visual, saved: f.visual, typeScale: f.typeScale, motion: f.motion, detail: f.detail,
        motionOn: motionOn, effects: effects,
        compact: compact, fallback: fallback
    }
}

// every (type, layout) the registry knows: named layouts, plus one "" entry for each single-layout type
function matrix(WM) {
    var out = []
    var types = Object.keys(WM.CATALOG)
    for (var i = 0; i < types.length; i++) {
        var styles = WM.stylesFor(types[i])
        if (!styles.length) out.push({ type: types[i], layout: "" })
        for (var j = 0; j < styles.length; j++) out.push({ type: types[i], layout: styles[j] })
    }
    return out
}
