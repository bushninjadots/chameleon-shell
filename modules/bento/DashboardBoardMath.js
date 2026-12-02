.pragma library

// DashboardBoardMath — pure 3-column dynamic-fill board & drag-drop slot geometry (chameleon-aej).
// Adapted from ForeverAlkash/rice HomeTab.qml (default base columns [372, 395, 325], pageGap 14).

var DEFAULT_COLS = [372, 395, 325]

function sanitizeColumns(rawCols, allKeys) {
    var src = Array.isArray(rawCols) ? rawCols : [[], [], []]
    var seen = {}
    var out = [[], [], []]
    for (var ci = 0; ci < 3; ci++) {
        var list = Array.isArray(src[ci]) ? src[ci] : []
        for (var i = 0; i < list.length; i++) {
            var k = String(list[i] || "")
            if (allKeys.indexOf(k) >= 0 && !seen[k]) {
                out[ci].push(k)
                seen[k] = true
            }
        }
    }
    return out
}

function computeColumns(boardW, colBase, gap) {
    var base = Array.isArray(colBase) && colBase.length >= 3 ? colBase : DEFAULT_COLS
    var g = gap === undefined ? 14 : Number(gap)
    var out = [{ x: 0, w: 0 }, { x: 0, w: 0 }, { x: 0, w: 0 }]
    if (!(boardW > 0)) return out
    var share = Math.max(0, boardW - (base[0] + base[1] + base[2] + g * 2)) / 3
    var x = 0
    for (var i = 0; i < 3; i++) {
        out[i].x = x
        out[i].w = Math.round(base[i] + share)
        x += out[i].w + g
    }
    var drift = boardW - g * 2 - (out[0].w + out[1].w + out[2].w)
    out[1].w = Math.max(60, out[1].w + drift)
    out[2].x = out[1].x + out[1].w + g
    return out
}

function fixedHeightFor(spec) {
    if (!spec) return 0
    if (spec.fixed === false || spec.fixed === undefined) return 0
    if (spec.fixed === true) return Number(spec.min) || 162
    return Math.max(0, Number(spec.fixed) || 0)
}

function computeSlots(columns, specs, boardW, boardH, colBase, gap) {
    var g = gap === undefined ? 14 : Number(gap)
    var geo = computeColumns(boardW, colBase, g)
    var out = {}
    for (var k in specs) {
        if (Object.prototype.hasOwnProperty.call(specs, k))
            out[k] = { x: 0, y: 0, w: 0, h: 0, col: -1, index: -1 }
    }
    if (!(boardW > 0 && boardH > 0)) return { geo: geo, slots: out }
    for (var ci = 0; ci < 3; ci++) {
        var keys = columns[ci] || []
        if (keys.length === 0) continue
        var availH = Math.max(56, boardH - g * (keys.length - 1))
        var nat = 0, flexSum = 0, natH = {}
        for (var i = 0; i < keys.length; i++) {
            var key = keys[i]
            var fh = fixedHeightFor(specs[key])
            var h = fh > 0 ? fh : (Number(specs[key] && specs[key].min) || 150)
            natH[key] = h
            nat += h
            if (fh <= 0) flexSum += h
        }
        var delta = availH - nat
        for (var j = 0; j < keys.length; j++) {
            var ky = keys[j]
            var fh2 = fixedHeightFor(specs[ky])
            var hh = natH[ky]
            if (delta >= 0) hh += (fh2 <= 0 && flexSum > 0) ? delta * (natH[ky] / flexSum) : 0
            else hh = Math.max(56, hh * (availH / Math.max(1, nat)))
            out[ky] = { x: geo[ci].x, y: 0, w: geo[ci].w, h: Math.round(hh), col: ci, index: j }
        }
        var y = 0, sumH = 0
        for (var m = 0; m < keys.length; m++) {
            var km = keys[m]
            out[km].y = y
            y += out[km].h + g
            sumH += out[km].h
        }
        var over = sumH - availH
        if (over > 0) {
            var last = keys[keys.length - 1]
            out[last].h = Math.max(56, out[last].h - Math.round(over))
        }
    }
    return { geo: geo, slots: out }
}

function colAt(geo, bx, gap) {
    var half = (gap === undefined ? 14 : Number(gap)) / 2
    for (var ci = 0; ci < 3; ci++) {
        if (geo[ci].w > 0 && bx >= geo[ci].x - half && bx <= geo[ci].x + geo[ci].w + half) return ci
    }
    return -1
}

function insertAt(columns, slots, ci, by, key) {
    var col = columns[ci] || []
    var remaining = col.filter(function (k) { return k !== key })
    var idx = remaining.length
    for (var i = 0; i < remaining.length; i++) {
        var s = slots[remaining[i]]
        if (s && by < s.y + s.h / 2) { idx = i; break }
    }
    return { idx: idx, remaining: remaining }
}

function dropHintRect(geo, slots, columns, ci, idx, key, gap) {
    if (ci < 0 || ci >= 3) return { visible: false, x: 0, y: 0, w: 0, h: 4 }
    var g = gap === undefined ? 14 : Number(gap)
    var ins = insertAt(columns, slots, ci, key !== undefined ? 0 : 0, key)
    var remaining = columns[ci].filter(function (k) { return k !== key })
    var colX = geo[ci].x, colW = geo[ci].w
    var hy = 0
    if (idx === 0) hy = remaining.length && slots[remaining[0]] ? slots[remaining[0]].y - g / 2 : 0
    else if (slots[remaining[idx - 1]]) hy = slots[remaining[idx - 1]].y + slots[remaining[idx - 1]].h + g / 2
    return { visible: true, x: colX, y: Math.round(hy - 2), w: colW, h: 4 }
}

function moveWidget(columns, key, targetCol, targetIdx) {
    var cols = [columns[0].slice(), columns[1].slice(), columns[2].slice()]
    if (targetCol < 0 || targetCol > 2) return cols
    for (var c = 0; c < 3; c++) {
        var pos = cols[c].indexOf(key)
        if (pos >= 0) cols[c].splice(pos, 1)
    }
    cols[targetCol].splice(Math.max(0, Math.min(targetIdx, cols[targetCol].length)), 0, key)
    return cols
}

function removeWidget(columns, key) {
    return [columns[0].filter(function (k) { return k !== key }),
            columns[1].filter(function (k) { return k !== key }),
            columns[2].filter(function (k) { return k !== key })]
}

function addWidget(columns, key) {
    var cols = removeWidget(columns, key)
    var best = 0
    for (var i = 1; i < 3; i++) {
        if (cols[i].length < cols[best].length) best = i
    }
    cols[best].push(key)
    return cols
}
