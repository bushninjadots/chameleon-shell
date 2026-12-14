.pragma library

// WidgetLayoutMath — pure catalog, grid/sibling snapping, and bounds clamping for Desktop Widgets.

var GRID = 16

var CATALOG = {
    clock:      { label: "Clock",      w: 220, h: 100, minW: 160, minH: 80,  maxW: 420, maxH: 200, card: "" },
    media:      { label: "Media",      w: 300, h: 170, minW: 240, minH: 130, maxW: 460, maxH: 280, card: "MediaCard.qml" },
    notes:      { label: "Notes",      w: 280, h: 190, minW: 220, minH: 140, maxW: 460, maxH: 360, card: "NotesCard.qml" },
    telemetry:  { label: "Telemetry",  w: 280, h: 190, minW: 220, minH: 150, maxW: 460, maxH: 340, card: "TelemetryCard.qml" },
    calendar:   { label: "Calendar",   w: 280, h: 240, minW: 240, minH: 200, maxW: 420, maxH: 340, card: "CalendarCard.qml" },
    workspaces: { label: "Workspaces", w: 260, h: 112, minW: 200, minH: 96,  maxW: 440, maxH: 200, card: "WorkspacesCard.qml" },
    herdr:      { label: "Agents",     w: 280, h: 176, minW: 220, minH: 132, maxW: 440, maxH: 320, card: "" }
}

var PRESETS = ["minimal", "creator", "cockpit"]

function specFor(type) { return CATALOG[type] || CATALOG.clock }

function snap(val, step) {
    var s = Number(step) || GRID
    return Math.round((Number(val) || 0) / s) * s
}

function clampRect(rect, bounds, spec) {
    var b = bounds || { x: 16, y: 48, w: 1888, h: 1000 }
    var sp = spec || CATALOG.clock
    var w = Math.max(sp.minW, Math.min(sp.maxW, Math.min(b.w, Number(rect.w) || sp.w)))
    var h = Math.max(sp.minH, Math.min(sp.maxH, Math.min(b.h, Number(rect.h) || sp.h)))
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

function addWidget(list, type, bounds, id) {
    var arr = Array.isArray(list) ? list.slice() : []
    var sp = specFor(type)
    var b = bounds || { x: 24, y: 56, w: 1872, h: 980 }
    var offset = (arr.length % 5) * 32
    var rect = clampRect({ x: snap(b.x + 24 + offset, GRID), y: snap(b.y + 24 + offset, GRID), w: sp.w, h: sp.h }, b, sp)
    arr.push({
        id: String(id || ("w_" + Date.now() + "_" + arr.length)),
        type: CATALOG[type] ? type : "clock",
        x: rect.x, y: rect.y, w: rect.w, h: rect.h,
        fill: "glass", opacity: 0.86
    })
    return arr
}

function updateWidget(list, id, patch, bounds) {
    var arr = Array.isArray(list) ? list : []
    return arr.map(function (item) {
        if (!item || item.id !== id) return item
        var merged = Object.assign({}, item, patch || {})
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
        specs.push({ type: "clock", x: rx(240), y: ty, w: 240, h: 116, fill: "glass", opacity: 0.86 })
    } else if (pid === "creator") {
        specs.push({ type: "clock", x: rx(256), y: ty, w: 256, h: 116, fill: "glass", opacity: 0.86 })
        specs.push({ type: "media", x: rx(304), y: ty + 132, w: 304, h: 160, fill: "glass", opacity: 0.86 })
        specs.push({ type: "notes", x: rx(304), y: ty + 308, w: 304, h: 208, fill: "glass", opacity: 0.86 })
    } else if (pid === "cockpit") {
        specs.push({ type: "clock", x: rx(256), y: ty, w: 256, h: 116, fill: "glass", opacity: 0.86 })
        specs.push({ type: "telemetry", x: rx(288), y: ty + 132, w: 288, h: 192, fill: "glass", opacity: 0.86 })
        specs.push({ type: "herdr", x: lx, y: ty, w: 288, h: 176, fill: "glass", opacity: 0.86 })
        specs.push({ type: "media", x: lx, y: snap(b.y + b.h - 176, GRID), w: 304, h: 160, fill: "glass", opacity: 0.86 })
    }
    var out = []
    for (var i = 0; i < specs.length; i++) {
        var sp = specFor(specs[i].type)
        var r = clampRect(specs[i], b, sp)
        out.push({ id: "w_" + pid + "_" + i + "_" + specs[i].type, type: specs[i].type, x: r.x, y: r.y, w: r.w, h: r.h, fill: specs[i].fill, opacity: specs[i].opacity })
    }
    return out
}
