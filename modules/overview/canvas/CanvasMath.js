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

function backOut(u, k) {
    const c = k === undefined ? 1.15 : k
    const x = clamp(u, 0, 1) - 1
    return 1 + (c + 1) * x * x * x + c * x * x
}

function easeOutQuart(u) {
    const inv = 1 - clamp(u, 0, 1)
    return 1 - inv * inv * inv * inv
}

function easeOutQuint(u) {
    const inv = 1 - clamp(u, 0, 1)
    return 1 - inv * inv * inv * inv * inv
}

// Screen-linearized exponential camera zoom: keeps the target world point moving strictly
// straight toward/from screen center with uniform perceived magnification (zero sideways swerve).
function cameraDive(fromCam, toCam, u) {
    const t = clamp(u, 0, 1)
    const z0 = Math.max(0.05, Number(fromCam && fromCam.z) || 1)
    const z1 = Math.max(0.05, Number(toCam && toCam.z) || 1)
    const x0 = Number(fromCam && fromCam.x) || 0
    const y0 = Number(fromCam && fromCam.y) || 0
    const x1 = Number(toCam && toCam.x) || 0
    const y1 = Number(toCam && toCam.y) || 0
    const z = z0 * Math.pow(z1 / z0, t)
    const k = (z0 / z) * (1 - t)
    return {
        x: x1 - (x1 - x0) * k,
        y: y1 - (y1 - y0) * k,
        z: z
    }
}

function orbitPose(i, n, t, radius, turns) {
    const tv = turns === undefined ? 0.65 : turns
    const a = (i / Math.max(1, n)) * Math.PI * 2 + t * Math.PI * 2 * tv
    const depth = Math.cos(a)
    return {
        x: radius * Math.sin(a),
        y: radius * 0.16 * depth,
        scale: 0.64 + 0.36 * (depth + 1) * 0.5,
        depth: depth,
        face: -a * 180 / Math.PI
    }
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

function pad2(n) { return String(n).padStart(2, "0") }

// Build sorted real workspaces (id > 0), include activeId even if empty, plus trailing +NEW card.
function workspaceList(workspaces, activeId) {
    const seen = {}
    const out = []
    const src = workspaces || []
    for (let i = 0; i < src.length; i++) {
        const ws = src[i]
        if (!ws || !(ws.id > 0) || seen[ws.id]) continue
        seen[ws.id] = true
        out.push({ id: ws.id, name: String(ws.name || ""), isNew: false })
    }
    if (activeId > 0 && !seen[activeId]) {
        seen[activeId] = true
        out.push({ id: activeId, name: "", isNew: false })
    }
    if (out.length === 0) {
        out.push({ id: 1, name: "", isNew: false })
        seen[1] = true
    }
    out.sort(function (a, b) { return a.id - b.id })
    let free = 1
    while (seen[free]) free++
    out.push({ id: free, name: "", isNew: true })
    return out
}

// World slots flanking the center vertical spine at (0, 0):
// Real workspaces sit in left/right columns; when <= 5 total cards (<= 4 real + 1 new),
// the +NEW card sits cleanly to the right of the right column as a compact drop card.
function flankSlots(list, cw, ch, gapX, gapY) {
    const arr = list || []
    const gx = gapX === undefined ? cw * 0.42 : gapX
    const gy = gapY === undefined ? ch * 0.22 : gapY
    const compactNew = arr.length >= 2 && arr.length <= 5 && arr[arr.length - 1].isNew
    const realCount = compactNew ? arr.length - 1 : arr.length
    const rows = Math.max(1, Math.ceil(realCount / 2))
    const out = []
    for (let i = 0; i < realCount; i++) {
        const left = i % 2 === 0
        const row = Math.floor(i / 2)
        const yCenter = (row - (rows - 1) / 2) * (ch + gy)
        out.push({
            id: arr[i].id,
            name: arr[i].name || "",
            isNew: arr[i].isNew === true,
            x: left ? (-gx * 0.5 - cw) : (gx * 0.5),
            y: yCenter - ch / 2,
            w: cw,
            h: ch,
            side: left ? -1 : 1
        })
    }
    if (compactNew && realCount % 2 === 1) {
        // odd count leaves the last row's right slot free: the +NEW card takes it, full size, on the grid
        out.push({
            id: arr[arr.length - 1].id,
            name: arr[arr.length - 1].name || "",
            isNew: true,
            x: gx * 0.5,
            y: out[realCount - 1].y,
            w: cw,
            h: ch,
            side: 1
        })
    } else if (compactNew) {
        // full rows: compact card right of the right column, top-aligned with the last row
        const nw = Math.round(cw * 0.68)
        const nh = Math.round(ch * 0.68)
        out.push({
            id: arr[arr.length - 1].id,
            name: arr[arr.length - 1].name || "",
            isNew: true,
            x: gx * 0.5 + cw + Math.round(cw * 0.14),
            y: out[realCount - 1].y,
            w: nw,
            h: nh,
            side: 1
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

function screenToWorld(cam, sx, sy, vw, vh) {
    const z = Math.max(0.05, cam.z || 1)
    return { x: (sx - vw * 0.5) / z + (cam.x || 0), y: (sy - vh * 0.5) / z + (cam.y || 0) }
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

function _commands() {
    return [
        { cmdId: "edit", primary: "Toggle Edit & Tiling Mode", secondary: "Ctrl+E · Horizontal rail + drop layouts", badge: "CMD" },
        { cmdId: "hud", primary: "Toggle Controls & Telemetry HUD", secondary: "Ctrl+H · Sliders, toggles & media", badge: "CMD" },
        { cmdId: "fold", primary: "Fold Inactive Workspaces", secondary: "Ctrl+F · Focus active workspace", badge: "CMD" },
        { cmdId: "lens", primary: "Screen Lens (OCR / QR)", secondary: "Capture & read text on screen", badge: "CMD" },
        { cmdId: "shot-region", primary: "Capture Region Screenshot", secondary: "Select area to clipboard & file", badge: "CMD" },
        { cmdId: "shot-output", primary: "Capture Output Screenshot", secondary: "Save focused monitor screenshot", badge: "CMD" }
    ]
}

function _scoreText(hay, q) {
    if (!q) return 1
    const h = String(hay || "").toLowerCase()
    if (!h) return 0
    if (h.indexOf(q) === 0) return 100
    const idx = h.indexOf(q)
    if (idx > 0) {
        const prev = h.charAt(idx - 1)
        if (prev === " " || prev === "-" || prev === "_" || prev === "." || prev === "/") return 80
        return 60
    }
    let qi = 0
    for (let hi = 0; hi < h.length && qi < q.length; hi++) {
        if (h.charAt(hi) === q.charAt(qi)) qi++
    }
    return qi === q.length ? 30 : 0
}

function filterMatches(wsList, clients, apps, query, tab) {
    const q = String(query || "").trim().toLowerCase()
    const t = String(tab || "ALL").toUpperCase()
    const scored = []

    if (t === "ALL" || t === "WIN") {
        const cl = clients || []
        for (let i = 0; i < cl.length; i++) {
            const c = cl[i]
            if (!c || c.mapped === false || !c.workspace || !(c.workspace.id > 0)) continue
            const cls = String(c["class"] || "")
            const title = String(c.title || cls || "Window")
            const score = q
                ? Math.max(_scoreText(cls, q), _scoreText(title, q), _scoreText("ws" + c.workspace.id, q))
                : 1
            if (score <= 0) continue
            const recency = typeof c.focusHistoryID === "number" ? c.focusHistoryID : 999
            scored.push({
                _score: score,
                _prio: 3,
                _recency: recency,
                item: {
                    kind: "win",
                    primary: title,
                    secondary: cls.toUpperCase(),
                    badge: pad2(c.workspace.id),
                    wsId: c.workspace.id,
                    addr: String(c.address || ""),
                    cls: cls,
                    appId: "",
                    icon: "",
                    cmdId: ""
                }
            })
        }
    }

    if (t === "ALL" || t === "APPS") {
        const appArr = apps || []
        for (let i = 0; i < appArr.length; i++) {
            const a = appArr[i]
            if (!a || !a.id) continue
            const name = String(a.name || a.id)
            const comment = String(a.comment || a.genericName || a.id)
            const score = q
                ? Math.max(_scoreText(name, q), _scoreText(a.id, q), _scoreText(comment, q) * 0.8)
                : 1
            if (score <= 0) continue
            scored.push({
                _score: score,
                _prio: 2,
                _recency: i,
                item: {
                    kind: "app",
                    primary: name,
                    secondary: comment,
                    badge: "APP",
                    wsId: -1,
                    addr: "",
                    cls: "",
                    appId: String(a.id),
                    icon: String(a.icon || ""),
                    cmdId: ""
                }
            })
        }
    }

    if (t === "ALL" || t === "CMD") {
        const cmds = _commands()
        for (let i = 0; i < cmds.length; i++) {
            const cm = cmds[i]
            const score = q
                ? Math.max(_scoreText(cm.cmdId, q), _scoreText(cm.primary, q), _scoreText(cm.secondary, q) * 0.8)
                : 1
            if (score <= 0) continue
            scored.push({
                _score: score,
                _prio: 1,
                _recency: i,
                item: {
                    kind: "cmd",
                    primary: cm.primary,
                    secondary: cm.secondary,
                    badge: cm.badge,
                    wsId: -1,
                    addr: "",
                    appId: "",
                    cmdId: cm.cmdId
                }
            })
        }
    }

    scored.sort(function (a, b) {
        if (b._score !== a._score) return b._score - a._score
        if (b._prio !== a._prio) return b._prio - a._prio
        return a._recency - b._recency
    })

    const out = []
    const cap = Math.min(12, scored.length)
    for (let i = 0; i < cap; i++) out.push(scored[i].item)
    return out
}
