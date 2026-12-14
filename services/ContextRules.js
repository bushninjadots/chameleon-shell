.pragma library

// ContextRules — non-destructive runtime modifiers per contextual profile.
// Never mutates persisted state/*.json; consumers react to these read-only modifiers.

function effects(profile) {
    var p = String(profile || "normal")
    var lowMotion = p === "gaming" || p === "battery"
    return {
        lowMotion: lowMotion,
        suspendInkBackdrop: lowMotion,
        pointerInkOverride: lowMotion ? "off" : "",
        suspendHyprFx: p === "gaming" || p === "battery",
        suspendOverlays: p === "gaming" || p === "presentation",
        pollScale: lowMotion ? 2.0 : 1.0,
        quietToasts: p === "gaming" || p === "focus" || p === "presentation",
        hideAllToasts: p === "presentation",
        elevateHerdr: p === "coding",
        expandMedia: p === "music"
    }
}
