#!/usr/bin/env node
// heart-monitor-check — the agents' heart monitor: who is on it, what fits, how each heart goes (services/herdr/HeartBeat.js),
// and that the shader draws the same beat.
import { readFileSync } from "node:fs"
import vm from "node:vm"
import { fileURLToPath } from "node:url"

const root = fileURLToPath(new URL("..", import.meta.url)), src = p => readFileSync(root + p, "utf8")
const box = {}
vm.runInNewContext(src("services/herdr/HeartBeat.js").replace(/^\.pragma library/m, "") + "\n;__out = { rows, count, first, layout, pace, seed, beat }", box)
const HB = box.__out
let failed = 0, n = 0
const ok = (name, cond, got) => { n++; if (!cond) { failed++; console.log("FAIL " + name + (got === undefined ? "" : " " + JSON.stringify(got))) } }

const a = (address, state, parent = "", waitS = 0) => ({ address, state, parent, waitS })
const spaces = [{ agents: [a("b1", "working"), a("b3", "done", "b1"), a("b2", "working", "b1")] }, { agents: [a("a1", "needs", "", 60), a("a2", "done"), a("c2", "idle")] }]
const list = HB.rows(spaces)
ok("helpers stand below their agent, idle ones are left out", list.map(r => r.agent.address).join() === "a1,a2,b1,b2,b3" && list.map(r => +r.helper).join() === "0,0,0,1,1", list)
ok("the order does not follow the states", HB.rows([{ agents: spaces[1].agents.concat(spaces[0].agents).reverse() }]).map(r => r.agent.address).join() === "a1,a2,b1,b2,b3")
ok("a helper whose agent is gone still shows", HB.rows([{ agents: [a("x", "working", "gone")] }]).length === 1)
ok("an agent that helps itself does not vanish", HB.rows([{ agents: [a("x", "working", "x")] }]).length === 1)
ok("counted apart", (c => c.rows === 3 && c.helpers === 2)(HB.count(list)))
ok("one line: who needs you, the longest first", HB.first(list).agent.address === "a1" && HB.first(HB.rows([{ agents: [a("p", "needs", "", 5), a("q", "needs", "", 50)] }])).agent.address === "q")
ok("nobody at work", HB.rows([]).length === 0 && HB.layout([], 400, 200).rows.length === 0 && HB.first([]) === null)

ok("three forms", HB.layout(list, 420, 48).form === "one" && HB.layout(list, 640, 300).form === "wide" && HB.layout(list, 280, 300).form === "tall")
ok("wide shows everybody", HB.layout(list, 640, 220).rows.length === 5 && HB.layout(list, 640, 220).more === 0)
ok("tall leaves the helpers out", HB.layout(list, 280, 220).rows.length === 3)
const many = HB.rows([{ agents: Array.from({ length: 14 }, (_, i) => a("m" + String(i).padStart(2, "0"), i === 9 ? "needs" : i % 3 ? "working" : "done")) }])
for (const [w, h] of [[640, 300], [640, 140], [280, 300], [280, 132], [900, 95]]) {
    const p = HB.layout(many, w, h), end = p.rows[p.rows.length - 1]
    ok(`fourteen agents in ${w}x${h}: nothing hangs out`, end.y + end.h <= h + 0.5 && p.rows[0].y >= 0 && p.rows.length + p.more === 14, p)
    ok(`fourteen agents in ${w}x${h}: the one that needs you stays`, p.rows.some(r => r.agent.state === "needs"))
}
ok("working beats, needing races, done is flat", HB.pace("working").high > 0 && HB.pace("needs").gap < HB.pace("working").gap && HB.pace("done").high === 0 && HB.pace("fault").high === 0)
ok("hearts are out of step", new Set(["a1", "a2", "b1", "attic/b1"].map(HB.seed)).size === 4 && HB.seed("a1") < 1)
ok("the beat starts and ends flat, with one peak", Math.abs(HB.beat(0)) < 0.01 && Math.abs(HB.beat(1)) < 0.01 && HB.beat(0.37) > 0.9 && HB.beat(0.6) < 0.4)

const nums = s => [...s.matchAll(/([\d.]+)? ?\*? ?b(?:ump)?\((?:p, )?([\d.]+), ([\d.]+)\)/g)].map(m => [m[1] ?? "1", m[2], m[3]].join())
const js = nums(src("services/herdr/HeartBeat.js").match(/return 0\.16 \* b.*/)[0]), gl = nums(src("components/shaders/heart-trace.frag").match(/return strong \* \(.*/)[0])
ok("the shader and the plain line draw one beat", js.length === 5 && js.join() === gl.join(), [js, gl])
const frag = src("components/shaders/heart-trace.frag"), qml = src("modules/widgets/herdr/HeartTrace.qml"), face = src("modules/widgets/HeartMonitorWidget.qml")
for (const k of ["box", "pulse", "ink", "tip"]) ok("HeartTrace sets " + k, new RegExp("vec4 " + k + ";").test(frag) && new RegExp("property vector4d " + k + ":").test(qml))
ok("it ticks only while a heart beats and motion is on", /running: root\.moves && root\.beating/.test(face) && /!Theme\.reducedMotion/.test(face))
ok("a fault is marked, not only coloured", /\[!\] error/.test(face) && /HazardBar/.test(face))
ok("a click opens that agent", /jumpToAgent\(row\.agent\.address, false\)/.test(face) && /pressedAddress === row\.agent\.address/.test(face))

console.log(failed ? "heart-monitor-check: " + failed + " of " + n + " failed" : "PASS heart-monitor-check: " + n + " cases")
process.exit(failed ? 1 : 0)
