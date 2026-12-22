.pragma library

// Replay the absolute path emitted by Geometry.js / BarPopoutMath.js / HerdrGeom.js.
function trace(ctx, path, dx, dy) {
    ctx.beginPath()
    const commands = path.match(/[MLQCAHVZ][^MLQCAHVZ]*/g) || []
    let cx = 0, cy = 0, mx = 0, my = 0
    for (const command of commands) {
        const op = command[0]
        if (op === "Z") { ctx.closePath(); cx = mx; cy = my; continue }
        const points = command.slice(1).trim().split(/[\s,]+/).filter(Boolean).map(Number)
        if (op === "M") { cx = points[0]; cy = points[1]; mx = cx; my = cy; ctx.moveTo(cx + dx, cy + dy) }
        else if (op === "L") { cx = points[0]; cy = points[1]; ctx.lineTo(cx + dx, cy + dy) }
        else if (op === "H") { cx = points[0]; ctx.lineTo(cx + dx, cy + dy) }
        else if (op === "V") { cy = points[0]; ctx.lineTo(cx + dx, cy + dy) }
        else if (op === "Q") { cx = points[2]; cy = points[3]; ctx.quadraticCurveTo(points[0] + dx, points[1] + dy, cx + dx, cy + dy) }
        else if (op === "C") { cx = points[4]; cy = points[5]; ctx.bezierCurveTo(points[0] + dx, points[1] + dy, points[2] + dx, points[3] + dy, cx + dx, cy + dy) }
        else if (op === "A" && points.length >= 7) {
            const r = Math.max(points[0], points[1]), large = points[3] ? 1 : 0, sweep = points[4] ? 1 : 0
            const nx = points[5], ny = points[6]
            const hx = (nx - cx) / 2, hy = (ny - cy) / 2, d2 = hx * hx + hy * hy
            if (r > 0 && d2 > 0) {
                const sc = Math.sqrt(Math.max(0, (r * r) / d2 - 1)) * (large === sweep ? -1 : 1)
                const ax = (cx + nx) / 2 - sc * hy, ay = (cy + ny) / 2 + sc * hx
                ctx.arc(ax + dx, ay + dy, Math.hypot(cx - ax, cy - ay), Math.atan2(cy - ay, cx - ax), Math.atan2(ny - ay, nx - ax), sweep === 0)
            } else {
                ctx.lineTo(nx + dx, ny + dy)
            }
            cx = nx; cy = ny
        }
    }
}

function edgeSamples(ctx, width, height, fromTop, inverse, pitch, inset) {
    const samples = []
    const direction = fromTop ? 1 : -1
    const start = fromTop ? 0 : Math.floor(height) - 1
    for (let x = pitch / 2; x < width; x += pitch) {
        let y = start
        while (y >= 0 && y < height && ctx.isPointInPath(x, y) === inverse) y += direction
        const first = y
        while (y >= 0 && y < height && ctx.isPointInPath(x, y) !== inverse) y += direction
        const span = (y - first) * direction - 2 * inset
        if (span > 0) samples.push({ x: x, y: first + inset * direction, depth: span })
    }
    return samples
}

function sideSamples(ctx, width, height, topY, cascadeH, pitch, inset) {
    const samples = []
    if (!(cascadeH > 0)) return samples
    const y0 = Math.max(pitch / 2, topY)
    const y1 = Math.min(height - pitch / 2, topY + cascadeH)
    const maxW = Math.floor(width)
    for (let y = y0; y <= y1; y += pitch) {
        const frac = Math.max(0, Math.min(1, (y - topY) / cascadeH))
        let lx = 0
        while (lx < maxW && !ctx.isPointInPath(lx, y)) lx++
        if (lx < maxW) {
            let lx2 = lx
            while (lx2 < maxW && lx2 - lx < 22 && ctx.isPointInPath(lx2, y)) lx2++
            const lSpan = lx2 - lx - inset * 2
            if (lSpan > 0) samples.push({ side: -1, x: lx + inset, y: y, depth: lSpan, frac: frac })
        }
        let rx = maxW - 1
        while (rx >= 0 && !ctx.isPointInPath(rx, y)) rx--
        if (rx >= 0) {
            let rx2 = rx
            while (rx2 >= 0 && rx - rx2 < 22 && ctx.isPointInPath(rx2, y)) rx2--
            const rSpan = rx - rx2 - inset * 2
            if (rSpan > 0) samples.push({ side: 1, x: rx - inset, y: y, depth: rSpan, frac: frac })
        }
    }
    return samples
}

function approach(value, target, dt, delay) {
    return target + (value - target) * Math.exp(-dt / delay)
}

function bell(distance, radius) {
    const t = distance / radius
    return Math.exp(-t * t)
}

function clamp(v, lo, hi) { return v < lo ? lo : (v > hi ? hi : v) }

function rand(seed) {
    const x = Math.sin(seed * 127.1 + 311.7) * 43758.5453123
    return x - Math.floor(x)
}

function wallPos(bounds, y, side) {
    const row = Math.max(0, Math.min(bounds.nRows - 1, Math.round((y - bounds.yStart) / bounds.dy)))
    return side < 0 ? bounds.leftWall[row] : bounds.rightWall[row]
}

function buildSandbox(ctx, width, height, samples, fromTop, topY, pitch, inset) {
    if (!samples || samples.length < 3 || width <= 0 || height <= 0) return null
    const minX = samples[0].x, maxX = samples[samples.length - 1].x
    const nCols = Math.max(4, Math.floor((maxX - minX) / pitch) + 1)
    const floorY = new Float32Array(nCols), ceilY = new Float32Array(nCols), hasCol = new Uint8Array(nCols)
    for (let i = 0; i < samples.length; i++) {
        const s = samples[i], idx = Math.max(0, Math.min(nCols - 1, Math.round((s.x - minX) / pitch)))
        floorY[idx] = s.y; ceilY[idx] = fromTop ? s.y + s.depth : s.y - s.depth; hasCol[idx] = 1
    }
    for (let i = 1; i < nCols - 1; i++) {
        if (!hasCol[i] && hasCol[i - 1] && hasCol[i + 1]) {
            floorY[i] = 0.5 * (floorY[i - 1] + floorY[i + 1]); ceilY[i] = 0.5 * (ceilY[i - 1] + ceilY[i + 1]); hasCol[i] = 1
        }
    }
    const slope = new Float32Array(nCols)
    for (let i = 1; i < nCols - 1; i++) {
        if (hasCol[i - 1] && hasCol[i + 1]) slope[i] = clamp((floorY[i + 1] - floorY[i - 1]) / (2 * pitch), -3, 3)
    }
    const yStart = clamp(fromTop ? inset + 2 : Math.max(2, topY), 2, Math.max(2, height - 4))
    const yEnd = clamp(fromTop ? Math.min(height - 2, topY > 0 ? topY : height - inset) : height - inset - 2, yStart + 4, height - 2)
    const dy = 3, nRows = Math.max(2, Math.floor((yEnd - yStart) / dy) + 1), maxW = Math.floor(width)
    const leftWall = new Float32Array(nRows), rightWall = new Float32Array(nRows)
    let prevL = Math.max(0, Math.floor(minX - inset)), prevR = Math.min(maxW - 1, Math.ceil(maxX + inset))
    for (let r = 0; r < nRows; r++) {
        const y = yStart + r * dy
        let lx = clamp(prevL - 22, 0, maxW - 1)
        while (lx < maxW && !ctx.isPointInPath(lx, y)) lx++
        if (lx >= maxW) { lx = 0; while (lx < maxW && !ctx.isPointInPath(lx, y)) lx++ }
        if (lx < maxW) prevL = lx      // a row outside the shape keeps the last wall as the place to look from
        leftWall[r] = lx < maxW ? lx + inset : minX
        let rx = clamp(prevR + 22, 0, maxW - 1)
        while (rx >= 0 && !ctx.isPointInPath(rx, y)) rx--
        if (rx < 0) { rx = maxW - 1; while (rx >= 0 && !ctx.isPointInPath(rx, y)) rx-- }
        if (rx >= 0) prevR = rx
        rightWall[r] = rx >= 0 ? rx - inset : maxX
    }
    return {
        width: width, height: height, pitch: pitch, minX: minX, maxX: maxX, nCols: nCols,
        floorY: floorY, ceilY: ceilY, hasCol: hasCol, slope: slope,
        yStart: yStart, yEnd: yEnd, dy: dy, nRows: nRows, leftWall: leftWall, rightWall: rightWall,
        pile: new Int16Array(nCols)
    }
}

function spawnParticle(p, bounds, cfg, i, initial) {
    const dir = cfg.fromTop ? -1 : 1, cascade = Boolean(cfg.cascade)
    const s1 = rand(i + cfg.phase * 7.3 + 0.17), s2 = rand(i * 1.37 + cfg.phase * 3.1 + 0.53)
    const isDrop = cascade && (i % 2 === 0)
    p.seed = i * 0.6180339887 + s1
    p.band = i % 24
    p.maxLife = 2.4 + s2 * 2.4
    p.age = initial ? s1 * p.maxLife : 0
    if (isDrop) {
        const side = (Math.floor(i / 2) % 2 === 0) ? -1 : 1, row = initial ? Math.floor(s1 * (bounds.nRows - 1)) : (dir > 0 ? 0 : bounds.nRows - 1)
        const wy = bounds.yStart + row * bounds.dy, wx = side < 0 ? bounds.leftWall[row] : bounds.rightWall[row]
        p.mode = 0; p.side = side
        p.x = wx - side * (1 + s2 * 10)
        p.y = wy + (initial ? 0 : dir * s1 * 5)
        p.vx = -side * (16 + s2 * 38); p.vy = dir * (initial ? 35 + s1 * 65 : 28 + s1 * 55)
    } else {
        const t = (i + 0.5) / cfg.count, col = clamp(Math.round(t * (bounds.nCols - 1)), 0, bounds.nCols - 1)
        p.mode = 1; p.side = t < 0.5 ? -1 : 1
        p.x = bounds.minX + col * bounds.pitch + (s1 - 0.5) * 3
        p.y = bounds.floorY[col] - dir * (1 + s2 * 4)
        p.vx = (s1 - 0.5) * 44; p.vy = -dir * s2 * 18
    }
}

function stepSandbox(pool, bounds, smoothed, cfg, dt) {
    if (!bounds || dt <= 0) return false
    const N = Math.max(110, Math.min(220, Math.round(bounds.width * 0.24 + (bounds.yEnd - bounds.yStart) * 0.14)))
    cfg.count = N
    if (!pool.list || pool.list.length !== N) {
        pool.list = new Array(N)
        for (let i = 0; i < N; i++) { pool.list[i] = {}; spawnParticle(pool.list[i], bounds, cfg, i, true) }
    }
    const dir = cfg.fromTop ? -1 : 1, g = 460 * dir, strength = cfg.strength, pile = bounds.pile
    pile.fill(0)
    for (let i = 0; i < N; i++) {
        const p = pool.list[i]
        if (p.mode === 1) {
            const c = clamp(Math.round((p.x - bounds.minX) / bounds.pitch), 0, bounds.nCols - 1)
            if (Math.abs(p.y - bounds.floorY[c]) < 7) pile[c]++
        }
    }
    const lenS = smoothed.length
    let lowAvg = 0
    if (lenS > 0) {
        const k = Math.min(6, lenS)
        for (let i = 0; i < k; i++) lowAvg += smoothed[i]
        lowAvg /= k
    }
    const activeAudio = lowAvg > 0.015 || cfg.audioMoving
    let energy = 0
    for (let i = 0; i < N; i++) {
        const p = pool.list[i]
        p.age += dt
        p.vy += g * dt
        if (p.mode === 0) {
            const wX = wallPos(bounds, p.y, p.side), inward = -p.side
            const lane = 1.5 + 5.5 * rand(p.seed + Math.floor(cfg.phase * 2) * 0.03)
            p.vx += (wX + inward * lane - p.x) * 8.5 * dt + Math.sin(cfg.phase * 4.2 + p.seed * 11) * 22 * dt
            p.vx *= Math.exp(-2.4 * dt)
            p.vy = clamp(p.vy, -240, 240)
            p.x += p.vx * dt; p.y += p.vy * dt
            if ((p.x - wX) * inward < 0) { p.x = wX; p.vx = Math.abs(p.vx) * 0.45 * inward + inward * 14 }
            const col = clamp(Math.round((p.x - bounds.minX) / bounds.pitch), 0, bounds.nCols - 1)
            const fy = bounds.floorY[col]
            if ((fy - p.y) * dir <= 14) {
                p.mode = 1
                p.vx += inward * (55 + Math.abs(p.vy) * 0.65)
            }
        } else {
            const col = clamp(Math.round((p.x - bounds.minX) / bounds.pitch), 0, bounds.nCols - 1)
            const amp = lenS > 0 ? smoothed[Math.min(lenS - 1, Math.floor(clamp(p.x / bounds.width, 0, 0.999) * lenS))] : 0
            p.vx += Math.sin(p.x * 0.022 - cfg.phase * 2.6 + p.seed) * (32 + 95 * lowAvg) * strength * dt
            const lPile = col > 0 ? pile[col - 1] : pile[col], rPile = col < bounds.nCols - 1 ? pile[col + 1] : pile[col]
            if (pile[col] > 1) p.vx += (lPile - rPile) * 16 * dt
            p.x += p.vx * dt; p.y += p.vy * dt
            const c2 = clamp(Math.round((p.x - bounds.minX) / bounds.pitch), 0, bounds.nCols - 1)
            const fy = bounds.floorY[c2], cy = bounds.ceilY[c2], sl = bounds.slope[c2]
            const effFloor = fy - dir * Math.min(7, pile[c2] * 1.15)
            if ((p.y - effFloor) * dir >= 0) {
                p.y = effFloor
                if (Math.abs(sl) > 0.14) p.vx += sl * Math.max(40, Math.abs(p.vy)) * 0.85 * dir
                if (p.vy * dir > 42) p.vy = -p.vy * (0.34 + 0.16 * amp)
                else p.vy = 0
                p.vx *= Math.exp(-1.55 * dt)
                if (amp * strength > 0.07) {
                    const kickMask = Math.sin(cfg.phase * 15 + p.seed * 29 + c2 * 0.7)
                    if (kickMask > 0.28 - amp * 0.85) {
                        const kick = (42 + 160 * amp * strength) * (0.4 + 0.6 * rand(p.seed + cfg.phase))
                        p.vy = -dir * kick
                        p.vx += Math.cos(p.seed * 19 + cfg.phase * 6) * (35 + 65 * amp)
                    }
                }
            } else {
                p.vx *= Math.exp(-0.55 * dt)
            }
            const capY = fy - dir * Math.min(16 + Math.round(cfg.lift * 8), Math.max(9, Math.abs(fy - cy) * 0.42))
            if ((capY - p.y) * dir > 0) { p.y = capY; if (p.vy * dir < 0) p.vy *= -0.25 }
            if (p.x <= bounds.minX + 1) { p.x = bounds.minX + 1; p.vx = Math.abs(p.vx) * 0.65 + 18 }
            else if (p.x >= bounds.maxX - 1) { p.x = bounds.maxX - 1; p.vx = -Math.abs(p.vx) * 0.65 - 18 }
            if (p.age >= p.maxLife && cfg.cascade && (i % 2 === 0) && (activeAudio || cfg.lift > 0.05) && Math.abs(p.vy) < 45) {
                spawnParticle(p, bounds, cfg, i, false)
            }
        }
        if (cfg.lift > 0.02) {
            const dx = p.x - cfg.cursorX, dy = p.y - cfg.cursorY, d = Math.hypot(dx, dy)
            if (d < 68) {
                const push = cfg.lift * bell(d, 44), nx = d > 1 ? dx / d : (rand(p.seed) - 0.5) * 2
                p.vx += (nx * 290 * push + cfg.cursorVx * 0.35 * push) * dt
                p.vy += (-dir * (190 + 130 * cfg.lift) * push + cfg.cursorVy * 0.2 * push) * dt
            }
        }
        energy += Math.abs(p.vx) + Math.abs(p.vy)
    }
    return activeAudio || cfg.lift > 0.02 || (energy / N) > 8
}
