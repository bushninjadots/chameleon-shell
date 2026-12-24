.pragma library

// CanvasMath — pure world-space layout, camera transforms, drop tiling previews, and search ranking
// shared between modules/overview/canvas/*.qml and tools/canvas-overview-check.mjs.

function clamp(v, a, b) { return Math.max(a, Math.min(b, v)) }
function lerp(a, b, t) { return a + (b - a) * t }
function smooth(a, b, t) {
    if (b === a) return t >= b ? 1 : 0
    const u = clamp((t - a) / (b - a), 0, 1)
    return u * u * (3 - 2 * u)
}

function easeOutQuart(u) {
    const inv = 1 - clamp(u, 0, 1)
    return 1 - inv * inv * inv * inv
}

function openingPose(i, n, t, slot, isActive, cw, ch) {
    const u = clamp(t, 0, 1)
    const tx = slot.x + slot.w * 0.5
    const ty = slot.y + slot.h * 0.5
    const lag = isActive ? 0 : (n > 1 ? Math.min(0.24, 0.045 * i) : 0)
    const localU = clamp((u - lag) / Math.max(0.01, 1 - lag), 0, 1)
    const e = easeOutQuart(localU)
    const opacity = smooth(lag, Math.min(1, lag + 0.38), u)
    return {
        x: tx,
        y: ty + 10 * (1 - e),
        scale: lerp(0.95, 1, e),
        depth: 0,
        face: 0,
        opacity: opacity
    }
}


// Build sorted real workspaces (id > 0, deduped), include activeId even if empty, plus a trailing +NEW card.
// takenIds: every positive workspace id on every monitor, so +NEW never names a workspace that exists elsewhere.
// cap: at most this many real cards (the active one always kept); the rest are reported by workspaceOverflow().
function _realWorkspaces(workspaces, activeId) {
    const seen = {}
    const out = []
    const src = workspaces || []
    for (let i = 0; i < src.length; i++) {
        const ws = src[i]
        if (!ws || !(ws.id > 0) || seen[ws.id]) continue
        seen[ws.id] = true
        out.push({ id: ws.id, name: String(ws.name || ""), isNew: false })
    }
    if (activeId > 0 && !seen[activeId]) out.push({ id: activeId, name: "", isNew: false })
    if (out.length === 0) out.push({ id: 1, name: "", isNew: false })
    out.sort(function (a, b) { return a.id - b.id })
    return out
}
function workspaceList(workspaces, activeId, takenIds, cap) {
    const all = _realWorkspaces(workspaces, activeId)
    let out = all
    if (cap > 0 && out.length > cap) {
        const act = out.filter(w => w.id === activeId)
        out = out.filter(w => w.id !== activeId).slice(0, cap - act.length).concat(act)
        out.sort(function (a, b) { return a.id - b.id })
    }
    const taken = {}
    all.forEach(w => { taken[w.id] = true })
    const extra = takenIds || []
    for (let i = 0; i < extra.length; i++) if (extra[i] > 0) taken[extra[i]] = true
    let free = 1
    while (taken[free]) free++
    out.push({ id: free, name: "", isNew: true })
    return out
}
// real workspaces left off the canvas by workspaceList's cap
function workspaceOverflow(workspaces, activeId, cap) {
    const n = _realWorkspaces(workspaces, activeId).length
    return cap > 0 ? Math.max(0, n - cap) : 0
}

// Does the +NEW card sit as a small card beside the last row? Only with one column per side and at most 4 real cards.
function compactNew(list, cols) {
    const n = (list || []).length
    return !(cols > 1) && n >= 2 && n <= 5 && list[n - 1].isNew === true
}

// The biggest card that fits the free area at 1:1, so labels, gaps and the clock keep their size however many workspaces
// there are. One column per side; two per side once that makes clearly bigger cards. label: the height under each card.
function flankFit(list, availW, availH, aspect, gapX, gapY, label, maxW) {
    const n = Math.max(1, (list || []).length)
    let best = null
    for (let cols = 1; cols <= 2; cols++) {
        const small = compactNew(list, cols), cells = small ? n - 1 : n
        const rows = Math.ceil(cells / (2 * cols))
        const side = availW / 2 - gapX / 2                  // the spine stays centred, so both sides get the same room
        const beside = small && cells % 2 === 0             // the small +NEW card right of the right column
        const byW = beside ? (side - 40) / 1.5 : (side - (cols - 1) * 24) / cols
        const byH = (availH - rows * label - (rows - 1) * (gapY - label)) / rows / Math.max(0.1, aspect)
        const w = Math.min(byW, byH, maxW)
        if (!best || w > best.w * 1.12) best = { w: w, cols: cols }
    }
    best.w = Math.floor(clamp(best.w, 120, maxW))
    return best
}

// World slots flanking the center vertical spine at (0, 0), row by row. Real workspaces sit left and right of the spine
// (cols columns per side); the +NEW card takes the next free cell, or sits small beside full rows (compactNew).
function flankSlots(list, cw, ch, gapX, gapY, cols) {
    const arr = list || []
    const k = cols > 1 ? cols : 1
    const gx = gapX === undefined ? cw * 0.42 : gapX
    const gy = gapY === undefined ? ch * 0.22 : gapY
    const small = compactNew(arr, k)
    const cells = small ? arr.length - 1 : arr.length
    const rows = Math.max(1, Math.ceil(cells / (2 * k)))
    const out = []
    for (let i = 0; i < arr.length; i++) {
        const col = i % (2 * k), row = Math.floor(i / (2 * k))
        const left = col < k
        const beside = small && i === cells && cells % 2 === 0
        const w = beside ? Math.round(cw * 0.5) : cw
        out.push({
            id: arr[i].id,
            name: arr[i].name || "",
            isNew: arr[i].isNew === true,
            x: beside ? gx * 0.5 + cw + 40
                : left ? -gx * 0.5 - (k - col) * cw - (k - 1 - col) * 24
                : gx * 0.5 + (col - k) * (cw + 24),
            y: beside ? out[i - 1].y : (row - (rows - 1) / 2) * (ch + gy) - ch / 2,
            w: w,
            h: beside ? Math.round(ch * 0.5) : ch,
            side: left && !beside ? -1 : 1
        })
    }
    return out
}

// Prefer candidates whose card overlaps the current card on the perpendicular axis.
function directionalSlot(slots, index, dx, dy) {
    const from = slots[index]
    if (!from || (!dx && !dy)) return -1
    let best = -1, bestAligned = false, bestDistance = Infinity
    for (let i = 0; i < slots.length; i++) {
        const to = slots[i]
        const x = to.x + to.w / 2 - from.x - from.w / 2
        const y = to.y + to.h / 2 - from.y - from.h / 2
        const forward = x * dx + y * dy
        const cross = Math.abs(dx ? y : x)
        if (forward <= cross / 2) continue
        const aligned = cross < (dx ? from.h + to.h : from.w + to.w) / 2
        const distance = Math.hypot(forward, cross)
        if (best < 0 || (aligned && !bestAligned) || (aligned === bestAligned && distance < bestDistance)) {
            best = i
            bestAligned = aligned
            bestDistance = distance
        }
    }
    return best
}

// Return the smallest translation needed to bring an interval on screen.
function revealOffset(start, size, low, high) {
    if (size >= high - low) return (start + size / 2) - (low + high) / 2
    if (start < low) return start - low
    return Math.max(0, start + size - high)
}

// Edit mode: single centered horizontal row.
function editRowSlots(list, cw, ch, gap) {
    const arr = list || []
    const n = arr.length
    const g = gap === undefined ? cw * 0.08 : gap
    const totalW = n * cw + Math.max(0, n - 1) * g
    const x0 = -totalW / 2
    const out = []
    for (let i = 0; i < n; i++) {
        out.push({
            id: arr[i].id,
            name: arr[i].name || "",
            isNew: arr[i].isNew === true,
            x: x0 + i * (cw + g),
            y: -ch / 2,
            w: cw,
            h: ch,
            side: 0
        })
    }
    return out
}

function bounds(rects) {
    let x0 = Infinity, y0 = Infinity, x1 = -Infinity, y1 = -Infinity
    const arr = rects || []
    for (let i = 0; i < arr.length; i++) {
        const r = arr[i]
        if (!r) continue
        x0 = Math.min(x0, r.x)
        y0 = Math.min(y0, r.y)
        x1 = Math.max(x1, r.x + r.w)
        y1 = Math.max(y1, r.y + r.h)
    }
    if (!isFinite(x0)) return { x: 0, y: 0, w: 0, h: 0 }
    return { x: x0, y: y0, w: x1 - x0, h: y1 - y0 }
}

function fitZoom(b, vw, vh, mx, topClear, botClear) {
    const m = mx || 48
    const tc = topClear || 160
    const bc = botClear || 96
    const availW = Math.max(120, vw - 2 * m)
    const availH = Math.max(120, vh - tc - bc)
    if (!b || b.w <= 0 || b.h <= 0) return 1
    return clamp(Math.min(availW / b.w, availH / b.h), 0.15, 2.0)
}

function worldToScreen(cam, wx, wy, vw, vh) {
    const z = Math.max(0.05, cam.z || 1)
    return { x: (wx - (cam.x || 0)) * z + vw * 0.5, y: (wy - (cam.y || 0)) * z + vh * 0.5 }
}

function zoomAt(cam, factor, sx, sy, vw, vh, minZ, maxZ) {
    const oldZ = Math.max(0.05, cam.z || 1)
    const newZ = clamp(oldZ * factor, minZ || 0.35, maxZ || 2.4)
    const wx = (sx - vw * 0.5) / oldZ + (cam.x || 0)
    const wy = (sy - vh * 0.5) / oldZ + (cam.y || 0)
    return {
        x: wx - (sx - vw * 0.5) / newZ,
        y: wy - (sy - vh * 0.5) / newZ,
        z: newZ
    }
}

// Live split/stack/float tiling preview geometry inside `area` ({ x, y, w, h }). Never mutates inputs.
function dropLayout(existingRects, area, mode) {
    const A = area || { x: 0, y: 0, w: 300, h: 170 }
    const existing = (existingRects || []).filter(r => !r.hidden)
    if (mode === "float") return {
        slot: { x: A.x + A.w * 0.20, y: A.y + A.h * 0.175, w: A.w * 0.60, h: A.h * 0.65 },
        estimated: true
    }
    const tiles = existing.filter(r => !r.floating)
    // Hyprland chooses the insertion tile when there are several tiles. Do not invent a reflow.
    if (tiles.length > 1) return { slot: A, estimated: true }
    if (tiles.length === 0) return { slot: A, estimated: false }
    // Highlight the only candidate tile. The compositor controls the side and split ratio.
    const tile = tiles[0]
    return { slot: { x: tile.x, y: tile.y, w: tile.w, h: tile.h }, estimated: true }
}
