.pragma library

// ContextRules — non-destructive runtime modifiers per contextual profile.
// Never mutates persisted state/*.json; consumers react to these read-only modifiers.

var VISUAL_DEFAULTS = {
    coding: { inkGlyph: "trilobe", inkBackdrop: "contours", barQuiet: false },
    music: { inkGlyph: "spiral", inkBackdrop: "aurora", barQuiet: false },
    focus: { inkGlyph: "eclipse", inkBackdrop: "threads", barQuiet: true },
    presentation: { inkGlyph: "", inkBackdrop: "", barQuiet: true }
}

function effects(profile, customOverrides, adaptVisuals) {
    var p = String(profile || "normal")
    var lowMotion = p === "gaming" || p === "battery"
    var adapt = adaptVisuals !== false && p !== "off" && p !== "normal"
    var def = Object.prototype.hasOwnProperty.call(VISUAL_DEFAULTS, p) ? VISUAL_DEFAULTS[p] : {}
    var ov = (customOverrides && typeof customOverrides === "object" && Object.prototype.hasOwnProperty.call(customOverrides, p) && customOverrides[p]) || {}
    var inkGlyphOverride = adapt ? (typeof ov.inkGlyph === "string" ? ov.inkGlyph : (def.inkGlyph || "")) : ""
    var inkBackdropOverride = adapt ? (typeof ov.inkBackdrop === "string" ? ov.inkBackdrop : (def.inkBackdrop || "")) : ""
    var barQuiet = adapt ? (typeof ov.barQuiet === "boolean" ? ov.barQuiet : Boolean(def.barQuiet)) : (p === "presentation")
    if (lowMotion) {
        inkBackdropOverride = ""
    }
    return {
        lowMotion: lowMotion,
        suspendInkBackdrop: lowMotion,
        pointerInkOverride: lowMotion ? "off" : "",
        suspendHyprFx: lowMotion,
        suspendOverlays: p === "gaming" || p === "presentation",
        pollScale: p === "battery" ? 3.0 : (p === "gaming" ? 2.0 : (p === "focus" || p === "presentation" ? 1.5 : 1.0)),
        quietToasts: p === "gaming" || p === "focus" || p === "presentation",
        hideAllToasts: p === "presentation",
        elevateHerdr: p === "coding",
        expandMedia: p === "music",
        inkGlyphOverride: inkGlyphOverride,
        inkBackdropOverride: inkBackdropOverride,
        barQuiet: barQuiet
    }
}

// a full-screen game holds still what moves, whatever the profile; notifications keep the profile's own rules
function paused(fx) {
    return Object.assign({}, fx, { lowMotion: true, suspendInkBackdrop: true, pointerInkOverride: "off", suspendOverlays: true,
        inkBackdropOverride: "", pollScale: Math.max(2.0, fx.pollScale) })
}

function summaryTag(profile, fx) {
    var p = String(profile || "normal")
    var f = fx || effects(p)
    if (p === "gaming" || p === "battery") return "LOW MOTION"
    var parts = []
    if (f.inkGlyphOverride) parts.push(f.inkGlyphOverride.toUpperCase())
    if (f.inkBackdropOverride && f.inkBackdropOverride !== "off") parts.push(f.inkBackdropOverride.toUpperCase())
    if (f.barQuiet) parts.push("QUIET")
    return parts.join(" · ")
}
