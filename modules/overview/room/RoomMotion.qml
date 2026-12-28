pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import "RoomMath.js" as RM
import "../../../components/Spring.js" as Sp

// RoomMotion — everything that moves in the dark room, on one clock. A thing always has a place it belongs to; when that
// place changes, the difference is kept and springs away, so whatever happens in the middle of a move (a turn, a search, a
// window dropped, Hyprland tiling anew) carries on from where it is. The clock stops when nothing is on its way.
Item {
    id: motion
    required property var ov                    // RoomOverview
    property int rev: 0                         // a new one with every frame: the windows read their poses again
    property var poses: ({})                    // address: RoomMath's twelve numbers
    property var planes: ({})                   // workspace id: [x, y, z, yaw] now
    property real n: 1                          // 1 the desktop, 0 the room
    property real veil: 0                       // how much of the room is there at all
    property real time: 0
    readonly property alias moving: clock.running
    readonly property real speed: Theme.motionSpeed
    readonly property bool still: speed <= 0     // less motion: everything is in its place at once and the room only fades

    property var _ws: ({})                      // id: { t: target, c: what is left, v: its speed }
    property var _win: ({})                     // address: { ws, l: own numbers, c, v, dust, wait }
    property var _n: [1, 0]
    property var _sway: [0, 0, 0, 0]            // x, its speed, y, its speed: the room follows the pointer a little
    property bool _begun: false
    property bool awake: false

    // several slow frames in a row while there is dust: draw less of it, now and the next time
    property int _slow: 0
    function _spare(real, dusty) {
        _slow = dusty && real > 0.045 ? _slow + 1 : 0
        if (_slow > 5 && ov.spared < 2) { ov.spared++; _slow = 0 }
    }
    function wake() { if (ov.shown) awake = true }
    function dustOf(addr) { const r = _win[addr]; return rev >= 0 && r ? r.dust : 0 }

    // how far a workspace still is from its place, 0 to 1
    function drift(id) { const r = _ws[id]; return rev >= 0 && r ? Math.min(1, (Math.abs(r.c[0]) + Math.abs(r.c[1])) / (0.22 * Math.max(1, ov.width))) : 0 }

    // ── places ──
    function _plane(id) {
        const r = _ws[id]
        if (!r) return [0, 0, 0, 0]
        const p = r.t.map((x, i) => x + r.c[i]), b = RM.between(p, n, ov.width, ov.height)
        if (r.back) b[1] -= 700 * n * ov.height / 1080 * 1.7
        b[0] -= _sway[0] * (1 - n); b[1] -= _sway[2] * (1 - n)
        return b
    }
    // where a window belongs right now: on its workspace, or in your hand
    function _home(w) {
        const own = ov.ownPose(w)                    // [x, y, forward, w, h, shade, blur, hot]
        if (ov.heldAddr === w.addr) {
            const hole = ov.plan ? ov.plan.hole : null, W = ov.width, H = ov.height
            if (ov.landing && hole && planes[hole.ws]) {     // let go: into its place, without waiting for Hyprland
                const q = planes[hole.ws], f = ov.fitOf(hole.ws)
                return [q[0], q[1], q[2], q[3], hole.x * f, hole.y * f, 0, hole.w * f, hole.h * f].concat(own.slice(5))
            }
            // over a place it could take it hangs small beside the pointer, so you see that place
            const d = RM.handDepth(w.w, w.h, W, H) * (hole ? 1.7 : 1), aside = (at, half, size) => hole ? (at + 2 * half + 28 > size ? at - half - 18 : at + half + 18) : at
            return [(aside(ov.pointer.x, w.w / 2 / d, W) - W / 2) * d, (aside(ov.pointer.y, w.h / 2 / d, H) - H / 2) * d, RM.eye(W) * (d - 1), 0, 0, 0, 0].concat(own.slice(3))
        }
        if (ov.nearAddr === w.addr) return RM.closePlace(w.w, w.h, ov.hole, ov.width, ov.height).concat([0, 0, 0, 0], own.slice(3))
        const p = planes[w.ws] || _plane(w.ws), k = RM.mix(w.fit, 1, n), forward = own[2] * (1 - n)
        // stepping forward it grows where it is, instead of sliding out from the middle of the screen
        const near = 1 + forward / (RM.eye(ov.width) + p[2]), x = own[0] * k, y = own[1] * k
        return [p[0], p[1], p[2], p[3], x, (p[1] + y) * near - p[1], forward, own[3] * k, own[4] * k].concat(own.slice(5))
    }
    // the places changed: keep every difference, it springs away
    function retarget() {
        const list = ov.wsList, at = RM.places(list.length, ov.frontIdx, ov.width, ov.height)
        const before = {}
        for (const a in _win) before[a] = poses[a]
        const seen = {}
        list.forEach((w, i) => {
            const p = ov.foundWs === w.id ? RM.foundPlace(ov.width, ov.height) : at[i], t = [p.x, p.y, p.z, p.yaw]
            const r = _ws[w.id]
            seen[w.id] = true
            if (!r) { _ws[w.id] = { t: t, c: [0, 0, 0, 0], v: [0, 0, 0, 0], back: p.back }; return }
            if (still || !_begun) { r.c = [0, 0, 0, 0]; r.v = [0, 0, 0, 0] }
            else for (let k = 0; k < 4; k++) r.c[k] += r.t[k] - t[k]
            r.t = t; r.back = p.back
        })
        for (const id in _ws) if (!seen[id]) delete _ws[id]
        _place()
        const wins = ov.wins
        for (const a in wins) {
            const w = wins[a], home = _home(w), old = before[a]
            const r = _win[a]
            if (!r || !old) {
                // new here: together at once on the workspace you came from, out of dust on the others
                _win[a] = { c: home.map(() => 0), v: home.map(() => 0), dust: !_begun && w.ws === ov.activeId || ov.dustSteps <= 0 ? 0 : 0.62, wait: _begun ? 0 : 0.10 + 0.09 * Math.abs(ov.idxOf(w.ws) - ov.frontIdx) }
                continue
            }
            if (still || !_begun) { r.c.fill(0); r.v.fill(0) }
            else for (let k = 0; k < RM.POSE; k++) r.c[k] = old[k] - home[k]
        }
        for (const a in _win) if (!wins[a]) delete _win[a]
        _pose()
        rev++
        wake()
    }
    function _place() { const m = {}; for (const id in _ws) m[id] = _plane(id); planes = m }
    function _pose() {
        const m = {}, wins = ov.wins
        for (const a in wins) { const r = _win[a]; if (r) m[a] = _home(wins[a]).map((x, i) => x + r.c[i]) }
        poses = m
    }

    // ── the clock ──
    function begin() {                               // the overview opens: stand at the desktop
        if (veil > 0) { wake(); return }             // it was still closing: just turn around
        _ws = {}; _win = {}; _begun = false; _n = [1, 0]; n = 1; _sway = [0, 0, 0, 0]; time = 0
        retarget()
        _begun = true
    }
    function reset() { _begun = false; awake = false; veil = 0; n = 1; _n = [1, 0]; _ws = {}; _win = {}; poses = ({}); planes = ({}); rev++ }
    function frame(real) {
        const jump = still, dt = jump ? 0 : Math.min(0.05, real) / speed
        const closing = !ov.open
        let busy = false, dusty = false
        const spring = (x, v, to, k, eps) => {
            if (jump) return [to, 0]
            const s = Sp.step(x, v, to, k, 2 * Math.sqrt(k), dt)
            if (Math.abs(s.x - to) < eps && Math.abs(s.v) < eps * 4) return [to, 0]
            busy = true
            return [s.x, s.v]
        }
        time += dt
        _n = spring(_n[0], _n[1], closing && !jump ? 1 : 0, closing ? 170 : 58, 0.0008)
        n = _n[0]
        const far = Theme.reducedMotion || ov.pointer.x < 0 || closing ? [0, 0] : [(ov.pointer.x - ov.width / 2) * 0.20, (ov.pointer.y - ov.height / 2) * 0.14]
        const sx = spring(_sway[0], _sway[1], far[0], 34, 0.15), sy = spring(_sway[2], _sway[3], far[1], 34, 0.15)
        _sway = [sx[0], sx[1], sy[0], sy[1]]
        for (const id in _ws) {
            const r = _ws[id]
            for (let k = 0; k < 4; k++) if (r.c[k] !== 0 || r.v[k] !== 0) { const s = spring(r.c[k], r.v[k], 0, closing ? 150 : 50, k === 3 ? 0.0004 : 0.2); r.c[k] = s[0]; r.v[k] = s[1] }
        }
        for (const a in _win) {
            const r = _win[a]
            for (let k = 0; k < RM.POSE; k++) if (r.c[k] !== 0 || r.v[k] !== 0) { const s = spring(r.c[k], r.v[k], 0, 90, k === 3 || k > 8 ? 0.002 : 0.2); r.c[k] = s[0]; r.v[k] = s[1] }
            if (r.dust > 0) {
                dusty = true
                if (jump) r.dust = 0
                else if (r.wait > 0) r.wait -= dt
                else r.dust = Math.max(0, r.dust - dt * (0.12 + 1.35 * r.dust))
                if (closing) r.dust = Math.max(0, r.dust - dt * 2)
                busy = busy || r.dust > 0
            }
        }
        _spare(real, dusty)
        // there at once when it opens (the windows still lie on the real ones), gone once you have walked in
        const show = !closing ? 1 : jump ? 0 : 1 - RM.soft(0.955, 0.998, n), fade = Theme.reducedMotion ? 0.12 : 0.07
        if (closing ? veil > show : veil < 1) { veil = RM.clamp(veil + (closing ? -1 : 1) * real / fade, closing ? show : 0, 1); busy = busy || veil < 1 }
        _place(); _pose(); rev++
        if (closing && veil <= 0.001) { ov.finished(); return }
        if (!busy && !closing) { awake = false; ov.actions.rested() }
    }
    FrameAnimation { id: clock; running: motion.awake && motion.ov.running; onTriggered: motion.frame(frameTime) }
}
