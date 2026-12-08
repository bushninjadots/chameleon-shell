.pragma library

// InkplateEngine — pure JS edge-directed ink stipple sampling, soft spring pointer repulsion,
// mid-transition continuity, 5-color #rrggbb palette, 3-8px contour waves, and ink tendrils.

var SPEED_MS = { Fast: 480, Normal: 820, Slow: 1350 }
var WAVE_MS = { Fast: 2800, Normal: 4200, Slow: 6000 }

function clamp(v, lo, hi) { return Math.max(lo, Math.min(hi, v)) }

function toFileUrl(path) {
    const s = String(path || "")
    if (!s) return ""
    if (/^(file|https?):\/\//.test(s)) return s
    return "file://" + s.replace(/%/g, "%25").replace(/#/g, "%23").replace(/\?/g, "%3F")
}

function displayName(path) {
    const raw = String(path || "").split("/").pop().replace(/\.[^.]+$/, "")
    const clean = raw.replace(/[_-]+/g, " ").replace(/\s+/g, " ").trim()
    return clean ? clean.charAt(0).toUpperCase() + clean.slice(1) : "Untitled"
}

function _rng(seed) {
    let s = (seed >>> 0) || 1
    return function () {
        s = (s + 0x6D2B79F5) >>> 0
        let t = Math.imul(s ^ (s >>> 15), 1 | s)
        t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t
        return ((t ^ (t >>> 14)) >>> 0) / 4294967296
    }
}

function _luma(bytes, w, h, x, y) {
    const ix = clamp(x, 0, w - 1), iy = clamp(y, 0, h - 1), idx = (iy * w + ix) * 4
    return (bytes[idx] * 0.299 + bytes[idx + 1] * 0.587 + bytes[idx + 2] * 0.114) / 255
}

function _hex(n) { return clamp(Math.round(n), 0, 255).toString(16).padStart(2, "0") }

function extractEdgeAndGrains(pixels, w, h, prevGrains, direction, restart, maxCells, seed) {
    const sw = Math.max(8, Math.round(w)), sh = Math.max(8, Math.round(h))
    const cell = Math.max(3, Math.ceil(Math.sqrt(sw * sh / (maxCells || 950))))
    const cols = Math.max(1, Math.ceil(sw / cell)), rows = Math.max(1, Math.ceil(sh / cell))
    const n = cols * rows
    const rand = _rng(seed || (sw * 73856093 ^ sh * 19349663))
    const prev = Array.isArray(prevGrains) && prevGrains.length ? prevGrains : null
    const dir = Number(direction || 0)

    const order = []
    for (let i = 0; i < n; i++) order.push(i)
    for (let i = n - 1; i > 0; i--) {
        const j = Math.floor(rand() * (i + 1))
        const tmp = order[i]; order[i] = order[j]; order[j] = tmp
    }

    const rawCells = []
    let maxMag = 0.05
    for (let i = 0; i < n; i++) {
        const c = i % cols, r = Math.floor(i / cols)
        const x = c * cell, y = r * cell
        const px = Math.min(sw - 1, x + (cell >> 1)), py = Math.min(sh - 1, y + (cell >> 1))
        const idx = (py * sw + px) * 4
        const a = pixels[idx + 3] / 255
        const lum = _luma(pixels, sw, sh, px, py)
        const dx = Math.abs(_luma(pixels, sw, sh, px + cell, py) - lum)
        const dy = Math.abs(_luma(pixels, sw, sh, px, py + cell) - lum)
        const mag = dx + dy
        if (mag > maxMag) maxMag = mag
        rawCells.push({
            x: x, y: y,
            r: pixels[idx], g: pixels[idx + 1], b: pixels[idx + 2], a: a,
            lum: lum, mag: mag
        })
    }

    const grains = []
    const palettePool = []
    const invMax = 1 / Math.max(0.08, maxMag)
    for (let i = 0; i < n; i++) {
        const cellInfo = rawCells[i]
        const edgeNorm = clamp(cellInfo.mag * invMax, 0, 1)
        const isEdge = edgeNorm > 0.34
        const srcIdx = order[i]
        const prevItem = (!restart && prev) ? prev[srcIdx % prev.length] : null

        let ox, oy
        if (prevItem && isFinite(prevItem.cx) && isFinite(prevItem.cy)) {
            ox = prevItem.cx
            oy = prevItem.cy
        } else if (dir !== 0 && !restart) {
            ox = dir > 0 ? sw * (0.04 + rand() * 0.42) : sw * (0.54 + rand() * 0.42)
            oy = sh * (0.06 + rand() * 0.88)
        } else {
            const ang = rand() * Math.PI * 2
            const spread = 0.28 + rand() * 0.34
            ox = sw * (0.5 + Math.cos(ang) * spread)
            oy = sh * (0.5 + Math.sin(ang) * spread)
        }

        const delay = isEdge
            ? (0.01 + (1 - edgeNorm) * 0.14 + rand() * 0.06)
            : (0.14 + 0.18 * (dir < 0 ? (1 - cellInfo.x / sw) : (cellInfo.x / sw)) + rand() * 0.12)
        const color = "rgba(" + cellInfo.r + "," + cellInfo.g + "," + cellInfo.b + "," + cellInfo.a.toFixed(3) + ")"
        grains.push({
            x: cellInfo.x, y: cellInfo.y,
            ox: ox, oy: oy, cx: ox, cy: oy,
            rx: 0, ry: 0, vx: 0, vy: 0, aSeed: rand(),
            r: cellInfo.r, g: cellInfo.g, b: cellInfo.b, a: cellInfo.a,
            color: color, lum: cellInfo.lum, edgeNorm: edgeNorm, isEdge: isEdge,
            delay: clamp(delay, 0, 0.44),
            curl: (rand() - 0.5) * sh * 0.28,
            phaseOffset: rand() * 0.38,
            done: false
        })
        if (cellInfo.a > 0.5 && (i % Math.max(1, Math.floor(n / 160)) === 0)) {
            palettePool.push({ lum: cellInfo.lum, color: "#" + _hex(cellInfo.r) + _hex(cellInfo.g) + _hex(cellInfo.b) })
        }
    }

    palettePool.sort((a, b) => a.lum - b.lum)
    const palette = []
    for (let k = 0; k < 5 && palettePool.length > 0; k++) {
        const pick = palettePool[Math.min(palettePool.length - 1, Math.floor((k + 0.5) * palettePool.length / 5))]
        if (pick && palette.indexOf(pick.color) === -1) palette.push(pick.color)
    }
    if (palette.length < 5 && palettePool.length > 0) {
        for (let i = 0; i < palettePool.length && palette.length < 5; i++) {
            if (palette.indexOf(palettePool[i].color) === -1) palette.push(palettePool[i].color)
        }
        while (palette.length < 5) palette.push(palette[palette.length - 1])
    }

    const candidates = grains.filter(g => g.a > 0.5 && (g.isEdge || g.edgeNorm > 0.18))
    candidates.sort((a, b) => b.edgeNorm - a.edgeNorm)
    const cap = Math.min(candidates.length, Math.max(40, Math.round(n * 0.22)))
    const contourGrains = candidates.slice(0, cap)

    return { cols: cols, rows: rows, cell: cell, w: sw, h: sh, grains: grains, contourGrains: contourGrains, palette: palette }
}

function stepFormation(grains, t) {
    if (!grains || !grains.length) return { progress: 1, doneCount: 0, allDone: true }
    let doneCount = 0
    for (let i = 0; i < grains.length; i++) {
        const g = grains[i]
        const u = clamp((t - g.delay) / 0.58, 0, 1)
        if (u >= 1) {
            g.done = true; g.cx = g.x; g.cy = g.y; doneCount++; continue
        }
        g.done = false
        const ease = u * u * (3 - 2 * u)
        const bend = Math.sin(u * Math.PI) * g.curl
        g.cx = g.ox + (g.x - g.ox) * ease + bend
        g.cy = g.oy + (g.y - g.oy) * ease - bend * 0.55
    }
    return { progress: doneCount / grains.length, doneCount: doneCount, allDone: doneCount === grains.length }
}

function stepRepulsion(g, px, py, mx, my, mvx, mvy, active, radius, pushStrength) {
    const rad = radius || 96
    const push = pushStrength || 18
    if (active && isFinite(px) && isFinite(py)) {
        const dx = (px + g.rx) - mx
        const dy = (py + g.ry) - my
        const dist = Math.hypot(dx, dy)
        if (dist < rad) {
            const u = 1 - dist / rad
            const falloff = u * u
            const nx = dist > 0.5 ? dx / dist : Math.cos((g.aSeed || 0.25) * 6.283)
            const ny = dist > 0.5 ? dy / dist : Math.sin((g.aSeed || 0.25) * 6.283)
            const sw = ((g.aSeed || 0.5) - 0.5) * 0.45
            g.vx += (nx - ny * sw) * falloff * push * 0.16 + clamp(mvx || 0, -28, 28) * falloff * 0.13
            g.vy += (ny + nx * sw) * falloff * push * 0.16 + clamp(mvy || 0, -28, 28) * falloff * 0.13
        }
    }
    g.vx = (g.vx - g.rx * 0.08) * 0.85
    g.vy = (g.vy - g.ry * 0.08) * 0.85
    g.rx += g.vx
    g.ry += g.vy
    if (Math.abs(g.rx) < 0.02 && Math.abs(g.ry) < 0.02 && Math.abs(g.vx) < 0.02 && Math.abs(g.vy) < 0.02) {
        g.rx = 0; g.ry = 0; g.vx = 0; g.vy = 0
    }
}

function sampleWaveOffset(g, clock, w, h) {
    const sw = Math.max(1, w), sh = Math.max(1, h)
    const phase = ((clock + 0.95 - (g.x / sw) * 0.72 + 0.09 * Math.sin((g.y / sh) * 9) + g.phaseOffset) % 1 + 1) % 1
    if (phase > 0.42) return { active: false, lift: 0, dx: 0, dy: 0 }
    const u = phase / 0.42
    const s = Math.sin(u * Math.PI)
    const lift = s * s
    const travel = 3 + 5 * (g.edgeNorm || 0.5)
    const dx = lift * travel * (0.65 + 0.35 * Math.sin(g.y * 0.05 + u * 5))
    const dy = -lift * travel * 0.72
    return { active: true, lift: lift, dx: dx, dy: dy }
}

function tendrilCurves(sx, sy, ex, ey, t) {
    const out = []
    const spanY = Math.max(12, ey - sy)
    for (let j = 0; j < 5; j++) {
        const off = (j - 2) * 14
        out.push({
            primary: j === 2,
            sx: sx + off * 1.4, sy: sy,
            c1x: sx + off * 1.8 + 10 * Math.sin(t * 0.8 + j), c1y: sy + spanY * 0.45,
            c2x: ex + off * 0.7 - 8 * Math.cos(t * 0.7 + j), c2y: ey - spanY * 0.40,
            ex: ex + off * 0.35, ey: ey
        })
    }
    return out
}

function bezierPoint(cv, u) {
    const m = 1 - u, m2 = m * m, u2 = u * u
    return [
        m2 * m * cv.sx + 3 * m2 * u * cv.c1x + 3 * m * u2 * cv.c2x + u2 * u * cv.ex,
        m2 * m * cv.sy + 3 * m2 * u * cv.c1y + 3 * m * u2 * cv.c2y + u2 * u * cv.ey
    ]
}
