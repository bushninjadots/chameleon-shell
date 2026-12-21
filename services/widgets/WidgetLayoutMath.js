.pragma library

// WidgetLayoutMath — pure catalog, clock styles, Matugen tone/fill modes, snapping & clamping for Desktop Widgets.

var GRID = 16
// Layouts (saved as "style"). Append only: saved ids never change. The first entry is the default an empty or unknown
// saved style resolves to, so the look a type had before it had layouts ("arc", "list", "orb") stays first.
var GH_STYLES = ["heatmap", "skyline", "compact", "constellation", "fingerprint", "circular"]
var SYS_ACT_STYLES = ["heatmap", "coding", "rhythm", "contours", "radial", "landscape"]
var GIT_STYLES = ["focus", "radar"]
var WEATHER_STYLES = ["forecast", "compact", "illustration", "atmosphere", "orbit"]
var CLOCK_STYLES = ["orb", "editorial", "analog", "split", "dotmatrix", "vertical", "liquid"]
var VIS_STYLES = ["radial", "horizon", "strands", "waves", "bars", "mirror", "led", "spikes", "dots", "scope", "liquid"]
var TELEMETRY_STYLES = ["arc", "gauges", "helix", "rings"]
var NOTES_STYLES = ["list", "floating", "handwritten", "terminal"]
var MEDIA_STYLES = ["orb", "vinyl", "tape", "spectrum", "liquid"]
var TONES = ["prism", "signal", "mono"]
var FILLS = ["glass", "tinted", "solid", "frameless"]

var CATALOG = {
    clock:      { label: "Clock",      w: 260, h: 120, minW: 130, minH: 80,  maxW: 680, maxH: 380, card: "" },
    media:      { label: "Media",      w: 300, h: 170, minW: 240, minH: 130, maxW: 460, maxH: 280, card: "MediaCard.qml" },
    notes:      { label: "Notes",      w: 280, h: 190, minW: 220, minH: 140, maxW: 460, maxH: 360, card: "NotesCard.qml" },
    telemetry:  { label: "Telemetry",  w: 280, h: 190, minW: 220, minH: 150, maxW: 460, maxH: 340, card: "TelemetryCard.qml" },
    calendar:   { label: "Calendar",   w: 280, h: 240, minW: 240, minH: 200, maxW: 420, maxH: 340, card: "CalendarCard.qml" },
    workspaces: { label: "Workspaces", w: 260, h: 112, minW: 200, minH: 96,  maxW: 440, maxH: 200, card: "WorkspacesCard.qml" },
    herdr:      { label: "Agents",     w: 280, h: 176, minW: 220, minH: 132, maxW: 440, maxH: 320, card: "" },
    github:      { label: "GitHub", w: 416, h: 176, minW: 256, minH: 128, maxW: 680, maxH: 320, card: "" },
    sysactivity: { label: "Activity", w: 416, h: 176, minW: 256, minH: 128, maxW: 680, maxH: 320, card: "" },
    gitinfo:     { label: "Git Info", w: 336, h: 208, minW: 256, minH: 144, maxW: 540, maxH: 360, card: "" },
    weather:     { label: "Weather",  w: 368, h: 176, minW: 224, minH: 112, maxW: 540, maxH: 280, card: "" },
    visualizer: { label: "Visualiser", w: 352, h: 160, minW: 192, minH: 112, maxW: 10000, maxH: 380, card: "" }
}

var PRESETS = ["minimal", "creator", "cockpit", "coding"]

function specFor(type) { return CATALOG[type] || CATALOG.clock }

function suggestedSizeForClock(style) {
    var s = String(style || "orb")
    if (s === "editorial") return { w: 368, h: 208 }
    if (s === "analog") return { w: 224, h: 224 }
    if (s === "split") return { w: 304, h: 144 }
    if (s === "dotmatrix") return { w: 320, h: 128 }
    if (s === "vertical") return { w: 144, h: 288 }
    if (s === "liquid") return { w: 320, h: 160 }
    return { w: 256, h: 116 }
}

function suggestedSizeForVis(style) {
    var s = String(style || "horizon")
    if (s === "radial") return { w: 256, h: 256 }
    if (s === "horizon") return { w: 416, h: 176 }
    return { w: 352, h: 160 }
}

function stylesFor(type) {
    switch (type) {
    case "clock": return CLOCK_STYLES
    case "visualizer": return VIS_STYLES
    case "github": return GH_STYLES
    case "sysactivity": return SYS_ACT_STYLES
    case "gitinfo": return GIT_STYLES
    case "weather": return WEATHER_STYLES
    case "telemetry": return TELEMETRY_STYLES
    case "notes": return NOTES_STYLES
    case "media": return MEDIA_STYLES
    default: return []
    }
}

// Types that had no layouts before 2026-12-19 keep "" as their stored default (the widget falls back to its first
// layout): existing and new widgets keep the same saved data, nothing is rewritten.
var EMPTY_DEFAULT_TYPES = ["telemetry", "notes", "media"]

function defaultStyle(type) {
    if (EMPTY_DEFAULT_TYPES.indexOf(type) >= 0) return ""
    return type === "visualizer" ? "horizon" : stylesFor(type)[0] || ""
}

// Resolve the displayed layout without migrating legacy empty settings.
function displayStyle(type, saved) {
    var styles = stylesFor(type)
    return styles.indexOf(saved) >= 0 ? saved : (defaultStyle(type) || styles[0] || "")
}

function suggestedSizeFor(type, style) {
    if (type === "clock") return suggestedSizeForClock(style)
    if (type === "visualizer") return suggestedSizeForVis(style)
    if (type === "github" && style === "compact") return { w: 288, h: 144 }
    if (type === "sysactivity" && style === "rhythm") return { w: 384, h: 176 }
    if (type === "weather" && style === "compact") return { w: 256, h: 128 }
    if ((type === "github" || type === "sysactivity") && (style === "circular" || style === "radial")) return { w: 256, h: 256 }
    if (type === "telemetry" && style === "rings") return { w: 240, h: 240 }
    if (type === "weather" && style === "orbit") return { w: 320, h: 208 }
    if (type === "media" && (style === "vinyl" || style === "tape")) return { w: 320, h: 176 }
    var spec = specFor(type)
    return { w: spec.w, h: spec.h }
}

function snap(val, step) {
    var s = Number(step) || GRID
    return Math.round((Number(val) || 0) / s) * s
}

function clampRect(rect, bounds, spec) {
    var b = bounds || { x: 16, y: 48, w: 1888, h: 1000 }
    var sp = spec || CATALOG.clock
    var w = Math.min(Math.max(1, Number(b.w) || 1), Math.max(sp.minW, Math.min(sp.maxW, Number(rect.w) || sp.w)))
    var h = Math.min(Math.max(1, Number(b.h) || 1), Math.max(sp.minH, Math.min(sp.maxH, Number(rect.h) || sp.h)))
    var maxX = Math.max(b.x, b.x + b.w - w)
    var maxY = Math.max(b.y, b.y + b.h - h)
    var x = Math.max(b.x, Math.min(maxX, Number(rect.x) || b.x))
    var y = Math.max(b.y, Math.min(maxY, Number(rect.y) || b.y))
    return { x: Math.round(x), y: Math.round(y), w: Math.round(w), h: Math.round(h) }
}

function snapToSiblings(rect, siblings, threshold) {
    var thr = Number(threshold) || 10
    var list = Array.isArray(siblings) ? siblings : []
    var origX = Number(rect.x) || 0, origY = Number(rect.y) || 0
    var x = origX, y = origY, w = Number(rect.w) || 200, h = Number(rect.h) || 100
    var guideX = NaN, guideY = NaN
    var bestDx = thr + 1, bestDy = thr + 1

    for (var i = 0; i < list.length; i++) {
        var s = list[i]
        if (!s || s.id === rect.id) continue
        var sx = Number(s.x) || 0, sy = Number(s.y) || 0, sw = Number(s.w) || 0, sh = Number(s.h) || 0
        var candX = [[sx, sx], [sx + sw - w, sx + sw], [sx + sw + GRID, sx + sw + GRID], [sx - w - GRID, sx - GRID]]
        for (var cx = 0; cx < candX.length; cx++) {
            var dx = Math.abs(origX - candX[cx][0])
            if (dx < bestDx) { bestDx = dx; x = candX[cx][0]; guideX = candX[cx][1] }
        }
        var candY = [[sy, sy], [sy + sh - h, sy + sh], [sy + sh + GRID, sy + sh + GRID], [sy - h - GRID, sy - GRID]]
        for (var cy = 0; cy < candY.length; cy++) {
            var dy = Math.abs(origY - candY[cy][0])
            if (dy < bestDy) { bestDy = dy; y = candY[cy][0]; guideY = candY[cy][1] }
        }
    }
    if (!isFinite(guideX)) x = snap(origX, GRID)
    if (!isFinite(guideY)) y = snap(origY, GRID)
    return { x: Math.round(x), y: Math.round(y), guideX: guideX, guideY: guideY }
}

function addWidget(list, type, bounds, id, extra) {
    var arr = Array.isArray(list) ? list.slice() : []
    var t = CATALOG[type] ? type : "clock"
    var sp = specFor(t)
    var st = (extra && extra.style) || defaultStyle(t)
    var defSz = suggestedSizeFor(t, st)
    var b = bounds || { x: 24, y: 56, w: 1872, h: 980 }
    var offset = (arr.length % 11) * 32
    var defX = t === "visualizer" ? snap(b.x + Math.round((b.w - defSz.w) / 2), GRID) : snap(b.x + 24 + offset, GRID)
    var defY = t === "visualizer" ? snap(b.y + b.h - defSz.h - 72, GRID) : snap(b.y + 24 + offset, GRID)
    var rect = clampRect({ x: (extra && extra.x !== undefined) ? extra.x : defX, y: (extra && extra.y !== undefined) ? extra.y : defY, w: (extra && extra.w) || defSz.w, h: (extra && extra.h) || defSz.h }, b, sp)
    arr.push({
        id: String(id || ("w_" + Date.now() + "_" + arr.length)),
        type: t,
        style: st,
        tone: (extra && extra.tone) || "prism",
        x: rect.x, y: rect.y, w: rect.w, h: rect.h,
        fill: (extra && extra.fill) || "tinted",
        opacity: Number((extra && extra.opacity) ?? 0.88)
    })
    for (var field of ["visual", "typeScale", "motion", "detail"]) {
        if (extra && typeof extra[field] === "string") arr[arr.length - 1][field] = extra[field]
    }
    return arr
}

function updateWidget(list, id, patch, bounds) {
    var arr = Array.isArray(list) ? list : []
    return arr.map(function (item) {
        if (!item || item.id !== id) return item
        var merged = Object.assign({}, item, patch || {})
        if (!["x", "y", "w", "h"].some(function(k) { return patch && patch[k] !== undefined })) return merged
        var rect = clampRect(merged, bounds, specFor(merged.type))
        return Object.assign({}, merged, rect)
    })
}

function removeWidget(list, id) {
    return (Array.isArray(list) ? list : []).filter(function (item) { return item && item.id !== id })
}

function applyPreset(presetId, bounds) {
    var pid = String(presetId || "minimal")
    if (PRESETS.indexOf(pid) < 0) return null
    var b = bounds || { x: 24, y: 56, w: 1872, h: 980 }
    var rx = function (w) { return snap(b.x + b.w - w - 16, GRID) }
    var lx = snap(b.x + 16, GRID)
    var ty = snap(b.y + 16, GRID)
    var specs = []
    if (pid === "minimal") {
        specs.push({ type: "clock", style: "editorial", tone: "prism", x: rx(368), y: ty, w: 368, h: 208, fill: "tinted", opacity: 0.88 })
    } else if (pid === "creator") {
        specs.push({ type: "clock", style: "split", tone: "prism", x: rx(304), y: ty, w: 304, h: 144, fill: "tinted", opacity: 0.88 })
        specs.push({ type: "media", x: rx(304), y: ty + 160, w: 304, h: 160, fill: "tinted", opacity: 0.88 })
        specs.push({ type: "notes", x: rx(304), y: ty + 336, w: 304, h: 208, fill: "glass", opacity: 0.86 })
    } else if (pid === "coding") {
        specs.push({ type: "clock", style: "split", x: lx, y: ty, w: 304, h: 144, fill: "tinted", opacity: 0.88 })
        specs.push({ type: "github", style: "heatmap", x: lx, y: ty + 160, w: 416, h: 176, fill: "tinted", opacity: 0.88 })
        specs.push({ type: "sysactivity", style: "heatmap", x: lx, y: ty + 352, w: 416, h: 176, fill: "tinted", opacity: 0.88 })
        specs.push({ type: "gitinfo", style: "focus", x: rx(336), y: ty, w: 336, h: 208, fill: "tinted", opacity: 0.88 })
        specs.push({ type: "herdr", x: rx(288), y: ty + 224, w: 288, h: 176, fill: "glass", opacity: 0.86 })
        specs.push({ type: "notes", x: rx(288), y: ty + 416, w: 288, h: 192, fill: "glass", opacity: 0.86 })
    } else if (pid === "cockpit") {
        specs.push({ type: "clock", style: "analog", tone: "prism", x: rx(224), y: ty, w: 224, h: 224, fill: "tinted", opacity: 0.88 })
        specs.push({ type: "telemetry", x: rx(288), y: ty + 240, w: 288, h: 192, fill: "tinted", opacity: 0.88 })
        specs.push({ type: "herdr", tone: "prism", x: lx, y: ty, w: 288, h: 176, fill: "glass", opacity: 0.86 })
        specs.push({ type: "media", x: lx, y: snap(b.y + b.h - 176, GRID), w: 304, h: 160, fill: "tinted", opacity: 0.88 })
    }
    var out = []
    for (var i = 0; i < specs.length; i++) {
        var sp = specFor(specs[i].type)
        var r = clampRect(specs[i], b, sp)
        out.push({
            id: "w_" + pid + "_" + i + "_" + specs[i].type,
            type: specs[i].type,
            style: specs[i].style || defaultStyle(specs[i].type),
            tone: specs[i].tone || "prism",
            x: r.x, y: r.y, w: r.w, h: r.h,
            fill: specs[i].fill, opacity: specs[i].opacity
        })
    }
    return out
}
