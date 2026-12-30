.pragma library

// InkformEngine — pure Arrival ink-particle kinematics, per-pixel icon RGB extraction,
// stroke-ordered letter assembly, cubic-bezier tendrils, and spring pointer repulsion.

var LETTER_MS = 180
var GLYPH_MS = 280
var STAGGER_MS = 80
var SHORTEST_FLIGHT = 80
var LONGEST_FLIGHT = 140
var STROKE_TIME = STAGGER_MS + LONGEST_FLIGHT + 20

function clamp(v, lo, hi) { return Math.max(lo, Math.min(hi, v)) }

function _rng(seed) {
    let s = (seed >>> 0) || 1
    return function () {
        s = (s + 0x6D2B79F5) >>> 0
        let t = Math.imul(s ^ (s >>> 15), 1 | s)
        t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t
        return ((t ^ (t >>> 14)) >>> 0) / 4294967296
    }
}

function contour(a, l, t) {
    return 1 + 0.008 * Math.sin(t * 0.24)
        + 0.024 * Math.sin(3 * a + 0.8 + t * 0.13) + 0.020 * Math.sin(5 * a + 2 - t * 0.10)
        + 0.011 * Math.cos(9 * a + t * 0.18) + (0.016 + 0.009 * Math.sin(4 * a)) * Math.sin(7 * a + l * 3 + t * 0.28)
        + 0.009 * Math.sin(13 * a + l * 4 - t * 0.15)
}

function ringHome(p, cx, cy, R, t) {
    const a = 0.22 + p.a * 5.84 + 0.028 * Math.sin(t * 0.24 + p.a * 7) + 0.014 * Math.cos(t * 0.16 - p.lane * 2.5)
    const density = 0.62 + 0.34 * Math.sin(a * 3 + 1) + 0.10 * Math.sin(a * 11 - t * 0.14)
    const radius = R * (contour(a, p.lane, t) + p.lane * (0.07 + 0.13 * density) + p.j * p.spread)
    return [cx + Math.cos(a) * radius, cy + Math.sin(a) * radius * 0.94]
}

function createParticles(count, seed) {
    const n = Math.max(60, Math.round(Number(count) || 1500))
    const rand = _rng(seed || 0x494E4B)
    const list = []
    for (let i = 0; i < n; i++) {
        list.push({
            a: rand(),
            lane: rand() * 2 - 1,
            j: rand() + rand() + rand() - 1.5,
            s: rand(),
            o: rand(),
            spread: i % 7 === 0 ? 0.15 : 0.016,
            airborne: i % 4 === 0,
            borrowedUntil: 0,
            x: NaN, y: NaN,
            ox: 0, oy: 0,
            dx: 0, dy: 0,
            rx: 0, ry: 0,
            vx: 0, vy: 0,
            icon: false,
            color: ""
        })
    }
    return list
}

function toFileUrl(path) {
    const s = String(path || "")
    if (!s) return ""
    if (s.indexOf("file://") === 0) return s
    return "file://" + s.replace(/%/g, "%25").replace(/#/g, "%23").replace(/\?/g, "%3F")
}

function drift(p, W, H, t) {
    const x = p.a * W + 26 * Math.sin(t * 0.46 + p.o * Math.PI * 2) + 12 * Math.cos(t * 0.29 + p.s * Math.PI * 2)
    const y = p.s * H + 18 * Math.cos(t * 0.52 + p.a * Math.PI * 2) + 8 * Math.sin(t * 0.34 - p.o * 4.5)
    return [x, y]
}

function pullFromBackground(p, W, H, cx, cy, R, t) {
    const w = W || 1100, h = H || 520, maxR = Math.max(R * 1.6, Math.sqrt(w * w + h * h) * 0.56)
    const startR = R * 1.35 + p.s * (maxR - R * 1.35)
    const endR = R * (0.94 + p.lane * 0.08)
    const prog = (((p.o + t * (0.042 + p.s * 0.042)) % 1) + 1) % 1
    const prev = Math.max(0, prog - 0.042)
    const e = prog * prog, ep = prev * prev
    const ang = p.a * 6.283185 + (1 - e) * 0.42 * p.lane
    const angP = p.a * 6.283185 + (1 - ep) * 0.42 * p.lane
    const rad = startR + (endR - startR) * e, radP = startR + (endR - startR) * ep
    const fade = clamp(Math.min(prog * 4.5, (1 - prog) * 3.8 + 0.25), 0, 1)
    return [cx + Math.cos(ang) * rad, cy + Math.sin(ang) * rad * 0.94, cx + Math.cos(angP) * radP, cy + Math.sin(angP) * radP * 0.94, fade]
}

function sampleBgGridColor(grid, gw, gh, x, y, W, H, fallbackRgb, inkRgb) {
    if (!grid || !grid.length || gw < 1 || gh < 1) return fallbackRgb || "rgb(242,240,236)"
    const gx = clamp(Math.floor((x / Math.max(1, W)) * gw), 0, gw - 1)
    const gy = clamp(Math.floor((y / Math.max(1, H)) * gh), 0, gh - 1)
    const idx = (gy * gw + gx) * 4
    if (idx + 2 >= grid.length) return fallbackRgb || "rgb(242,240,236)"
    const r = grid[idx], g = grid[idx + 1], b = grid[idx + 2], ink = Array.isArray(inkRgb) ? inkRgb : [242, 240, 236]
    const luma = r * 0.3 + g * 0.59 + b * 0.11
    const lift = luma < 50 ? 0.48 : (luma < 110 ? 0.26 : 0.14)
    return "rgb(" + Math.round(r * (1 - lift) + ink[0] * lift) + "," + Math.round(g * (1 - lift) + ink[1] * lift) + "," + Math.round(b * (1 - lift) + ink[2] * lift) + ")"
}

// One colour string per wallpaper-grid cell, built once per wallpaper/theme instead of once per particle per frame.
function bgGridColors(grid, gw, gh, inkRgb) {
    if (!grid || !grid.length || gw < 1 || gh < 1) return null
    const out = []
    for (let gy = 0; gy < gh; gy++) for (let gx = 0; gx < gw; gx++) out.push(sampleBgGridColor(grid, gw, gh, gx + 0.5, gy + 0.5, gw, gh, "", inkRgb))
    return out
}

function bgCellColor(cols, gw, gh, x, y, W, H, fallback) {
    if (!cols) return fallback
    const gx = clamp(Math.floor((x / Math.max(1, W)) * gw), 0, gw - 1)
    const gy = clamp(Math.floor((y / Math.max(1, H)) * gh), 0, gh - 1)
    return cols[gy * gw + gx] || fallback
}

// Per particle per paint: return early when the particle is at rest and the pointer is away (most of them, most frames),
// and box-test before the hypot.
function stepRepulsion(p, mx, my, mvx, mvy, active, radius, pushStrength) {
    if (!active && p.rx === 0 && p.ry === 0 && p.vx === 0 && p.vy === 0) return
    const rad = radius || 110
    const push = pushStrength || 18
    if (active && isFinite(p.x) && isFinite(p.y)) {
        const px = p.x + p.rx
        const py = p.y + p.ry
        const dx = px - mx
        const dy = py - my
        const dist = (dx > -rad && dx < rad && dy > -rad && dy < rad) ? Math.sqrt(dx * dx + dy * dy) : rad
        if (dist < rad) {
            const u = 1 - dist / rad
            const falloff = u * u
            const nx = dist > 0.5 ? dx / dist : Math.cos(p.a * Math.PI * 2)
            const ny = dist > 0.5 ? dy / dist : Math.sin(p.a * Math.PI * 2)
            const sw = (p.a - 0.5) * 0.45
            p.vx += (nx - ny * sw) * falloff * push * 0.16 + clamp(mvx || 0, -28, 28) * falloff * 0.13
            p.vy += (ny + nx * sw) * falloff * push * 0.16 + clamp(mvy || 0, -28, 28) * falloff * 0.13
        }
    }
    p.vx = (p.vx - p.rx * 0.08) * 0.85
    p.vy = (p.vy - p.ry * 0.08) * 0.85
    p.rx += p.vx
    p.ry += p.vy
    if (Math.abs(p.rx) < 0.02 && Math.abs(p.ry) < 0.02 && Math.abs(p.vx) < 0.02 && Math.abs(p.vy) < 0.02) {
        p.rx = 0; p.ry = 0; p.vx = 0; p.vy = 0
    }
}

function diffEdit(prev, next, editPos) {
    const a = String(prev || "")
    const b = String(next || "")
    const cur = editPos !== undefined ? clamp(Number(editPos), 0, Math.max(a.length, b.length)) : a.length
    let first = 0
    while (first < cur && first < a.length && first < b.length && a[first] === b[first]) first++
    let tail = 0
    const maxTail = Math.min(a.length, b.length) - first
    while (tail < maxTail && a[a.length - 1 - tail] === b[b.length - 1 - tail]) tail++
    return {
        first: first,
        tail: tail,
        delta: b.length - a.length,
        insertedStart: first,
        insertedEnd: Math.max(first, b.length - tail)
    }
}

function orderStrokePixels(dots) {
    if (!dots || !dots.length) return []
    const key = function (x, y) { return Math.round(y) * 65536 + Math.round(x) }
    const remaining = new Map()
    for (let i = 0; i < dots.length; i++) remaining.set(key(dots[i][0], dots[i][1]), dots[i])
    const ordered = []
    const offsets = [1, -1, 65536, -65536, 2, -2, 131072, -131072]
    for (let i = 0; i < dots.length; i++) {
        const start = dots[i]
        const k0 = key(start[0], start[1])
        if (!remaining.has(k0)) continue
        remaining.delete(k0)
        const queue = [start]
        for (let q = 0; q < queue.length; q++) {
            const pt = queue[q]
            ordered.push(pt)
            const base = key(pt[0], pt[1])
            for (let d = 0; d < 4; d++) {
                const nid = base + offsets[d]
                if (remaining.has(nid)) {
                    queue.push(remaining.get(nid))
                    remaining.delete(nid)
                }
            }
        }
    }
    return ordered
}

function buildFormationDots(dots, born, airborne, W, H, cx, cy, R, t, reduced, cursorRef) {
    const ordered = orderStrokePixels(dots)
    if (!ordered.length) return []
    const air = (airborne && airborne.length) ? airborne : createParticles(120, 99)
    const cur = cursorRef || { i: 0 }
    const out = []
    const len = Math.max(1, ordered.length - 1)
    for (let i = 0; i < ordered.length; i++) {
        const pt = ordered[i]
        let grain = null
        if (!reduced) {
            for (let tries = 0; tries < air.length; tries++) {
                const candidate = air[cur.i++ % air.length]
                if ((candidate.borrowedUntil || 0) <= born) {
                    grain = candidate
                    grain.borrowedUntil = born + STROKE_TIME
                    break
                }
            }
        }
        const seed = grain || air[(i * 97 + Math.round(pt[0]) * 13) % air.length]
        const origin = grain ? pullFromBackground(seed, W, H, cx, cy, R, t) : ringHome(seed, cx, cy, R, t)
        const order = i / len
        const dist = Math.hypot(pt[0] - origin[0], pt[1] - origin[1])
        out.push({
            x: pt[0], y: pt[1],
            ox: origin[0], oy: origin[1],
            delay: reduced ? 0 : order * STAGGER_MS,
            duration: reduced ? 1 : (SHORTEST_FLIGHT + order * (LONGEST_FLIGHT - SHORTEST_FLIGHT)),
            bend: (seed.o - 0.5) * Math.min(115, dist * 0.30),
            seed: seed
        })
    }
    return out
}

function computeMorphTargets(particles, wordPoints, iconMask, iconCenter, cx, cy, R, t) {
    const hasWord = Boolean(wordPoints && wordPoints.length > 0)
    const hasIcon = Boolean(iconMask && iconMask.length > 0 && iconCenter && iconCenter.size > 0)
    // stratified: the k-th grain bound for a shape takes the k-th evenly spaced point of it (raster order), so the shape
    // is covered without the holes and clumps of random picks; a seeded ±1 px jitter breaks the sampling grid
    let nI = 0, nW = 0, kI = 0, kW = 0
    for (let i = 0; i < particles.length; i++) if (!particles[i].airborne) { if (hasIcon && particles[i].o < 0.48) nI++; else nW++ }
    const pick = (pts, k, n) => pts[Math.min(pts.length - 1, Math.floor((k + 0.5) * pts.length / Math.max(1, n)))]
    for (let i = 0; i < particles.length; i++) {
        const p = particles[i]
        if (p.airborne) continue
        const from = isFinite(p.x) && isFinite(p.y) ? [p.x, p.y] : ringHome(p, cx, cy, R, t)
        p.ox = p.x = from[0]; p.oy = p.y = from[1]
        p.icon = hasIcon && (p.o < 0.48)
        let target, q
        if (p.icon) {
            q = pick(iconMask, kI++, nI)
            target = [iconCenter.x + (q[0] - 0.5) * iconCenter.size + p.lane, iconCenter.y + (q[1] - 0.5) * iconCenter.size + p.j / 1.5]
        } else if (hasWord) {
            q = pick(wordPoints, kW++, nW)
            target = [q[0] + p.lane * 0.8, q[1] + p.j / 1.9]
        } else target = ringHome(p, cx, cy, R, t)
        p.color = p.icon ? (q[2] || "") : ""
        p.dx = target[0]; p.dy = target[1]
    }
    return hasWord
}

function streamCurves(sx, sy, rowYs, endX, selectedIdx, focusY, R, t) {
    const out = []
    if (!rowYs || !rowYs.length) return out
    for (let i = 0; i < rowYs.length; i++) {
        const active = i === selectedIdx
        const endY = active ? focusY : rowYs[i]
        const count = active ? 8 : 3
        for (let j = 0; j < count; j++) {
            out.push({
                active: active,
                primary: j === 0,
                sx: sx,
                sy: sy + j,
                c1x: sx + R * 0.62 + 8 * Math.cos(j * 0.5 + t * 0.68),
                c1y: sy + R * 0.32 * Math.sin(j * 0.38 + t * 0.92),
                c2x: endX - R * 0.58 - 7 * Math.sin(j * 0.6 + t * 0.74),
                c2y: endY + 10 * Math.sin(j * 0.8 + t * 1.12),
                ex: endX,
                ey: endY
            })
        }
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

function extractIconMask(bytes, w, h, step, fallbackRgb, inkRgb) {
    const s = Math.max(1, step || 2)
    const raw = []
    let minX = w, maxX = 0, minY = h, maxY = 0
    let rSum = 0, gSum = 0, bSum = 0, vividCount = 0
    const ink = Array.isArray(inkRgb) ? inkRgb : [242, 240, 236]
    for (let y = 0; y < h; y += s) {
        for (let x = 0; x < w; x += s) {
            const idx = (y * w + x) * 4
            if (bytes[idx + 3] <= 90) continue
            if (x < minX) minX = x; if (x > maxX) maxX = x
            if (y < minY) minY = y; if (y > maxY) maxY = y
            const r = bytes[idx], g = bytes[idx + 1], b = bytes[idx + 2]
            const mx = Math.max(r, g, b), mn = Math.min(r, g, b)
            if (mx - mn > 34 && mx > 55) { rSum += r; gSum += g; bSum += b; vividCount++ }
            const luma = (r * 0.3 + g * 0.59 + b * 0.11)
            const lift = luma < 45 ? 0.55 : 0.18
            const pr = Math.round(r * (1 - lift) + ink[0] * lift)
            const pg = Math.round(g * (1 - lift) + ink[1] * lift)
            const pb = Math.round(b * (1 - lift) + ink[2] * lift)
            raw.push([x, y, "rgb(" + pr + "," + pg + "," + pb + ")"])
        }
    }
    if (!raw.length) return { pts: [], accent: fallbackRgb || "rgb(255,77,26)" }
    const span = Math.max(1, Math.max(maxX - minX, maxY - minY))
    const midX = (minX + maxX) * 0.5
    const midY = (minY + maxY) * 0.5
    const pts = []
    for (let i = 0; i < raw.length; i++) {
        pts.push([0.5 + ((raw[i][0] - midX) / span) * 0.84, 0.5 + ((raw[i][1] - midY) / span) * 0.84, raw[i][2]])
    }
    const accent = vividCount > 4
        ? "rgb(" + Math.round(rSum / vividCount) + "," + Math.round(gSum / vividCount) + "," + Math.round(bSum / vividCount) + ")"
        : (fallbackRgb || "rgb(255,77,26)")
    return { pts: pts, accent: accent }
}

function symbolForItem(item, clipMode) {
    if (!item) return ""
    if (clipMode) return item.isImage ? "IMG" : "#"
    if (item.file) return item.fileKind === "dir" ? "/" : (item.fileKind === "open" ? "↗" : "DOC")
    if (item.command) {
        if (item.kind === "TRANS") return "TR"
        const sub = String(item.sub || "").toLowerCase()
        if (sub.indexOf("emoji") >= 0 && item.name) return String(item.name).trim().charAt(0)
        if (item.kind === "UNIT" || sub.indexOf("unit") >= 0) return "#"
        return "="
    }
    if (item.smart) {
        if (item.web) return "W"
        const k = String(item.kind || "*").toUpperCase()
        return k === "SONG" ? "♪" : k === "WARN" ? "!" : k === "INFO" ? "…" : k.slice(0, 3)
    }
    if (item.web) return "W"
    const n = String(item.name || "").trim()
    return n ? n.charAt(0).toUpperCase() : "*"
}
