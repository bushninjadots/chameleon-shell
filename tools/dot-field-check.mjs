#!/usr/bin/env node
// dot-field-check — components/vis/DotField.js: the path tracing, edge sampling and falling-dot physics behind
// DotVisualizer. Pure: a small stand-in for the Canvas context, no Quickshell. Run: node tools/dot-field-check.mjs
import { readFileSync } from "node:fs"
import { runInNewContext } from "node:vm"

const load = path => runInNewContext(readFileSync(new URL("../" + path, import.meta.url), "utf8")
    .replace(/^\.pragma library\s*$/m, "") + "\n;this", {})
const F = load("components/vis/DotField.js"), G = load("components/Geometry.js")
let failed = 0
const ok = (c, name, extra) => { if (c) console.log("PASS " + name); else { failed++; console.log("FAIL " + name + (extra === undefined ? "" : " :: " + JSON.stringify(extra).slice(0, 300))) } }
const near = (a, b, e = 1e-6) => Math.abs(a - b) <= e

// ---- trace: a context that records where the pen is and what it drew
function recorder() {
    const calls = [], pen = { x: 0, y: 0 }
    const move = (op, x, y, more) => { calls.push({ op, from: { ...pen }, x, y, ...more }); pen.x = x; pen.y = y }
    return { calls,
        beginPath() { calls.length = 0 }, closePath() { calls.push({ op: "Z" }) },
        moveTo: (x, y) => move("M", x, y), lineTo: (x, y) => move("L", x, y),
        quadraticCurveTo: (cx, cy, x, y) => move("Q", x, y, { cx, cy }),
        bezierCurveTo: (ax, ay, bx, by, x, y) => move("C", x, y, { ax, ay, bx, by }),
        arc: (cx, cy, r, a0, a1, ccw) => move("A", cx + r * Math.cos(a1), cy + r * Math.sin(a1), { cx, cy, r, a0, a1, ccw }) }
}
const traced = (d, dx = 0, dy = 0) => { const c = recorder(); F.trace(c, d, dx, dy); return c.calls }
const ends = calls => calls.filter(c => c.op !== "Z").map(c => [c.x, c.y])

ok(JSON.stringify(ends(traced("M 1 2 L 3 4 H 9 V 7 Q 1 1 5 6 C 1 1 2 2 8 9 Z", 10, 20)))
    === JSON.stringify([[11, 22], [13, 24], [19, 24], [19, 27], [15, 26], [18, 29]]), "trace: every command ends where the path says, moved by the offset")
ok(JSON.stringify(ends(traced("M 5 5 L 9 9 Z H 1"))) === JSON.stringify([[5, 5], [9, 9], [1, 5]]), "trace: closing returns the pen to the start of the shape")
ok(traced("").length === 0, "trace: an empty path draws nothing")
// an SVG arc: sweep 1 turns clockwise on screen, the large flag picks the long way round
for (const large of [0, 1]) for (const sweep of [0, 1]) {
    const a = traced("M 0 10 A 10 10 0 " + large + " " + sweep + " 10 0", 3, 4).pop()
    const start = near(a.cx + a.r * Math.cos(a.a0), 3) && near(a.cy + a.r * Math.sin(a.a0), 14)
    const turn = ((a.ccw ? a.a0 - a.a1 : a.a1 - a.a0) + 4 * Math.PI) % (2 * Math.PI)
    ok(start && near(a.x, 13) && near(a.y, 4) && near(a.r, 10) && a.ccw === (sweep === 0) && near(turn, large ? 1.5 * Math.PI : 0.5 * Math.PI),
        "trace: arc large " + large + " sweep " + sweep + " runs start to end, the right way round", { a, turn })
}
ok(traced("M 0 0 A 0 0 0 0 1 6 0").pop().op === "L", "trace: an arc with no radius is a line")
// trace reads one set of numbers per letter: the shell's own outlines must keep to that
const NEED = { M: 2, L: 2, Q: 4, C: 6, A: 7, H: 1, V: 1, Z: 0 }
const outlines = [G.path(400, 48, {}), G.path(400, 300, { radius: 20 }), G.cutoutPath(10, 10, 390, 290, {})]
ok(outlines.every(d => d.length > 20 && (d.match(/[A-Za-z][^A-Za-z]*/g) || []).every(c => NEED[c[0]] !== undefined
    && c.slice(1).trim().split(/[\s,]+/).filter(Boolean).length === NEED[c[0]])), "trace: the shell's outlines use only commands it can replay", outlines)

// ---- sampling: a context that knows one shape
const shape = inside => ({ isPointInPath: inside })
const W = 300, H = 120
const box = shape((x, y) => x >= 20 && x < 280 && y >= 10 && y < 110)
for (const fromTop of [true, false]) {
    const s = F.edgeSamples(box, W, H, fromTop, false, 3, 2)
    ok(s.length > 80 && s.every(p => p.x >= 20 && p.x < 280 && p.depth === 96 && p.y === (fromTop ? 12 : 107)),
        "edge samples from the " + (fromTop ? "top" : "bottom") + ": one per column, inset from the edge", s[0])
}
const hole = F.edgeSamples(box, W, H, true, true, 3, 2)
ok(hole.some(p => p.x < 20 && p.depth === 116) && hole.filter(p => p.x >= 20 && p.x < 280).every(p => p.y === 2 && p.depth === 6), "edge samples of an opening: the band around it", hole[0])
ok(F.edgeSamples(shape(() => false), W, H, true, false, 3, 2).length === 0, "edge samples: nothing drawn, no samples")
const side = F.sideSamples(box, W, H, 20, 60, 3, 2)
ok(side.length > 30 && side.every(p => p.x === (p.side < 0 ? 22 : 277) && p.depth === 18 && p.frac >= 0 && p.frac <= 1 && p.y >= 20 && p.y <= 80), "side samples: both walls, at most 22 px deep", side[0])
ok(F.sideSamples(box, W, H, 20, 0, 3, 2).length === 0, "side samples: no cascade, no samples")

ok(near(F.approach(0, 1, 0, 0.1), 0) && F.approach(0, 1, 10, 0.1) > 0.999 && near(F.approach(F.approach(0, 1, 0.01, 0.1), 1, 0.01, 0.1), F.approach(0, 1, 0.02, 0.1)), "approach: same result whatever the frame rate")
ok(F.bell(0, 40) === 1 && F.bell(40, 40) < 0.4 && near(F.bell(-25, 40), F.bell(25, 40)), "bell: full in the middle, even on both sides")

// ---- the falling dots, in a straight and a slanted vessel, both ways up
const slant = shape((x, y) => y >= 10 && y < 110 && x >= 20 + (y - 10) * 0.3 && x < 280 - (y - 10) * 0.3)
ok(F.buildSandbox(box, W, H, [], true, 10, 3, 2) === null && F.buildSandbox(box, 0, H, side, true, 10, 3, 2) === null, "sandbox: nothing to stand on, no sandbox")
for (const [name, ctx] of [["straight", box], ["slanted", slant]]) for (const fromTop of [false, true]) {
    const label = name + (fromTop ? ", from the top: " : ", from the bottom: ")
    const samples = F.edgeSamples(ctx, W, H, fromTop, false, 3, 2)
    const bounds = F.buildSandbox(ctx, W, H, samples, fromTop, 10, 3, 2)
    ok(bounds && bounds.leftWall.every((l, i) => l < bounds.rightWall[i]) && bounds.floorY.every(Number.isFinite), label + "walls and floor are sound")
    const pool = { list: [] }
    let phase = 0, escaped = null, awake = true
    const run = (seconds, levels, extra) => {
        for (let t = 0; t < seconds; t += 1 / 60) {
            phase = (phase + 1.8 / 60) % (2 * Math.PI)
            awake = F.stepSandbox(pool, bounds, levels, { fromTop, cascade: true, strength: 0.65, audioMoving: false, phase,
                cursorX: 150, cursorY: 60, cursorVx: 0, cursorVy: 0, lift: 0, ...extra }, 1 / 60)
            for (const p of pool.list) {
                const sane = [p.x, p.y, p.vx, p.vy].every(Number.isFinite) && p.x >= 0 && p.x <= W && p.y >= 0 && p.y <= H
                if (!sane && !escaped) escaped = { ...p }
            }
        }
    }
    const loud = Array.from({ length: 24 }, (_, i) => 0.5 + 0.5 * Math.sin(i))
    run(6, loud)
    const count = pool.list.length
    ok(awake && count >= 110 && count <= 220, label + "music keeps it moving, with 110 to 220 dots", { awake, count })
    run(4, loud, { lift: 1, cursorVx: 900, cursorVy: -900 })
    ok(escaped === null && pool.list.length === count, label + "no dot leaves the surface, with loud music and a fast pointer", escaped)
    run(20, [])
    ok(!awake, label + "comes to rest in silence, so the animation can stop")
    ok(pool.list.every(p => p.mode === 1 && Math.abs(p.y - bounds.floorY[Math.max(0, Math.min(bounds.nCols - 1, Math.round((p.x - bounds.minX) / 3)))]) <= 8.5), label + "every dot ends up lying on the floor")
    ok(F.stepSandbox(pool, bounds, [], {}, 0) === false && F.stepSandbox(pool, null, [], {}, 0.016) === false, label + "no time or no vessel, no work")
}

console.log(failed ? "dot-field-check: " + failed + " FAILED" : "dot-field-check: all passed")
process.exit(failed ? 1 : 0)
