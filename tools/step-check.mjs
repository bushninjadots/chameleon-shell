#!/usr/bin/env node
// StepShape.js: where the stepped border's steps sit and how they come out; and the original look, which must not change again.
import { readFileSync } from "node:fs"
const load = (f, names) => new Function(readFileSync(new URL("../" + f, import.meta.url), "utf8").replace(/^\.pragma.*$/m, "") + `;return {${names}}`)()
const S = load("components/StepShape.js", "shapes, reach, rest, room, plan, grown, profile, flat, sides, plain")
const G = load("components/Geometry.js", "path, stepSpec")
let bad = 0
const ok = (name, pass, got) => { console.log((pass ? "ok   " : "FAIL ") + name, pass ? "" : JSON.stringify(got)); if (!pass) bad++ }
const bar = o => S.plan(Object.assign({ long: 1200, short: 32, width: 160, shape: "original", show: "line", vertical: false, margin: 8 }, o))
const notch = { width: 280, depth: 16, slope: 16, radius: 10, pos: 0.5 }

// ── the original: a recess on the top AND the bottom, 10 % of the bar deep, 2 to 4 px, mirrored ──
const p = bar({})
ok("the original steps in on both sides", p.lead.length === 1 && p.back.length === 1 && p.lead[0].d === p.back[0].d && Math.abs(p.lead[0].d - 3.2) < 1e-9 && p.lead[0].c === 600 && p.lead[0].w === 160, p)
ok("2 px on a thin bar, 4 px on a tall one", S.rest("original", 12, true).d === 2 && S.rest("original", 80, true).d === 4)
const ys = G.path(1200, 32, { radius: 0, steps: S.sides(S.plain(G.stepSpec(1200, 32))) }).match(/-?[\d.]+[ ,]-?[\d.]+/g).map(t => Number(t.split(/[ ,]/)[1]))
ok("drawn on the top and the bottom", ys.some(y => Math.abs(y - 3.2) < 0.01) && ys.some(y => Math.abs(y - 28.8) < 0.01), ys)
const side = S.plain(G.stepSpec(38, 300))
ok("and on both sides of a side bar", side.left.length === 1 && side.right.length === 1, side)
ok("a notch's floor stays plain with the original", bar({ notches: [notch] }).lead.every(s => s.d === 0))

// ── the other shapes ──
ok("deeper is deeper, but not on a thin bar", S.rest("deeper", 40, true).d === 5 && S.rest("deeper", 30, true).d === 3)
ok("double has a landing", S.profile(bar({ shape: "double", short: 40 }).lead[0]).length === 8)
ok("drop comes out towards the desktop only", bar({ shape: "drop" }).lead[0].d < 0 && bar({ shape: "drop" }).back[0].d > 0)
ok("three steps on a long bar, one on a short one", bar({ shape: "three" }).lead.length === 3 && bar({ shape: "three", long: 300, width: 72 }).lead.length === 1)
ok("three steps follow the groups of modules", bar({ shape: "three", groups: [{ c: 150, w: 200 }, { c: 1000, w: 100 }] }).lead.map(s => s.c).join() === "150,1000")
ok("every other shape sits on a notch's floor", ["deeper", "double", "drop", "three"].every(shape => { const s = bar({ shape, notches: [notch] }).lead.find(k => k.notch === 0); return s && s.base === 16 && s.c === 600 }))
ok("no step in a cutout or where a panel hangs", bar({ blocked: [{ a: 500, b: 700 }] }).lead.length === 0 && bar({ mouth: { a: 550, b: 620 } }).lead.length === 0 && bar({ mouth: { a: 550, b: 620 } }).back.length === 1)

// ── what it does ──
const f = bar({ show: "workspaces", shape: "drop", follow: { c: 60, w: 50 } }).lead
ok("the step follows the workspace", f.length === 1 && f[0].main && f[0].c === 60 && f[0].w === 50, f)
ok("and stays clear of the bar's end", bar({ show: "workspaces", margin: 16, follow: { c: 20, w: 50 } }).lead[0].c - 14.5 >= 16)
const m = bar({ show: "music", out: 1 }).lead[0], open = bar({ show: "open", out: 1, openW: 320 }).lead[0]
ok("music and news come out as far as the window has room", m.d === -S.reach.music && open.d === -S.reach.open && S.room("original", "music", false) >= S.reach.music && S.room("original", "open", true) >= S.reach.openSide)
ok("wide enough for its text", open.w === 320, open.w)
ok("at rest nothing has moved", JSON.stringify(bar({ show: "open", out: 0 }).lead.map(s => [s.c, s.w, s.d])) === JSON.stringify(p.lead.map(s => [s.c, s.w, s.d])))
const n = bar({ show: "open", out: 1, openW: 320, notches: [notch] }), g = S.grown([notch], n.grow)
ok("in a notch the whole notch grows", n.grow.length === 1 && g[0].depth === 16 + S.reach.open - 2 && g[0].width > 320 && Math.abs(n.lead[0].d) < 1e-9, g)
const two = [Object.assign({}, notch, { pos: 0.2 }), Object.assign({}, notch, { pos: 0.8 })]
ok("music moves in both of two notches", bar({ show: "music", out: 1, notches: two }).grow.length === 2)
ok("the line lies inside the step", S.shapes.every(shape => { const s = bar({ shape, short: 40 }).lead[0]; return S.flat(s) > 40 && S.flat(s) < s.w }))
process.exit(bad ? 1 : 0)
