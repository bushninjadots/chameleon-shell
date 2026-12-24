#!/usr/bin/env node
// helix-check — Inkhelix, the DNA helix visualiser: how it fits a widget, what the sound does to it, its saved options, and
// that every place that lists the visualiser styles knows it. Run: node tools/helix-check.mjs
import { readFileSync } from "node:fs"
import vm from "node:vm"

const read = p => readFileSync(new URL("../" + p, import.meta.url), "utf8")
let fails = 0
const ok = (what, good, got) => { if (!good) { fails++; console.error("FAIL", what, got ?? "") } }
const load = (p, names) => { const o = {}; vm.runInNewContext(read(p).replace(/^\.pragma library\s*/, "") + `\n;Object.assign(out, { ${names} })`, { out: o }); return o }
const H = load("services/widgets/HelixMath.js", "fit, rest, step, angleOf, TURNS")
const F = load("services/widgets/VisShapeFields.js", "read, store, text, supports, HELIX")

// fit: a tall widget stands it up, a strip lays it down, and it always reaches both ends
ok("angles", H.angleOf("", 300, 700) === "up" && H.angleOf("", 416, 208) === "tilt" && H.angleOf("", 1360, 180) === "across" && H.angleOf("up", 1360, 180) === "up" && H.angleOf("nope", 300, 700) === "up")
for (const [w, h] of [[192, 112], [416, 208], [300, 700], [1872, 1000], [1872, 112]]) for (const a of ["", "up", "tilt", "across"]) {
    const f = H.fit(w, h, a), reach = Math.abs(f.dx) > 0.5 ? f.len * f.dx / w : f.len * Math.abs(f.dy) / h
    ok(`fit ${w}x${h} ${a || "auto"} reaches both ends`, reach >= 1, reach)
    ok(`fit ${w}x${h} ${a || "auto"} is a helix, not a coil or a wire`, f.rad > 0 && f.len / H.TURNS / f.rad > 2.4, f.len / H.TURNS / f.rad)
}

const run = (s, sec, levels, o = {}) => { for (let i = 0; i < sec * 60; i++) s = H.step(s, 1 / 60, typeof levels === "function" ? levels(i / 60) : levels, { on: true, react: 1, turn: 1, ...o }); return s }
const flat = v => Array(32).fill(v), kick = t => flat(0).map((_, i) => i < 6 ? Math.exp(-(t % 0.5) * 12) : 0)
let s = run(H.rest(), 2, flat(0.3))
ok("winds up", s.form === 1, s.form)
ok("levels follow the sound", Math.abs(s.bands[10] - 0.3) < 0.01, s.bands[10])
const beat = run(H.rest(), 3.03, kick)
ok("a kick travels: more than one in the history", beat.beats.filter((b, i, a) => i && b > 0.3 && b >= a[i - 1] && b > (a[i + 1] ?? 0)).length >= 2, beat.beats.map(b => b.toFixed(1)).join(" "))
ok("history keeps its length", beat.beats.length === 32 && beat.bands.length === 32)
ok("a held note is not a beat", s.bass < 0.2, s.bass)
ok("louder turns faster", run(H.rest(), 2, flat(0.8)).speed > run(H.rest(), 2, flat(0.05)).speed)
ok("turning speed 0 stands still", run(H.rest(), 2, flat(0.5), { turn: 0 }).spin === H.rest().spin)
ok("reaction scales the levels", run(H.rest(), 2, flat(0.5), { react: 0.3 }).bands[0] < 0.2)
const quiet = run(s, 2.4, flat(0), { on: false })
ok("silence winds it down before the widget sleeps (2.5 s)", quiet.form === 0, quiet.form)
const flung = H.step(s, 1 / 60, flat(0), { on: true, react: 1, turn: 1, held: 0.5 })
ok("a drag turns it and leaves a push", Math.abs(flung.spin - s.spin - 0.5) < 1e-9 && flung.speed > s.speed)
ok("bad levels are silence", run(H.rest(), 0.5, [NaN, undefined, "x"]).bands.every(Number.isFinite))

ok("options round-trip", F.store("helixTurn", 1) === null && F.store("helixTurn", 0) === 0 && F.store("helixReact", 0.55) === 0.55 && F.read("helixReact", 9) === 1.6 && F.text("helixTurn", 0.5) === "50%")
ok("only the helix has them", F.supports("helix", "helixTurn") && !F.supports("bars", "helixTurn") && !F.supports("helix", "visCount"))
const svc = read("services/WidgetLayoutService.qml")
ok("every option can be saved from SYS.CFG", F.HELIX.every(k => svc.includes(`"${k}"`)))
for (const p of ["modules/widgets/VisualizerWidget.qml", "services/widgets/WidgetLayoutMath.js", "modules/customizer/DesktopWidgetsCard.qml", "modules/launcher/CommandPalette.js", "tools/fixtures/widget-visuals/registry.json"])
    ok(`${p} lists it`, /"helix"/.test(read(p)))

// the four shader files agree on the uniforms and the number of turns
const block = p => (read("components/shaders/" + p).match(/uniform buf \{([\s\S]*?)\};/) || [])[1]
ok("one uniform block", block("helix.vert") && block("helix.vert") === block("helix.frag") && block("helix.vert") === block("helix-ink.vert"))
ok("one number of turns", ["helix.vert", "helix.frag", "helix-ink.vert"].every(p => Number((read("components/shaders/" + p).match(/const float T = ([\d.]+)/) || [])[1]) === H.TURNS))
const face = read("modules/widgets/vis/VisHelixFace.qml")
for (const m of block("helix.vert").matchAll(/^\s*\w+ (\w+);/gm)) if (!/^qt_/.test(m[1])) ok(`the face sets ${m[1]}`, new RegExp(`property \\w+ ${m[1]}:`).test(face))
ok("the ribbons fit the shader, and stay under 65535 vertices", (() => { const [, n, c] = face.match(/Qt\.size\((\d+) \* (\d+) - 1, 1\)/); return +n === 36 && read("components/shaders/helix.vert").includes(n * c - 1 + ".0") && n * c * 2 < 65536 })())

console.log(fails ? `${fails} failed` : "helix-check: ok")
process.exit(fails ? 1 : 0)
