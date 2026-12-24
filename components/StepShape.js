.pragma library

// StepShape — where the stepped border's steps sit on a bar, and the outline each one draws. Pure (tools/step-check.mjs).
// A side is written along its own length: `c` centre, `w` width, `d` how far the step goes in (+) or comes out (−).
// The bar has two long sides: the lead side faces the desktop, the back side faces the screen edge.

function clamp(v, lo, hi) { return Math.max(lo, Math.min(hi, v)) }

var shapes = ["original", "deeper", "double", "drop", "three"]
var opens = ["music", "open"]                                // what makes a step come out by itself
var reach = { music: 13, open: 24, openSide: 96 }            // how far, in px

// { d, two, slope }: one side's step at rest. `short` = the bar's thickness; deeper ones stay clear of the modules on a thin bar
function rest(shape, short, lead) {
    const plain = clamp(short * 0.10, 2, 4)
    if (shape === "deeper") return { d: clamp(Math.floor((short - 24) / 2), 3, 5), two: false, slope: 1 }
    if (shape === "double") return { d: clamp(Math.floor((short - 28) / 2), 4, 6), two: true, slope: 1 }
    if (shape === "drop" && lead) return { d: short < 30 ? -4 : -6, two: false, slope: 1.4 }
    return { d: plain, two: false, slope: 1 }
}

// px the window needs past the bar for the steps that come out
function room(shape, show, vertical) {
    return Math.max(shape === "drop" ? 6 : 0, show === "music" ? reach.music : show === "open" ? (vertical ? reach.openSide : reach.open) : 0)
}

// flat floors of the notches on one side: [{ i, a, b, depth }]
function floors(notches, long) {
    return (notches || []).map((n, i) => {
        const c = n.pos > 1 ? n.pos : n.pos * long, slope = n.slope !== undefined ? n.slope : n.depth
        const run = n.curve === "concave" ? Math.max(slope, Math.min(n.radius || 0, n.depth * 2.2)) : slope + (n.radius || 0) * 0.5
        return { i: i, a: c - n.width / 2 + run, b: c + n.width / 2 - run, x0: c - n.width / 2, x1: c + n.width / 2, depth: n.depth }
    }).filter(f => f.b - f.a >= 24 && f.depth > 0)
}

// The steps of both sides. o: { long, short, width (a step's resting width), shape, show, vertical, margin (round or cut ends),
//   notches (lead side), blocked [{a,b}] (a cutout), mouth {a,b} (an open panel, lead side), groups [{c,w}] (the bar's module groups), follow {c,w} | null,
//   out 0..1 (how far it has come out), openW (the width its text wants) }
// → { lead: [step], back: [step], grow: [{ i, by, width }] }; the step that acts carries main: true
function plan(o) {
    const L = rest(o.shape, o.short, true), B = rest(o.shape, o.short, false), m = Math.max(6, o.margin || 0), out = o.out || 0
    const fl = floors(o.notches, o.long), blocked = o.blocked || []
    const free = (a, b) => a >= m && b <= o.long - m && !blocked.some(k => a < k.b && b > k.a)
    const fit = (c, w) => { const a = Math.max(c - w / 2, m), b = Math.min(c + w / 2, o.long - m); return { c: (a + b) / 2, w: Math.max(0, b - a) } }
    const wide = o.width * (o.shape === "deeper" || o.shape === "double" ? 1.15 : 1)
    const mid = { c: o.long / 2, w: wide }
    let spots = [mid]
    if (o.shape === "three" && o.long >= 420) {
        const g = (o.groups || []).filter(x => x && x.w > 20)
        spots = g.length > 1 ? g.map(x => ({ c: x.c, w: clamp(x.w, 48, 220) })) : [1 / 6, 1 / 2, 5 / 6].map(f => ({ c: o.long * f, w: wide }))
    }
    const make = (s, r) => ({ c: s.c, w: s.w, d: r.d, two: r.two && s.w >= 48, slope: r.slope, r: 0, base: 0, notch: -1, main: false })
    const back = spots.map(s => make(fit(s.c, s.w), B)).filter(s => s.w >= 28 && free(s.c - s.w / 2, s.c + s.w / 2))

    // on the lead side a step inside a notch sits on its floor
    const lead = [], shut = s => o.mouth && s.c - s.w / 2 < o.mouth.b && s.c + s.w / 2 > o.mouth.a
    const seat = s => {
        const f = fl.find(k => s.c > k.x0 && s.c < k.x1)
        if (!f) return fl.some(k => s.c + s.w / 2 > k.x0 - 4 && s.c - s.w / 2 < k.x1 + 4) ? null : s
        if (o.shape === "original" && !(o.show === "workspaces")) s.d = 0      // the original leaves a notch's floor plain
        s.base = f.depth; s.notch = f.i; s.c = clamp(s.c, f.a + 14, f.b - 14)
        s.w = Math.min(s.w, (Math.min(s.c - f.a, f.b - s.c) - 2) * 2, (f.b - f.a) * 0.7)
        return s
    }
    const at = fl.length && o.shape !== "three" ? fl.map(f => ({ c: (f.a + f.b) / 2, w: wide })) : spots
    for (const p of at) { const s = seat(make(fit(p.c, p.w), L)); if (s && s.w >= 28 && !shut(s) && free(s.c - s.w / 2, s.c + s.w / 2)) lead.push(s) }

    const acts = o.show === "workspaces" ? o.follow : opens.indexOf(o.show) >= 0
    const grow = []
    if (acts && o.show === "workspaces") {
        const s = seat(make(fit(o.follow.c, Math.max(28, o.follow.w)), L))
        if (s && s.w >= 16 && !shut(s)) {
            s.main = true; s.two = false; s.slope = Math.min(s.slope, 0.8)      // narrow: steep sides leave room for its line
            const keep = o.shape === "three" ? lead.filter(k => Math.abs(k.c - s.c) > (k.w + s.w) / 2 + 8) : []
            return { lead: keep.concat([s]), back: back, grow: grow }
        }
    }
    const main = lead.reduce((best, s) => !best || Math.abs(s.c - o.long / 2) < Math.abs(best.c - o.long / 2) - 1 ? s : best, null)
    if (main) main.main = true
    // music moves in every notch when none of them is in the middle (one on each side)
    if (o.show === "music" && main && main.notch >= 0 && Math.abs(main.c - o.long / 2) > main.w / 2) for (const s of lead) s.main = s.notch >= 0
    if (acts && o.show !== "workspaces" && out > 0) for (const main of lead.filter(s => s.main)) {
        const by = o.show === "music" ? reach.music : o.vertical ? reach.openSide : reach.open
        if (main.notch >= 0) {                              // the whole notch grows, and the step in its floor flattens out
            grow.push({ i: main.notch, by: (by - 2) * out, width: (o.openW || 0) + 36 })
            main.d *= 1 - out
            main.w += (Math.max(main.w, o.openW || 0) - main.w) * out
        } else {
            const want = o.show === "open" ? (o.vertical ? 72 : Math.max(main.w, o.openW || 0)) : Math.max(main.w * 1.12, o.vertical ? 72 : 130)
            const near = lead.filter(s => s !== main).concat(fl.map(f => ({ c: (f.x0 + f.x1) / 2, w: f.x1 - f.x0 })))
            const side = near.reduce((h, s) => Math.min(h, Math.abs(s.c - main.c) - s.w / 2 - 10), Math.min(main.c, o.long - main.c) - m)
            main.d += (-by - main.d) * out
            main.w += (clamp(want, 28, Math.max(main.w, side * 2)) - main.w) * out
            main.slope += ((o.show === "open" ? (o.vertical ? 0.1 : 0.6) : 1) - main.slope) * out
            main.r = 4 * out
            if (out > 0.05) main.two = false
        }
    }
    return { lead: lead, back: back, grow: grow }
}

// the notches as drawn while a step has made some of them grow
function grown(notches, grow) {
    if (!grow || !grow.length) return notches
    return notches.map((n, i) => {
        const g = grow.find(k => k.i === i)
        return !g ? n : Object.assign({}, n, { depth: n.depth + g.by,
            width: n.width + Math.max(0, g.width + 2 * (n.slope !== undefined ? n.slope : n.depth) - n.width) * Math.min(1, g.by / 11) })
    })
}

// one step's corners along its side, left to right: [{ u, v (in from the edge), r }]
function profile(s) {
    const a = s.c - s.w / 2, b = s.c + s.w / 2, k = Math.abs(s.d) * (s.slope || 1), r = s.r || 0
    if (Math.abs(s.d) < 0.05 || s.w - k * 2 < 6) return []
    if (s.two) {
        const h = s.d / 2, q = Math.abs(h), land = 7
        return [{ u: a, v: 0, r: 0 }, { u: a + q, v: h, r: 0 }, { u: a + q + land, v: h, r: 0 }, { u: a + 2 * q + land, v: s.d, r: 0 },
                { u: b - 2 * q - land, v: s.d, r: 0 }, { u: b - q - land, v: h, r: 0 }, { u: b - q, v: h, r: 0 }, { u: b, v: 0, r: 0 }]
    }
    return [{ u: a, v: 0, r: r }, { u: a + k, v: s.d, r: r }, { u: b - k, v: s.d, r: r }, { u: b, v: 0, r: r }]
}
// the flat part of a step, where its line lies
function flat(s) { return Math.max(0, s.w - 2 * (Math.abs(s.d) * (s.slope || 1) + (s.two ? 7 : 0))) }

// Geometry.path's `steps` hook: the corners of the steps of `side` that fit in [lo, hi] at this level (0 = the bar's edge,
// a notch's depth = its floor), in order along the side
function sides(map) {
    return (side, lo, hi, level) => {
        const out = []
        for (const s of ((map && map[side]) || []).slice().sort((a, b) => a.c - b.c)) {
            if ((s.base || 0) > 0 !== level > 0 || s.c - s.w / 2 < lo - 0.5 || s.c + s.w / 2 > hi + 0.5) continue
            out.push(...profile(s))
        }
        return out
    }
}
// the original step on both long sides, for a shape nobody plans steps for (a panel). spec: Geometry.stepSpec
function plain(spec) {
    if (!spec) return null
    const p = plan({ long: spec.long, short: spec.short, width: spec.width, shape: "original" })
    return spec.vertical ? { left: p.back, right: p.lead } : { top: p.back, bottom: p.lead }
}
