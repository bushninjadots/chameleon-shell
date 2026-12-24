#!/usr/bin/env node
// sleeper-check — cases for lock/Sleeper.js (how the figure of ash gathers, comes apart, heals, and falls asleep again).
// Run: node tools/sleeper-check.mjs   (exit 1 on any failure)
import { readFileSync } from "node:fs"
import { fileURLToPath } from "node:url"
import vm from "node:vm"

const read = p => readFileSync(fileURLToPath(new URL("../" + p, import.meta.url)), "utf8")
const S = {}
vm.runInNewContext(read("lock/Sleeper.js").replace(/^\.pragma library\s*$/m, "") +
    "\n;Object.assign(S, { make, disturb, startle, touch, loose, step, hold, eye, mouth, worn, breathGoal, draws, shown, tone, DARK, COLS, ROWS, INHALE, EXHALE })", { S, Math })

let fails = 0
const check = (name, ok, got) => { if (ok) console.log("ok   " + name); else { fails++; console.log("FAIL " + name + "  got: " + JSON.stringify(got)) } }
const run = (s, ms, goal = 0, still = false) => { let moving = true; for (let t = 0; t < ms; t += 16) moving = S.step(s, 0.016, goal, false, still); return moving }
const up = () => { const s = S.make(3); s.box = { x: 0, y: 0, w: 960, h: 540 }; S.disturb(s, 60); run(s, 3000); return s }
const pose = s => S.hold(s, 480, 480, 270, "", 0, false, false)

let s = S.make(1)
check("undisturbed: nothing moves, nothing is drawn", run(s, 5000) === false && s.form === 0, s.form)
S.disturb(s); run(s, 1500)
check("disturbed: he gathers", s.form === 1, s.form)
check("left alone: he sinks back and drawing stops", run(s, 8000) === false && s.form === 0, s.form)

s = up()
const at = pose(s)
for (let x = 100; x < 860; x += 20) { S.touch(s, x, 270, x + 20, 270, 62); S.step(s, 0.016, 0) }
run(s, 300)
const path = S.loose(s, 480, 270), aside = S.loose(s, 480, 520)
check("one pass loosens the grains along the way", path > 0.1, path)
check("and leaves the rest of him alone", aside < 0.02, aside)
check("he stays in his spot", Math.abs(pose(s).x - at.x) < 1e-9 && Math.abs(pose(s).y - at.y) < 480 * 0.03, [at.x, pose(s).x])
for (let i = 0; i < 1400; i++) { const a = i * 0.13, r = 0.05 + 0.9 * ((i * 0.37) % 1); S.touch(s, 480 + Math.cos(a) * 400 * r, 270 + Math.sin(a) * 230 * r, 480 + Math.cos(a + 0.13) * 400 * r, 270 + Math.sin(a + 0.13) * 230 * r, 62); S.step(s, 0.016, 0) }
const spots = [[480, 270], [300, 200], [660, 200], [480, 400]].map(p => S.loose(s, ...p))
check("keep moving and all of him comes apart", Math.min(...spots) > 0.6, spots)
run(s, 14000)
check("stop and he is whole again", s.torn === 0 && s.field.every(v => v === 0), s.torn)
S.touch(s, 100, 100, 100.2, 100, 62)
check("a pointer that rests does nothing", s.torn === 0, s.torn)
S.touch(s, -9000, 0, 9000, 0, 62)
check("nor one that jumps in from elsewhere", s.torn === 0, s.torn)
S.touch(s, -300, -300, 1300, 900, 62)
check("the field stays inside its grid", s.field.length === S.COLS * S.ROWS * 2 && s.field.every(Number.isFinite) && S.loose(s, -5, 9999) === 0, s.field.length)

s = S.make(2); S.startle(s); run(s, 700)
check("wrong password: he lunges", s.form === 1 && S.hold(s, 480, 0, 0, "", 0, true, false).k > 520, s.form)
check("and goes again on his own", run(s, 6000) === false && s.form === 0, s.form)
check("a breath begins and ends without him", S.breathGoal("in", 0.1) === 1 && S.breathGoal("in", 1) === 0 && S.breathGoal("out", 1) === 0)
check("reduced motion: he stands there, still", run(S.make(4), 100, 0, true) === false)

check("at rest there is no ash on the screen", S.shown({ form: 0 }) === 0 && S.shown({ form: 1 }) === 1, S.shown({ form: 0 }))
s = S.make(5); S.disturb(s); run(s, 600)
check("he is there within 0.6 s", s.form === 1, s.form)
const small = S.draws(238, 29), whole = S.draws(2000, 29)
check("a small figure is drawn with few grains, dark and light", small.length <= 6 && small.some(i => i < S.DARK) && small.some(i => i >= S.DARK), small)
check("the lock's too", S.draws(346, 29).length <= 8, S.draws(346, 29))
check("a huge one uses the whole file, each part once", whole.length === 29 && new Set(whole).size === 29 && Math.max(...whole) === 28, whole)
check("a short file is not read past its end", S.draws(238, 3).every(i => i < 3) && S.draws(2000, 3).length === 3, S.draws(2000, 3))

const red = S.tone({ r: 0.4, g: 0.1, b: 0.05 })
check("a dark wallpaper colour is lifted to full light and keeps its hue", red[0] === 1 && Math.abs(red[1] - 0.25) < 1e-9 && Math.abs(red[2] - 0.125) < 1e-9 && red[3] === 1, red)
check("no colour, or black: he stays pale", S.tone(null)[3] === 0 && S.tone({ r: 0, g: 0, b: 0 })[3] === 0, S.tone(null))
const both = ["modules/sleeper/SleeperLayer.qml", "lock/SealFace.qml", "lock/shell.qml", "services/LockModeSync.qml"].map(read)
check("desktop and lock wear the same colours", /tones: LockModeSync\.sleeperTones/.test(both[0]) && /tones: face\.look\.sleeperTones/.test(both[1]) && /j\.sleeper/.test(both[2]) && /sleeper: root\.sleeperTones/.test(both[3]))

// a figure from somebody's own picture (tools/sleeper-figure.py)
const h0 = { x: 0, y: 0, k: 100, yaw: 0, pitch: 0 }, mine = S.worn('{"id":"cat-12ab34","eyes":[[0.4,0.3],[0.6,0.3]]}')
check("the line beside the picture says which figure is worn", mine.id === "cat-12ab34" && mine.eyes.length === 2, mine)
check("the installer's line, or nonsense, is the Sleeper himself", ["1766570000", '{"id":"original"}', "", "null", '{"id":"../x"}', '{"id":7}'].every(t => { const w = S.worn(t); return w.id === "" && w.eyes === undefined }))
check("eyes that make no sense are no eyes", ['"x"', "[[1]]", "[[0.1,0.2],[0.3,9]]", "null"].every(e => S.worn('{"id":"a","eyes":' + e + "}").eyes.length === 0))
check("its eyes are where they were placed", S.eye(h0, false, mine.eyes).x < 0 && Math.abs(S.eye(h0, true, mine.eyes).y + 20) < 1e-9 && S.eye(h0, false, undefined).x === S.eye(h0, false).x, S.eye(h0, true, mine.eyes))
check("the desktop goes in below its eyes, or in the middle", S.mouth(h0, mine.eyes).y > -20 && S.mouth(h0, []).y === 0 && S.mouth(h0).y > 27, [S.mouth(h0, mine.eyes), S.mouth(h0)])

// the picture he is made from is not ours to publish
const ignored = read(".gitignore")
check("the figure's file is kept out of the repository", /sleeper-figure\.png/.test(ignored), ignored.slice(0, 200))

console.log(fails ? "\n" + fails + " failed" : "\nall passed")
process.exit(fails ? 1 : 0)
