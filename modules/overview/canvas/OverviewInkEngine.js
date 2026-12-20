.pragma library

// OverviewInkEngine — Pure living-ink particle kinematics, flowing spine stream,
// perimeter halos, glyph/icon morphing, peeling tendrils, drag tethers & pointer repulsion.

function clamp(v, lo, hi) { return Math.max(lo, Math.min(hi, v)) }

function easeOutCubic(t) {
    const inv = 1 - clamp(t, 0, 1)
    return 1 - inv * inv * inv
}

function parseHexRgb(hex) {
    const clean = String(hex || "").replace(/[^0-9a-f]/gi, "")
    if (clean.length !== 6) return ""
    const n = parseInt(clean, 16)
    return "rgb(" + ((n >> 16) & 255) + "," + ((n >> 8) & 255) + "," + (n & 255) + ")"
}

function toFileUrl(path) {
    const s = String(path || ""); if (!s) return ""
    return s.indexOf("file://") === 0 ? s : "file://" + s.replace(/%/g, "%25").replace(/#/g, "%23").replace(/\?/g, "%3F")
}

function sampleBgGridColor(grid, gw, gh, x, y, W, H, fallbackRgb, inkRgb) {
    if (!grid || !grid.length || gw < 1 || gh < 1) return fallbackRgb || "rgb(242,240,236)"
    const gx = clamp(Math.floor((x / Math.max(1, W)) * gw), 0, gw - 1), gy = clamp(Math.floor((y / Math.max(1, H)) * gh), 0, gh - 1)
    const idx = (gy * gw + gx) * 4; if (idx + 2 >= grid.length) return fallbackRgb || "rgb(242,240,236)"
    const r = grid[idx], g = grid[idx + 1], b = grid[idx + 2], ink = Array.isArray(inkRgb) ? inkRgb : [242, 240, 236]
    const lift = (r * 0.3 + g * 0.59 + b * 0.11) < 55 ? 0.45 : 0.20
    return "rgb(" + Math.round(r * (1 - lift) + ink[0] * lift) + "," + Math.round(g * (1 - lift) + ink[1] * lift) + "," + Math.round(b * (1 - lift) + ink[2] * lift) + ")"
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

function createParticles(count, seed) {
    const n = Math.max(40, Math.round(Number(count) || 460))
    const rand = _rng(seed || 0x4F56494B)
    const spineCut = Math.round(n * 0.30), haloCut = spineCut + Math.round(n * 0.34), ambCut = haloCut + Math.round(n * 0.16)
    const list = []
    for (let i = 0; i < n; i++) {
        const role = i < spineCut ? "spine" : (i < haloCut ? "halo" : (i < ambCut ? "ambient" : "morph"))
        const rawU = rand(), cornerIdx = Math.floor(rawU * 4), frac = rawU * 4 - cornerIdx
        const warped = (i % 3 === 0) ? (frac < 0.5 ? Math.pow(frac * 2, 1.45) * 0.5 : 1 - Math.pow((1 - frac) * 2, 1.45) * 0.5) : frac
        list.push({
            role: role, a: rand(), u: clamp((cornerIdx + warped) * 0.25, 0, 0.9999),
            lane: rand() * 2 - 1, j: (rand() + rand() - 1) * 0.85, s: rand(), o: rand(),
            x: NaN, y: NaN, px: NaN, py: NaN, ox: 0, oy: 0, dx: 0, dy: 0, rx: 0, ry: 0, vx: 0, vy: 0,
            bend: 0, delay: 0, dur: 280, born: 0, color: "", fade: 1,
            alpha: role === "ambient" ? (0.30 + rand() * 0.36) : (role === "spine" ? (0.62 + rand() * 0.34) : (0.58 + rand() * 0.36)),
            size: role === "ambient" ? (1.2 + rand() * 1.4) : (role === "spine" ? (1.4 + rand() * 1.8) : (1.3 + rand() * 1.8))
        })
    }
    return list
}

// out: optional [x, y] to write into (the per-tick loop reuses one, so it allocates nothing per particle)
function rectPerimeterPoint(rect, u, jitter, t, pad, out) {
    const o = out || [0, 0]
    const p = (pad === undefined || pad === null) ? 5 : pad
    const x = (rect.x || 0) - p, y = (rect.y || 0) - p
    const w = Math.max(8, (rect.w || 40) + p * 2), h = Math.max(8, (rect.h || 40) + p * 2)
    let d = (((u % 1) + 1) % 1) * 2 * (w + h)
    const wave = Math.sin((t || 0) * 2.1 + u * Math.PI * 10) * 2.4 + Math.max(0, jitter || 0) * 2.6 + (jitter || 0) * 1.4
    if (d < w) { o[0] = x + d; o[1] = y - wave * 0.55; return o }
    d -= w
    if (d < h) { o[0] = x + w + wave * 0.55; o[1] = y + d; return o }
    d -= h
    if (d < w) { o[0] = x + w - d; o[1] = y + h + wave * 0.55; return o }
    d -= w
    o[0] = x - wave * 0.55; o[1] = y + h - d; return o
}

function spineFlowPoint(span, p, t, audioEnergy, out) {
    const o = out || [0, 0]
    if (!span) { o[0] = 0; o[1] = 0; return o }
    const dx = (span.x1 || 0) - (span.x0 || 0), dy = (span.y1 || 0) - (span.y0 || 0)
    const len = Math.max(1, Math.hypot(dx, dy)), nx = -dy / len, ny = dx / len
    const dir = p.o < 0.55 ? 1 : -1, speed = 0.09 + p.s * 0.14
    const prog = (((p.u + t * speed * dir) % 1) + 1) % 1
    const envelope = Math.sin(prog * Math.PI)
    const weave = (Math.sin(prog * Math.PI * 6 + t * 2.4 + p.a * 6.283) * (4.5 + (audioEnergy || 0) * 5)
                 + p.lane * (3.5 + 4.0 * envelope)) * (0.25 + 0.75 * envelope)
    o[0] = (span.x0 || 0) + dx * prog + nx * weave; o[1] = (span.y0 || 0) + dy * prog + ny * weave
    return o
}

let _plusKey = "", _plusPts = null; const _stepScratch = [0, 0]   // the "+" glyph only changes with its card's rect: cache the last one (asked every tick)
function plusGlyphPointsCached(rect, count) {
    const key = rect.x + "," + rect.y + "," + rect.w + "," + rect.h + "," + count
    if (key !== _plusKey || !_plusPts) { _plusKey = key; _plusPts = plusGlyphPoints(rect, count) }
    return _plusPts
}

function plusGlyphPoints(rect, count) {
    if (!rect) return []
    const n = Math.max(12, Math.round(Number(count) || 48))
    const cx = (rect.x || 0) + (rect.w || 0) * 0.5, cy = (rect.y || 0) + (rect.h || 0) * 0.5
    const arm = Math.max(10, Math.min(rect.w || 80, rect.h || 80) * 0.14)
    const pts = [], half = Math.floor(n / 2), rem = n - half
    for (let i = 0; i < half; i++) pts.push([cx + (half > 1 ? (i / (half - 1)) * 2 - 1 : 0) * arm, cy + (((i % 3) - 1) * 1.4)])
    for (let i = 0; i < rem; i++) pts.push([cx + (((i % 3) - 1) * 1.4), cy + (rem > 1 ? (i / (rem - 1)) * 2 - 1 : 0) * arm])
    return pts
}

function _startFlight(p, tx, ty, now, delay, dur, originPt, reduced) {
    if (originPt && isFinite(originPt[0]) && isFinite(originPt[1])) {
        p.ox = originPt[0]; p.oy = originPt[1]
        if (!isFinite(p.x) || !isFinite(p.y)) { p.x = originPt[0]; p.y = originPt[1] }
    } else if (isFinite(p.x) && isFinite(p.y)) {
        p.ox = p.x; p.oy = p.y
    } else {
        p.ox = tx; p.oy = ty; p.x = tx; p.y = ty
    }
    p.dx = tx; p.dy = ty
    p.bend = reduced ? 0 : (p.o - 0.5) * Math.min(95, Math.hypot(tx - p.ox, ty - p.oy) * 0.28)
    p.born = now; p.delay = reduced ? 0 : delay; p.dur = reduced ? 1 : Math.max(60, dur)
    if (reduced) { p.x = tx; p.y = ty; p.px = tx; p.py = ty; p.rx = 0; p.ry = 0; p.vx = 0; p.vy = 0 }
}

function assignHaloTargets(particles, rect, now, durationMs, originPt, reduced) {
    if (!particles || !rect) return
    const dur = Math.max(120, Number(durationMs) || 320), ts = Number(now) || 0
    for (let i = 0; i < particles.length; i++) {
        const p = particles[i]
        if (p.role !== "halo") continue
        const pt = rectPerimeterPoint(rect, p.u, p.j, ts * 0.001, 5)
        _startFlight(p, pt[0], pt[1], ts, p.s * 110, dur * (0.75 + 0.45 * p.o), originPt, reduced)
    }
}

function assignMorphTargets(particles, mode, payload, now, durationMs, reduced) {
    if (!particles) return
    const ts = Number(now) || 0, dur = Math.max(100, Number(durationMs) || 260), pl = payload || {}
    let morphTotal = 0, morphIdx = 0
    for (let i = 0; i < particles.length; i++) if (particles[i].role === "morph") morphTotal++
    const plusPts = (mode === "plus" && pl.rect) ? plusGlyphPoints(pl.rect, morphTotal) : []

    for (let i = 0; i < particles.length; i++) {
        const p = particles[i]
        if (p.role !== "morph") continue
        let tx = pl.cx || 0, ty = pl.cy || 0, col = ""
        if (mode === "icon" && pl.mask && pl.mask.length > 0) {
            const q = pl.mask[Math.floor(p.s * pl.mask.length) % pl.mask.length]
            const sz = Math.max(16, pl.size || 48)
            tx = (pl.cx || 0) + (q[0] - 0.5) * sz; ty = (pl.cy || 0) + (q[1] - 0.5) * sz; col = q[2] || ""
        } else if (mode === "dropSlot" && pl.rect) {
            const pt = rectPerimeterPoint(pl.rect, p.u, p.j * 0.4, ts * 0.001, 2)
            tx = pt[0]; ty = pt[1]; col = pl.color || ""
        } else if (mode === "plus" && plusPts.length > 0) {
            const pt = plusPts[morphIdx % plusPts.length]; tx = pt[0]; ty = pt[1]
        } else if (pl.rect) {
            const pt = rectPerimeterPoint(pl.rect, p.u, p.j, ts * 0.001, 14)
            tx = pt[0]; ty = pt[1]
        } else {
            const ang = p.a * Math.PI * 2, r = 46 + p.s * 34
            tx = (pl.cx || 0) + Math.cos(ang) * r; ty = (pl.cy || 0) + Math.sin(ang) * r
        }
        p.color = col
        _startFlight(p, tx, ty, ts, p.o * 75, dur * (0.7 + 0.5 * p.s), pl.originPt, reduced)
        morphIdx++
    }
}

function triggerCloseSnap(particles, rect, now) {
    if (!particles || !rect) return
    const ts = Number(now) || 0
    for (let i = 0; i < particles.length; i++) {
        const p = particles[i]
        if (p.role !== "halo" && p.role !== "morph") continue
        const pt = rectPerimeterPoint(rect, p.u, 0, ts * 0.001, 0)
        _startFlight(p, pt[0], pt[1], ts, p.s * 35, 160, null, false)
    }
}

function stepRepulsion(p, mx, my, mvx, mvy, active, radius, pushStrength) {
    const rad = radius || 135, push = pushStrength || 20
    if (active && isFinite(p.x) && isFinite(p.y)) {
        const dx = (p.x + p.rx) - mx, dy = (p.y + p.ry) - my, dist = Math.hypot(dx, dy)
        if (dist < rad) {
            const u = 1 - dist / rad, falloff = u * u
            const nx = dist > 0.5 ? dx / dist : Math.cos(p.a * Math.PI * 2), ny = dist > 0.5 ? dy / dist : Math.sin(p.a * Math.PI * 2)
            const sw = (p.a - 0.5) * 0.45
            p.vx += (nx - ny * sw) * falloff * push * 0.16 + clamp(mvx || 0, -28, 28) * falloff * 0.12
            p.vy += (ny + nx * sw) * falloff * push * 0.16 + clamp(mvy || 0, -28, 28) * falloff * 0.12
        }
    }
    p.vx = (p.vx - p.rx * 0.09) * 0.84; p.vy = (p.vy - p.ry * 0.09) * 0.84
    p.rx += p.vx; p.ry += p.vy
    if (Math.abs(p.rx) < 0.02 && Math.abs(p.ry) < 0.02 && Math.abs(p.vx) < 0.02 && Math.abs(p.vy) < 0.02) {
        p.rx = 0; p.ry = 0; p.vx = 0; p.vy = 0
    }
}

function bezierPoint(cv, u, out) {
    const m = 1 - u, m2 = m * m, u2 = u * u, o = out || [0, 0]
    o[0] = m2 * m * cv.sx + 3 * m2 * u * cv.c1x + 3 * m * u2 * cv.c2x + u2 * u * cv.ex
    o[1] = m2 * m * cv.sy + 3 * m2 * u * cv.c1y + 3 * m * u2 * cv.c2y + u2 * u * cv.ey
    return o
}

function stepParticles(particles, now, t, bounds, ptr, audioEnergy, reduced) {
    if (!particles) return
    const ts = Number(now) || 0, b = bounds || { x: 0, y: 0, w: 1280, h: 720, cx: 640, cy: 360 }
    const m = ptr || { x: -999, y: -999, vx: 0, vy: 0, active: false }
    const energy = clamp(Number(audioEnergy) || 0, 0, 1), haloRect = b.haloRect || null
    const morphMode = b.morphMode || "", plusRect = b.plusRect || null, dropSlotRect = b.dropSlotRect || null
    const spineSpan = b.spineSpan || null, peelCurves = b.peelCurves || []
    let morphTotal = 0, morphIdx = 0
    if (morphMode === "plus" && plusRect) for (let k = 0; k < particles.length; k++) if (particles[k].role === "morph") morphTotal++
    const plusPts = (morphMode === "plus" && plusRect && morphTotal > 0) ? plusGlyphPointsCached(plusRect, morphTotal) : null
    const scr = _stepScratch

    for (let i = 0; i < particles.length; i++) {
        const p = particles[i]
        p.px = p.x; p.py = p.y
        if (p.role === "spine") {
            let pt = null
            if (p.a > 0.82 && peelCurves.length > 0 && !b.snapping) {
                pt = bezierPoint(peelCurves[i % peelCurves.length], ((p.u + t * (0.28 + p.s * 0.22)) % 1 + 1) % 1, scr)
            } else if (spineSpan) {
                pt = spineFlowPoint(spineSpan, p, t, energy, scr)
            }
            if (pt) {
                const jx = pt[0] - p.x, jy = pt[1] - p.y
                if (!isFinite(p.x) || !isFinite(p.y) || jx * jx + jy * jy > 8100) {      // a jump of more than 90 px snaps
                    p.x = pt[0]; p.y = pt[1]; p.px = pt[0]; p.py = pt[1]
                } else {
                    p.x += (pt[0] - p.x) * 0.45; p.y += (pt[1] - p.y) * 0.45
                }
            }
        } else if (p.role === "ambient") {
            const tgtX = (i % 2 === 0 && haloRect) ? (haloRect.x + haloRect.w * 0.5) : (spineSpan ? (spineSpan.x0 + spineSpan.x1) * 0.5 : (b.cx || 640))
            const tgtY = (i % 2 === 0 && haloRect) ? (haloRect.y + haloRect.h * 0.5) : (spineSpan ? (spineSpan.y0 + spineSpan.y1) * 0.5 : (b.cy || 360))
            const maxR = Math.hypot(b.w || 1280, b.h || 720) * 0.54, r0 = 150 + p.o * (maxR - 150), r1 = 38 + p.s * 34
            const prog = (((p.u + t * (0.045 + p.s * 0.045)) % 1) + 1) % 1, e = prog * prog
            const ang = p.a * 6.283185 + (1 - e) * 0.40 * p.lane, rad = r0 + (r1 - r0) * e
            const tx = tgtX + Math.cos(ang) * rad * 1.18, ty = tgtY + Math.sin(ang) * rad * 0.86
            p.fade = clamp(Math.min(prog * 4.0, (1 - prog) * 3.5 + 0.25), 0, 1)
            const jx = tx - p.x, jy = ty - p.y
            if (!isFinite(p.x) || !isFinite(p.y) || jx * jx + jy * jy > 9025) { p.x = tx; p.y = ty; p.px = tx; p.py = ty }   // > 95 px
            else { p.x += (tx - p.x) * 0.42; p.y += (ty - p.y) * 0.42 }
        } else {
            let tx = p.dx, ty = p.dy
            if (p.role === "halo" && haloRect && !b.snapping) {
                const lp = rectPerimeterPoint(haloRect, p.u, p.j, t, 5 + energy * 2.5, scr); tx = lp[0]; ty = lp[1]; p.dx = tx; p.dy = ty
            } else if (p.role === "morph" && !b.snapping) {
                if (morphMode === "dropSlot" && dropSlotRect) {
                    const sl = rectPerimeterPoint(dropSlotRect, p.u, p.j * 0.4, t, 2, scr); tx = sl[0]; ty = sl[1]; p.dx = tx; p.dy = ty
                } else if (plusPts) {
                    const pp = plusPts[morphIdx % plusPts.length]; tx = pp[0]; ty = pp[1]; p.dx = tx; p.dy = ty
                } else if (morphMode === "orbit") {
                    const orb = haloRect ? rectPerimeterPoint(haloRect, p.u + t * 0.02, p.j * 1.4, t, 12 + energy * 3, scr)
                        : [(b.cx || 640) + Math.cos(p.a * 6.283 + t * 0.3) * 86, (b.cy || 360) + Math.sin(p.a * 6.283 + t * 0.3) * 68]
                    tx = orb[0]; ty = orb[1]; p.dx = tx; p.dy = ty
                }
                morphIdx++
            }
            const rawU = (ts - p.born - p.delay) / Math.max(1, p.dur)
            if (reduced || rawU >= 1) { p.x = tx; p.y = ty }
            else if (rawU <= 0) { p.x = p.ox; p.y = p.oy }
            else {
                const e = easeOutCubic(rawU), dx = tx - p.ox, dy = ty - p.oy, len = Math.max(1, Math.hypot(dx, dy))
                const arc = Math.sin(e * Math.PI) * p.bend
                p.x = p.ox + dx * e + (-dy / len) * arc; p.y = p.oy + dy * e + (dx / len) * arc
            }
        }
        if (!reduced) stepRepulsion(p, m.x, m.y, m.vx, m.vy, m.active, 135, 20)
    }
}

function spineTendrils(spineNodes, cardRects, focusWsId, activeWsId, t) {
    const out = []
    if (!spineNodes || !cardRects) return out
    for (const idStr in cardRects) {
        if (!Object.prototype.hasOwnProperty.call(cardRects, idStr)) continue
        const sp = spineNodes[idStr], r = cardRects[idStr]
        if (!sp || !r) continue
        const wsId = Number(idStr), isFocus = wsId === focusWsId, isAct = wsId === activeWsId
        const cx = r.x + r.w * 0.5, cy = r.y + r.h * 0.5, dx = cx - sp.x, dy = cy - sp.y
        const horiz = Math.abs(dx) >= Math.abs(dy) * 0.85
        const ex = horiz ? (dx >= 0 ? r.x : r.x + r.w) : cx, ey = horiz ? cy : (dy >= 0 ? r.y : r.y + r.h)
        const strands = isFocus ? 5 : (isAct ? 3 : 2)
        for (let j = 0; j < strands; j++) {
            const norm = strands > 1 ? (j / (strands - 1) - 0.5) : 0
            const stemOff = norm * (isFocus ? 28 : 16), off = norm * 14
            const wave = Math.sin(t * 1.6 + wsId * 1.3 + j * 1.1) * (isFocus ? 16 : 8)
            const sx = sp.x + (horiz ? 0 : stemOff), sy = sp.y + (horiz ? stemOff : 0)
            const cv = {
                wsId: wsId, focus: isFocus, active: isAct, primary: j === Math.floor(strands / 2),
                sx: sx, sy: sy,
                c1x: horiz ? (sx + dx * 0.14) : (sx + stemOff * 0.8 + wave * 0.7),
                c1y: horiz ? (sy + stemOff * 0.8 + wave) : (sy + dy * 0.16),
                c2x: ex - dx * 0.28, c2y: ey - dy * 0.16 + off + wave * 0.45, ex: ex, ey: ey
            }
            const drops = isFocus ? [((t * 0.62 + j * 0.23) % 1), ((t * 0.62 + j * 0.23 + 0.34) % 1), ((t * 0.62 + j * 0.23 + 0.68) % 1)]
                                  : (isAct ? [((t * 0.44 + j * 0.33) % 1), ((t * 0.44 + j * 0.33 + 0.5) % 1)] : [((t * 0.32 + wsId * 0.2 + j * 0.4) % 1)])
            cv.droplets = []
            for (let d = 0; d < drops.length; d++) cv.droplets.push(bezierPoint(cv, drops[d]))
            out.push(cv)
        }
    }
    return out
}

function dragTetherCurves(fromPt, cursorPt, targetRect, t) {
    const out = []
    if (!fromPt || !cursorPt) return out
    const tx = targetRect ? (targetRect.x + targetRect.w * 0.5) : cursorPt.x, ty = targetRect ? (targetRect.y + targetRect.h * 0.5) : cursorPt.y
    const ex = cursorPt.x + (tx - cursorPt.x) * (targetRect ? 0.85 : 0), ey = cursorPt.y + (ty - cursorPt.y) * (targetRect ? 0.85 : 0)
    for (let j = 0; j < 5; j++) {
        const sOff = (j - 2) * 8
        const cv = {
            primary: j === 2, sx: fromPt.x, sy: fromPt.y,
            c1x: fromPt.x + (cursorPt.x - fromPt.x) * 0.45 + Math.cos(t * 1.9 + j) * 14,
            c1y: fromPt.y + (cursorPt.y - fromPt.y) * 0.25 + sOff + Math.sin(t * 2.2 + j) * 16,
            c2x: cursorPt.x + (ex - cursorPt.x) * 0.45 - Math.sin(t * 1.6 + j) * 12,
            c2y: cursorPt.y + (ey - cursorPt.y) * 0.35 + sOff * 0.6, ex: ex, ey: ey
        }
        cv.droplets = [bezierPoint(cv, (t * 0.95 + j * 0.19) % 1), bezierPoint(cv, (t * 0.95 + j * 0.19 + 0.5) % 1)]
        out.push(cv)
    }
    return out
}

function extractIconMask(bytes, w, h, step, fallbackRgb, inkRgb) {
    const s = Math.max(1, step || 2), raw = [], ink = Array.isArray(inkRgb) ? inkRgb : [242, 240, 236]
    let minX = w, maxX = 0, minY = h, maxY = 0, rSum = 0, gSum = 0, bSum = 0, vividCount = 0
    for (let y = 0; y < h; y += s) for (let x = 0; x < w; x += s) {
        const idx = (y * w + x) * 4; if (bytes[idx + 3] <= 90) continue
        if (x < minX) minX = x; if (x > maxX) maxX = x; if (y < minY) minY = y; if (y > maxY) maxY = y
        const r = bytes[idx], g = bytes[idx + 1], b = bytes[idx + 2], mx = Math.max(r, g, b), mn = Math.min(r, g, b)
        if (mx - mn > 34 && mx > 55) { rSum += r; gSum += g; bSum += b; vividCount++ }
        const lift = (r * 0.3 + g * 0.59 + b * 0.11) < 45 ? 0.55 : 0.18
        raw.push([x, y, "rgb(" + Math.round(r * (1 - lift) + ink[0] * lift) + "," + Math.round(g * (1 - lift) + ink[1] * lift) + "," + Math.round(b * (1 - lift) + ink[2] * lift) + ")"])
    }
    if (!raw.length) return { pts: [], accent: fallbackRgb || "rgb(255,77,26)" }
    const span = Math.max(1, Math.max(maxX - minX, maxY - minY)), midX = (minX + maxX) * 0.5, midY = (minY + maxY) * 0.5
    const pts = []
    for (let i = 0; i < raw.length; i++) pts.push([0.5 + ((raw[i][0] - midX) / span) * 0.84, 0.5 + ((raw[i][1] - midY) / span) * 0.84, raw[i][2]])
    return { pts: pts, accent: vividCount > 4 ? "rgb(" + Math.round(rSum / vividCount) + "," + Math.round(gSum / vividCount) + "," + Math.round(bSum / vividCount) + ")" : (fallbackRgb || "rgb(255,77,26)") }
}
