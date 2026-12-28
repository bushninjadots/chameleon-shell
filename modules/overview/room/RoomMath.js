.pragma library

// RoomMath — where things hang in the dark room (modules/overview/room). You look from the middle of the screen at
// planes that stand in depth: a point (x, y) from the middle, z behind the glass, is drawn at 1 / d of its size with
// d = 1 + z / eye. At n = 1 you stand at the desktop and the workspace in front fills the screen; at n = 0 in the room.

const BACK = 2.0            // d of the workspace in front of you
const POSE = 12                     // a window: mid x, mid y, z, yaw, x, y on the plane, forward, w, h, shade, blur, hot

function clamp(v, a, b) { return Math.max(a, Math.min(b, v)) }
function mix(a, b, k) { return a + (b - a) * k }
function soft(a, b, x) { const k = clamp((x - a) / (b - a), 0, 1); return k * k * (3 - 2 * k) }
function eye(w) { return 1500 * w / 1920 }

// ── the workspaces ── one in front, its two neighbours turned towards you, the others small in rows above.
// Returns one { x, y, z, yaw, back } per workspace, in the room (n = 0).
function places(count, front, w, h) {
    const U = w / 1920, V = h / 1080, F = eye(w), near = F * (BACK - 1), out = []
    const back = []
    for (let i = 0; i < count; i++) if (Math.abs(i - front) > 1) back.push(i)
    const crowd = back.length > 0
    const rows = back.length > 5 ? 2 : 1, cols = Math.ceil(back.length / rows)
    const d = Math.max(rows > 1 ? 8 : 3.8, cols * 1.15)
    const right = back.filter(i => i > front).length
    for (let i = 0; i < count; i++) {
        const s = i - front
        if (Math.abs(s) <= 1) {
            out.push(s === 0 ? { x: 0, y: (rows > 1 ? 260 : crowd ? 195 : 90) * V, z: near, yaw: 0, back: false }
                             : { x: s * 1500 * U, y: (rows > 1 ? 240 : crowd ? 180 : 40) * V, z: near + 980 * U, yaw: s * 0.95, back: false })
            continue
        }
        const at = back.indexOf(i), row = Math.floor(at / cols), here = Math.min(cols, back.length - row * cols), step = w * 1.08 / d
        const lean = rows > 1 ? 0 : (2 * right - back.length) / back.length * Math.min(0.22 * w, Math.max(0, w * 0.94 - here * step) / 2)
        const sx = lean + (at % cols - (here - 1) / 2) * step
        const sy = rows > 1 ? (row === 0 ? -0.41 : -0.235) * h : -0.325 * h
        out.push({ x: sx * d, y: sy * d, z: F * (d - 1), yaw: 0, back: true })
    }
    return out
}
// where the workspace a search found stands: to the right, close, turned a little towards the ring
function foundPlace(w, h) { return { x: 640 * w / 1920, y: 30 * h / 1080, z: eye(w) * 0.95, yaw: 0.34, back: false } }

// a place on the way between the room and the desktop
function between(p, n, w, h) {
    const F = eye(w), m = 1 - n, near = F * (BACK - 1), now = F * (Math.pow(BACK, m) - 1)
    return [p[0] * (1 + 0.9 * n), p[1] * m, p[2] - near + now, p[3]]
}

// ── the windows ── their rectangles on the plane, from Hyprland's: centre from the middle of the screen, back to front.
// `fit` shrinks a workspace whose windows reach past the screen (scrolling layouts), so it stays one workspace wide.
function layerOf(c) { return Number(c.fullscreen) > 0 ? 2 : c.floating === true ? 1 : 0 }
function windows(clients, screen) {
    const out = {}, pidOf = {}
    for (const c of clients || []) if (c && c.address && Number(c.pid) > 1) pidOf[c.address] = Number(c.pid)
    const list = (clients || []).filter(c => c && c.address && c.mapped !== false && c.hidden !== true && c.workspace && c.workspace.id > 0)
        .sort((a, b) => layerOf(a) - layerOf(b) || Number(b.focusHistoryID || 0) - Number(a.focusHistoryID || 0))
    const reach = {}
    list.forEach((c, i) => {
        const at = c.at || [0, 0], size = c.size || [0, 0], full = Number(c.fullscreen) > 0
        const w = full ? screen.w : Math.max(24, Number(size[0]) || 0), h = full ? screen.h : Math.max(24, Number(size[1]) || 0)
        const x = full ? 0 : Number(at[0]) - screen.x + w / 2 - screen.w / 2, y = full ? 0 : Number(at[1]) - screen.y + h / 2 - screen.h / 2
        const id = c.workspace.id
        reach[id] = Math.max(reach[id] || 1, (Math.abs(x) + w / 2) / (screen.w / 2), (Math.abs(y) + h / 2) / (screen.h / 2))
        out[c.address] = { addr: String(c.address), ws: id, x: x, y: y, w: w, h: h, full: full, floating: c.floating === true, order: i, fit: 1,
            tabs: (c.grouped || []).map(String).filter(a => a !== String(c.address)),   // the others it shares its place with
            pids: Array.from(new Set([c.address].concat(c.grouped || []).map(a => pidOf[a]).filter(p => p))),   // the processes behind it and its tabs
            title: String(c.title || c["class"] || ""), cls: String(c["class"] || ""), tall: h > w }
    })
    for (const a in out) out[a].fit = 1 / reach[out[a].ws]
    return out
}
function countOn(wins, id) { let n = 0; for (const a in wins) if (wins[a].ws === id) n++; return n }

// ── seeing ── `pose` is [mid x, mid y, z, yaw]; lx, ly a point on the plane. Returns { x, y, d } on the screen.
function project(pose, lx, ly, w, h) {
    const F = eye(w), d = Math.max(0.05, 1 + (pose[2] - lx * Math.sin(pose[3])) / F)
    return { x: w / 2 + (pose[0] + lx * Math.cos(pose[3])) / d, y: h / 2 + (pose[1] + ly) / d, d: d }
}
// the point of a plane under a point of the screen
function touch(pose, sx, sy, w, h) {
    const F = eye(w), X = sx - w / 2, s = Math.sin(pose[3]), c = Math.cos(pose[3])
    const lx = (X * (1 + pose[2] / F) - pose[0]) / (c + X * s / F)
    const d = 1 + (pose[2] - lx * s) / F
    return d > 0.05 ? { x: lx, y: (sy - h / 2) * d - pose[1], d: d } : null
}
// is that point on a window (its full pose), and how far away
function hits(p, sx, sy, w, h) {
    const t = touch([p[0], p[1], p[2] + p[6], p[3]], sx, sy, w, h)
    return t && Math.abs(t.x - p[4]) <= p[7] / 2 && Math.abs(t.y - p[5]) <= p[8] / 2 ? t.d : -1
}
// a closer look: straight in front of you, as large as the frame leaves room for but never larger than it is. [x, y, z]
function closePlace(ww, wh, hole, w, h) {
    const d = Math.max(1, ww / (0.86 * (hole.x1 - hole.x0)), wh / (0.80 * (hole.y1 - hole.y0)))
    return [((hole.x0 + hole.x1 - w) / 2) * d, ((hole.y0 + hole.y1 - h) / 2 - 0.02 * h) * d, eye(w) * (d - 1)]
}
// how far away a window in your hand is held: never wider or taller than about a quarter of the screen
function handDepth(ww, wh, w, h) { return Math.max(1.6, ww / (0.24 * w), wh / (0.34 * h)) }

// the letters of a title a search found: [start, length], or null when they are not in one piece
function found(title, query) {
    const q = String(query || "").trim().toLowerCase(), at = q ? String(title || "").toLowerCase().indexOf(q) : -1
    return at < 0 ? null : [at, q.length]
}
