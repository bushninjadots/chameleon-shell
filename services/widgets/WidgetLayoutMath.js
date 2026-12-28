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
var VIS_STYLES = ["radial", "horizon", "strands", "waves", "bars", "mirror", "led", "spikes", "dots", "scope", "liquid", "helix"]
var TELEMETRY_STYLES = ["arc", "gauges", "helix", "rings"]
var NOTES_STYLES = ["list", "floating", "handwritten", "terminal"]
var MEDIA_STYLES = ["orb", "vinyl", "tape", "spectrum", "liquid"]
var LYRICS_STYLES = ["sheet", "line", "poster"]
var GAMES_STYLES = ["cover", "picture", "strip"]
var WEEK_STYLES = ["days", "cover", "strip"]
var SONGS_STYLES = ["top", "song", "strip"]
var WIKI_STYLES = ["page", "short", "records"]
var PAPER_STYLES = ["page", "column", "strip"]
var HERDR_STYLES = ["list", "heart"]
var TONES = ["prism", "signal", "mono"]
var FILLS = ["glass", "tinted", "solid", "frameless"]

var CATALOG = {
    clock:      { label: "Clock",      w: 260, h: 120, minW: 130, minH: 80,  maxW: 680, maxH: 380, card: "" },
    media:      { label: "Media",      w: 300, h: 170, minW: 240, minH: 130, maxW: 460, maxH: 280, card: "MediaCard.qml" },
    lyrics:     { label: "Lyrics",     w: 560, h: 432, minW: 240, minH: 96,  maxW: 1920, maxH: 1080, card: "" },
    games:      { label: "Games",      w: 640, h: 288, minW: 256, minH: 80,  maxW: 1920, maxH: 1080, card: "" },
    week:       { label: "Your week",  w: 704, h: 304, minW: 256, minH: 96,  maxW: 1920, maxH: 1080, card: "" },
    songs:      { label: "Your songs", w: 512, h: 448, minW: 256, minH: 96, maxW: 1920, maxH: 1080, card: "" },
    wiki:       { label: "Artist wiki", w: 560, h: 544, minW: 256, minH: 112, maxW: 1920, maxH: 1080, card: "" },
    paper:      { label: "Front page", w: 352, h: 496, minW: 192, minH: 96, maxW: 1200, maxH: 1080, card: "" },
    notes:      { label: "Notes",      w: 280, h: 190, minW: 220, minH: 140, maxW: 460, maxH: 360, card: "NotesCard.qml" },
    telemetry:  { label: "Telemetry",  w: 280, h: 190, minW: 220, minH: 150, maxW: 460, maxH: 340, card: "TelemetryCard.qml" },
    calendar:   { label: "Calendar",   w: 280, h: 240, minW: 240, minH: 200, maxW: 420, maxH: 340, card: "CalendarCard.qml" },
    workspaces: { label: "Workspaces", w: 260, h: 112, minW: 200, minH: 96,  maxW: 440, maxH: 200, card: "WorkspacesCard.qml" },
    herdr:      { label: "Agents",     w: 280, h: 176, minW: 220, minH: 132, maxW: 720, maxH: 640, card: "" },
    github:      { label: "GitHub", w: 416, h: 176, minW: 256, minH: 128, maxW: 680, maxH: 320, card: "" },
    sysactivity: { label: "Activity", w: 416, h: 176, minW: 256, minH: 128, maxW: 680, maxH: 320, card: "" },
    gitinfo:     { label: "Git Info", w: 336, h: 208, minW: 256, minH: 144, maxW: 540, maxH: 360, card: "" },
    weather:     { label: "Weather",  w: 368, h: 176, minW: 224, minH: 112, maxW: 540, maxH: 280, card: "" },
    visualizer: { label: "Visualiser", w: 352, h: 160, minW: 192, minH: 112, maxW: 10000, maxH: 2160, card: "" }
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
    if (s === "helix") return { w: 416, h: 208 }
    return { w: 352, h: 160 }
}

var STYLES = {
    clock: CLOCK_STYLES, visualizer: VIS_STYLES, github: GH_STYLES, sysactivity: SYS_ACT_STYLES, gitinfo: GIT_STYLES,
    weather: WEATHER_STYLES, telemetry: TELEMETRY_STYLES, notes: NOTES_STYLES, media: MEDIA_STYLES, lyrics: LYRICS_STYLES,
    games: GAMES_STYLES, week: WEEK_STYLES, songs: SONGS_STYLES, wiki: WIKI_STYLES, paper: PAPER_STYLES, herdr: HERDR_STYLES
}
function stylesFor(type) { return Object.prototype.hasOwnProperty.call(STYLES, type) ? STYLES[type] : [] }

// Types that had no layouts before 2026-12-19 keep "" as their stored default (the widget falls back to its first
// layout): existing and new widgets keep the same saved data, nothing is rewritten.
var EMPTY_DEFAULT_TYPES = ["telemetry", "notes", "media", "herdr"]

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
    if (type === "lyrics" && style === "line") return { w: 832, h: 144 }
    if (type === "lyrics" && style === "poster") return { w: 640, h: 448 }
    if (type === "games" && style === "picture") return { w: 640, h: 352 }
    if (type === "games" && style === "strip") return { w: 768, h: 112 }
    if (type === "week" && style === "cover") return { w: 608, h: 288 }
    if (type === "week" && style === "strip") return { w: 832, h: 128 }
    if (type === "songs" && style === "strip") return { w: 832, h: 112 }
    if (type === "wiki" && style === "short") return { w: 560, h: 224 }
    if (type === "wiki" && style === "records") return { w: 560, h: 400 }
    if (type === "paper" && style === "column") return { w: 240, h: 512 }
    if (type === "paper" && style === "strip") return { w: 576, h: 128 }
    if (type === "herdr" && style === "heart") return { w: 432, h: 256 }
    var spec = specFor(type)
    return { w: spec.w, h: spec.h }
}

// What changes on a widget when it gets another layout. The layouts of the lyrics, the games, the week, the songs, the agents,
// the wiki and the front page need very different room, so one that still has its layout's own size takes the new one's; a size somebody chose stays.
function restyled(item, style) {
    var patch = { style: style }
    if (!["lyrics", "games", "week", "songs", "wiki", "paper", "herdr"].includes(item.type)) return patch
    var was = suggestedSizeFor(item.type, displayStyle(item.type, item.style))
    return item.w === was.w && item.h === was.h ? Object.assign(patch, suggestedSizeFor(item.type, style)) : patch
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

// bounds (optional): the usable display area; its edges and centre lines snap too.
function snapToSiblings(rect, siblings, threshold, bounds) {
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
    if (bounds) {
        var midX = bounds.x + bounds.w / 2, midY = bounds.y + bounds.h / 2
        var edgeX = [[bounds.x, bounds.x], [bounds.x + bounds.w - w, bounds.x + bounds.w], [midX - w / 2, midX]]
        var edgeY = [[bounds.y, bounds.y], [bounds.y + bounds.h - h, bounds.y + bounds.h], [midY - h / 2, midY]]
        for (var e = 0; e < 3; e++) {
            var ex = Math.abs(origX - edgeX[e][0]), ey = Math.abs(origY - edgeY[e][0])
            if (ex < bestDx) { bestDx = ex; x = edgeX[e][0]; guideX = edgeX[e][1] }
            if (ey < bestDy) { bestDy = ey; y = edgeY[e][0]; guideY = edgeY[e][1] }
        }
    }
    if (!isFinite(guideX)) x = snap(origX, GRID)
    if (!isFinite(guideY)) y = snap(origY, GRID)
    return { x: Math.round(x), y: Math.round(y), guideX: guideX, guideY: guideY }
}

function _overlaps(a, b, gap) {
    return a.x < b.x + b.w + gap && b.x < a.x + a.w + gap && a.y < b.y + b.h + gap && b.y < a.y + a.h + gap
}

// The first spot (left to right, then down) where a w x h widget touches no other; null when the display is full.
function freeSpot(list, w, h, bounds) {
    var taken = (Array.isArray(list) ? list : []).filter(function (it) { return it })
    for (var y = bounds.y + 16; y + h <= bounds.y + bounds.h; y += GRID * 2) {
        for (var x = bounds.x + 16; x + w <= bounds.x + bounds.w; x += GRID * 2) {
            var spot = { x: snap(x, GRID), y: snap(y, GRID), w: w, h: h }
            if (spot.x < bounds.x || spot.y < bounds.y || spot.x + w > bounds.x + bounds.w || spot.y + h > bounds.y + bounds.h) continue
            if (!taken.some(function (it) { return _overlaps(spot, it, GRID - 1) })) return spot
        }
    }
    return null
}

// One widget copied to a free spot (or stepped down-right of the original when nothing is free).
function duplicateWidget(list, id, bounds, newId) {
    var arr = Array.isArray(list) ? list.slice() : []
    var src = arr.find(function (it) { return it && it.id === id })
    if (!src) return arr
    var at = freeSpot(arr, src.w, src.h, bounds) || { x: src.x + GRID * 2, y: src.y + GRID * 2 }
    var rect = clampRect({ x: at.x, y: at.y, w: src.w, h: src.h }, bounds, specFor(src.type))
    arr.push(Object.assign({}, src, rect, { id: String(newId || ("w_" + Date.now() + "_" + arr.length)) }))
    return arr
}

// Later in the list draws on top.
function raiseWidget(list, id) {
    var arr = Array.isArray(list) ? list : []
    return arr.filter(function (it) { return !it || it.id !== id }).concat(arr.filter(function (it) { return it && it.id === id }))
}

// Resize from a handle: ex / ey are -1 (left / top edge), 1 (right / bottom edge) or 0; the opposite edge stays put.
// step 1 turns the grid off.
function resizeRect(rect, ex, ey, dx, dy, bounds, spec, step) {
    var g = Number(step) || GRID
    var axis = function (pos, size, dir, delta, lo, hi, min, max) {
        if (!dir) return [pos, size]
        var far = pos + size
        if (dir > 0) return [pos, Math.max(min, Math.min(max, hi - pos, snap(far + delta, g) - pos))]
        var s = Math.max(min, Math.min(max, far - lo, far - snap(pos + delta, g)))
        return [far - s, s]
    }
    var X = axis(rect.x, rect.w, ex, dx, bounds.x, bounds.x + bounds.w, spec.minW, spec.maxW)
    var Y = axis(rect.y, rect.h, ey, dy, bounds.y, bounds.y + bounds.h, spec.minH, spec.maxH)
    return clampRect({ x: X[0], y: Y[0], w: X[1], h: Y[1] }, bounds, spec)
}

// Whether the editor's dock (w x h, centred) covers less at the top of the display than at the bottom; the picked
// widget counts most, a tie stays at the bottom.
function dockAtTop(list, pickedId, w, h, bounds) {
    var x = bounds.x + (bounds.w - w) / 2
    var covered = function (y) {
        return (Array.isArray(list) ? list : []).reduce(function (sum, it) {
            if (!it) return sum
            var ox = Math.min(x + w, it.x + it.w) - Math.max(x, it.x), oy = Math.min(y + h, it.y + it.h) - Math.max(y, it.y)
            return ox > 0 && oy > 0 ? sum + ox * oy * (it.id === pickedId ? 20 : 1) : sum
        }, 0)
    }
    return covered(bounds.y) < covered(bounds.y + bounds.h - h)
}

// Where an editor panel goes beside a widget: right, left, below, above, wherever it fits without covering the widget
// or `avoid` (the dock); otherwise inside the display on the roomier side.
function placePanel(rect, w, h, bounds, avoid) {
    var gap = 12, right = bounds.x + bounds.w, bottom = bounds.y + bounds.h
    var px = Math.max(bounds.x, Math.min(right - w, rect.x)), py = Math.max(bounds.y, Math.min(bottom - h, rect.y))
    var spots = [[rect.x + rect.w + gap, py], [rect.x - w - gap, py], [px, rect.y + rect.h + gap], [px, rect.y - h - gap - 24]]   // above: clear of the widget's name tag
    for (var i = 0; i < spots.length; i++) {
        var s = { x: spots[i][0], y: spots[i][1], w: w, h: h }
        if (s.x < bounds.x || s.y < bounds.y || s.x + w > right || s.y + h > bottom) continue
        if (avoid && _overlaps(s, avoid, 0)) continue
        return { x: Math.round(s.x), y: Math.round(s.y) }
    }
    return { x: Math.round(rect.x + rect.w / 2 > bounds.x + bounds.w / 2 ? bounds.x : right - w), y: Math.round(py) }
}

function addWidget(list, type, bounds, id, extra) {
    var arr = Array.isArray(list) ? list.slice() : []
    var t = CATALOG[type] ? type : "clock"
    var sp = specFor(t)
    var st = (extra && extra.style) || defaultStyle(t)
    var defSz = suggestedSizeFor(t, st)
    var b = bounds || { x: 24, y: 56, w: 1872, h: 980 }
    var offset = (arr.length % 11) * 32
    var low = t === "visualizer" || (t === "lyrics" && st === "line") || (["games", "week", "songs", "paper"].includes(t) && st === "strip")      // these belong at the bottom centre
    var defX = low ? snap(b.x + Math.round((b.w - defSz.w) / 2), GRID) : snap(b.x + 24 + offset, GRID)
    var defY = low ? snap(b.y + b.h - defSz.h - 72, GRID) : snap(b.y + 24 + offset, GRID)
    var placed = extra && (extra.x !== undefined || extra.y !== undefined)
    var free = !placed && arr.some(function (it) { return it && _overlaps({ x: defX, y: defY, w: defSz.w, h: defSz.h }, it, GRID - 1) })
        ? freeSpot(arr, defSz.w, defSz.h, b) : null
    if (free) { defX = free.x; defY = free.y }
    var rect = clampRect({ x: (extra && extra.x !== undefined) ? extra.x : defX, y: (extra && extra.y !== undefined) ? extra.y : defY, w: (extra && extra.w) || defSz.w, h: (extra && extra.h) || defSz.h }, b, sp)
    arr.push({
        id: String(id || ("w_" + Date.now() + "_" + arr.length)),
        type: t,
        style: st,
        tone: (extra && extra.tone) || "prism",
        x: rect.x, y: rect.y, w: rect.w, h: rect.h,
        fill: (extra && extra.fill) || (["lyrics", "games", "week", "songs"].includes(t) ? "frameless" : "tinted"),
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
