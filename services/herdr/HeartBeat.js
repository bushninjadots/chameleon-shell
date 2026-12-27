.pragma library

// HeartBeat — the agents' heart monitor (modules/widgets/herdr): who is on it, in which layout, and the beat itself.
// No state and no Qt; tools/heart-monitor-check.mjs tests this file.

// every agent that is doing something, each with its helpers right below it. They keep their places when their states change.
function rows(workspaces) {
    var all = []
    ;(workspaces || []).forEach(function (s) { (s.agents || []).forEach(function (a) { if (a && a.state !== "idle") all.push(a) }) })
    all.sort(function (a, b) { return a.address < b.address ? -1 : a.address > b.address ? 1 : 0 })
    var known = {}, out = []
    all.forEach(function (a) { known[a.address] = true })
    var own = function (a) { return a.parent && known[a.parent] && a.parent !== a.address }
    all.filter(function (a) { return !own(a) }).forEach(function (a) {
        out.push({ agent: a, helper: false })
        all.forEach(function (b) { if (own(b) && b.parent === a.address) out.push({ agent: b, helper: true }) })
    })
    return out
}
function count(list) {
    var h = list.filter(function (r) { return r.helper }).length
    return { rows: list.length - h, helpers: h }
}

// the one to show when there is room for one: who needs you longest, then who works
function first(list) {
    var best = null, rank = { needs: 0, fault: 0, working: 1, done: 2 }
    list.forEach(function (r) {
        if (!best || rank[r.agent.state] < rank[best.agent.state] || rank[r.agent.state] === rank[best.agent.state] && rank[r.agent.state] === 0 && r.agent.waitS > best.agent.waitS) best = r
    })
    return best
}

// what fits in w x h: { form: "one" | "wide" | "tall", rows: [{ agent, helper, y, h }], more: how many are left out }
var LINE = { wide: 42, helper: 28, tall: 58 }
function layout(list, w, h) {
    var form = h < 90 ? "one" : w >= 400 ? "wide" : "tall"
    if (!list.length) return { form: form, rows: [], more: 0 }
    if (form === "one") return { form: form, rows: [Object.assign({ y: 0, h: h }, first(list))], more: list.length - 1 }
    var want = form === "tall" ? list.filter(function (r) { return !r.helper }) : list
    var size = function (r) { return form === "tall" ? LINE.tall : r.helper ? LINE.helper : LINE.wide }
    var need = want.reduce(function (n, r) { return n + size(r) }, 0)
    // too many: helpers go first, then those who are done, and one line says how many are missing
    var show = want, room = h
    if (need > h * 1.08) {
        room = h - 18
        ;[function (r) { return !r.helper }, function (r) { return r.agent.state !== "done" }].forEach(function (keep) {
            if (show.reduce(function (n, r) { return n + size(r) }, 0) > room) show = show.filter(keep)
        })
        if (!show.length) show = want.filter(function (r) { return !r.helper })
        while (show.length > 1 && show.reduce(function (n, r) { return n + size(r) }, 0) > room) {
            var out = show.map(function (r) { return r.agent.state }).lastIndexOf("working")
            show = show.filter(function (r, i) { return i !== (out >= 0 ? out : show.length - 1) })
        }
    }
    var used = show.reduce(function (n, r) { return n + size(r) }, 0), k = Math.min(1.35, room / used), y = Math.max(0, (room - used * k) / 2)
    var placed = show.map(function (r) { var q = Object.assign({}, r, { y: y, h: size(r) * k }); y += q.h; return q })
    return { form: form, rows: placed, more: want.length - show.length }
}

// how its heart goes: px between beats, height, unevenness
function pace(state) {
    return state === "needs" ? { gap: 36, high: 1, uneven: 1 } : state === "working" ? { gap: 64, high: 0.72, uneven: 0 } : { gap: 64, high: 0, uneven: 0 }
}
function seed(address) {
    var n = 7
    for (var i = 0; i < String(address).length; i++) n = (n * 31 + String(address).charCodeAt(i)) % 9973
    return n / 9973
}

// the beat as heart-trace.frag draws it, for a renderer without shaders
function beat(p) {
    var b = function (c, w) { var d = (p - c) / w; return Math.exp(-d * d) }
    return 0.16 * b(0.2, 0.035) - 0.2 * b(0.32, 0.018) + b(0.37, 0.024) - 0.36 * b(0.425, 0.02) + 0.26 * b(0.6, 0.05)
}
