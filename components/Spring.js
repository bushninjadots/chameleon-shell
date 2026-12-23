.pragma library

// Spring — exact damped-spring motion for surfaces that grow out of the bar (BarPopoutStage, BentoControlCenter).
// step() uses the closed-form solution of x'' = -k (x - target) - c v (unit mass), so a run is identical at 60 Hz,
// 144 Hz or across an uneven frame. travel() drives a 0..1 reveal: it keeps the velocity it is given, so turning a
// closing panel around carries on from where and how fast it is (no jump), and a close ends the moment it reaches 0.

function num(v, d) { const n = Number(v); return isFinite(n) ? n : d }

function step(x, v, target, k, c, dt) {
    x = num(x, 0); v = num(v, 0); target = num(target, 0)
    const t = Math.max(0, num(dt, 0))
    if (!(k > 0) || t === 0) return { x: x, v: v }
    const w = Math.sqrt(k), z = c / (2 * w), y = x - target
    if (Math.abs(z - 1) < 1e-6) {                       // critically damped
        const B = v + w * y, e = Math.exp(-w * t)
        return { x: target + (y + B * t) * e, v: (B - w * (y + B * t)) * e }
    }
    if (z < 1) {                                        // underdamped
        const wd = w * Math.sqrt(1 - z * z), e = Math.exp(-z * w * t)
        const B = (v + z * w * y) / wd, cs = Math.cos(wd * t), sn = Math.sin(wd * t)
        return { x: target + e * (y * cs + B * sn), v: e * ((B * wd - z * w * y) * cs - (y * wd + z * w * B) * sn) }
    }
    const s = Math.sqrt(z * z - 1), r1 = -w * (z - s), r2 = -w * (z + s)   // overdamped
    const C1 = (v - r2 * y) / (r1 - r2), C2 = y - C1, e1 = Math.exp(r1 * t), e2 = Math.exp(r2 * t)
    return { x: target + C1 * e1 + C2 * e2, v: C1 * r1 * e1 + C2 * r2 * e2 }
}

// [stiffness, damping] per Theme.motionSpring (the preset's spring; its style when it names none). Open: "slide" (and
// anything unknown) is critically damped, 90 % open in about 180 ms, never past its place; "pop"/"zoom" have a damping
// ratio of 0.75, about 3 % past and back; "bouncy" (the Bouncy preset, still a slide) 0.62, about 8 % past and back.
// Close: a ratio of 0.85 at 34 rad/s for every style, so the free edge reaches the bar in about 145 ms still moving
// and stops.
const OPEN_SLIDE = [467, 2 * Math.sqrt(467)]
const OPEN_LIVELY = [576, 36]
const OPEN_BOUNCY = [520, 28.3]
const CLOSE = [1156, 57.8]
function preset(style) {
    const open = style === "bouncy" ? OPEN_BOUNCY : style === "pop" || style === "zoom" ? OPEN_LIVELY : OPEN_SLIDE
    return { open: open, close: CLOSE }
}

// The time a frame may move a surface by: the first few count as at most one 60 Hz frame, later ones as at most two.
function frameStep(dt, tick) { return Math.min(Math.max(0, num(dt, 0)), tick < 4 ? 1 / 60 : 1 / 30) }

// One frame of a reveal from p (0 closed, 1 open) at velocity v (per second) towards to. speed is Theme's motion speed
// factor (2 = twice as slow); 0 or less lands at once. Returns { p, v, done }; done lands exactly on 0 or 1.
function travel(p, v, to, dt, style, speed) {
    const end = num(to, 0) > 0 ? 1 : 0
    const sp = num(speed, 1)
    if (!(sp > 0)) return { p: end, v: 0, done: true }
    const sprung = preset(style)[end ? "open" : "close"]
    const n = step(num(p, 0), num(v, 0), end, sprung[0], sprung[1], Math.min(0.05, Math.max(0, num(dt, 0))) / sp)
    if (end && Math.abs(1 - n.x) < 0.001 && Math.abs(n.v) < 0.03) return { p: 1, v: 0, done: true }
    if (!end && n.x <= 0.001) return { p: 0, v: 0, done: true }
    return { p: n.x, v: n.v, done: false }
}
