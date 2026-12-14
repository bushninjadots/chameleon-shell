#!/usr/bin/env node
// continuous-corner-check — components/ContinuousCorner.js and its users (BarPopoutMath.panelSvg, HerdrGeom, PopoutOutline).
// Run: node tools/continuous-corner-check.mjs  (exit 1 on failure)
import { readFileSync } from "node:fs"
import { fileURLToPath } from "node:url"
import vm from "node:vm"

const root = fileURLToPath(new URL("..", import.meta.url))
const strip = s => s.replace(/^\.pragma library\s*$/m, "").replace(/^\.import .*$/mg, "")
const CC = vm.runInNewContext(strip(readFileSync(root + "components/ContinuousCorner.js", "utf8")) + "\n;({ via, arc, at })", { Math, String })
const M = vm.runInNewContext(strip(readFileSync(root + "modules/island/BarPopoutMath.js", "utf8")) + "\n;({ panelSvg })", { Math, Number, isFinite, CC })
const G = vm.runInNewContext(strip(readFileSync(root + "modules/herdr/HerdrGeom.js", "utf8")) + "\n;({ paths, style })", { Math, Number, CC })
let fails = 0, pass = 0
const ok = (n, c, got) => { if (c) pass++; else { fails++; console.log("FAIL " + n + (got === undefined ? "" : "  got: " + JSON.stringify(got))) } }
const nums = s => (s.match(/-?\d+(\.\d+)?/g) || []).map(Number)
const id = v => String(v)

// unit corner: S (0,0) → C (10,0) → E (10,10)
const u = CC.via(0, 0, 10, 0, 10, 10, id)
const n = nums(u)
ok("two cubic segments", (u.match(/C/g) || []).length === 2, u)
ok("ends exactly at E", n[10] === 10 && n[11] === 10, n)
ok("knot is the n=2.5 superellipse midpoint", Math.abs(n[4] - 7.579) < 1e-9 && Math.abs(n[5] - 2.421) < 1e-9, n)
ok("leaves along the entry edge with zero curvature (both controls on it)", n[1] === 0 && n[3] === 0, n)
ok("arrives along the exit edge with zero curvature", n[6] === 10 && n[8] === 10, n)
ok("C1 at the knot (mirrored handles)", Math.abs((n[4] - n[2]) - (n[6] - n[4])) < 1e-9 && Math.abs((n[5] - n[3]) - (n[7] - n[5])) < 1e-9, n)
ok("tiny corner falls back to a line", CC.via(0, 0, 0.2, 0, 0.2, 0.2, id) === " L0.2 0.2")

// arc form picks the corner point an SVG arc of that sweep rounds
ok("arc sweep 1 right-then-down rounds (10,0)", CC.arc(0, 0, 10, 10, 1, id) === CC.via(0, 0, 10, 0, 10, 10, id))
ok("arc sweep 0 right-then-down rounds (0,10)", CC.arc(0, 0, 10, 10, 0, id) === CC.via(0, 0, 0, 10, 10, 10, id))
ok("at() infers the start from the sweep", CC.at(10, 0, 10, 10, 1, id) === CC.via(0, 0, 10, 0, 10, 10, id))
ok("at() sweep 0 mirrors", CC.at(10, 0, 10, 10, 0, id) === CC.via(20, 0, 10, 0, 10, 10, id))

// users
const round = M.panelSvg(100, 40, 300, 200, 40, 2, 14, 14, 12, false, null, false)
ok("round panel uses continuous corners (no arcs)", !/A/.test(round.stroke) && (round.stroke.match(/C/g) || []).length === 8, round.stroke)
ok("round panel has no NaN", !/NaN/.test(round.fill + round.stroke))
const bottom = M.panelSvg(100, 0, 300, 200, 200, 2, 14, 14, 12, true, null, false)
ok("bottom panel mirrored, still continuous", !/A|NaN/.test(bottom.stroke) && nums(bottom.stroke).some(v => v < 200))
const cham = M.panelSvg(100, 40, 300, 200, 40, 2, 14, 14, 12, false, null, true)
ok("chamfered panel keeps straight cuts", !/[AC]/.test(cham.stroke), cham.stroke)
const shoulders = M.panelSvg(100, 40, 300, 200, 40, 0, 0, 0, 12, false, { leftShoulder: { hx: 160, s: 10 }, rightShoulder: { hx: 340, s: 10 } }, false)
ok("stepped shoulders continuous too", !/A|NaN/.test(shoulders.stroke) && /C/.test(shoulders.stroke), shoulders.stroke)
ok("zero-size panel stays empty", M.panelSvg(0, 0, 0, 0, 0, 0, 0, 0, 0, false, null, false).stroke === "")
const hp = G.paths(Object.assign({ hx1: 0, hx2: 600, dx1: 100, dx2: 500, T: 20, d: 300 }, G.style("pill", 8)))
ok("Herdr round drawer has no arcs", !/A/.test(hp.stroke) && /C/.test(hp.stroke), hp.stroke)
const hn = G.paths(Object.assign({ hx1: 0, hx2: 600, dx1: 100, dx2: 500, T: 20, d: 300 }, G.style("notch", 8)))
ok("Herdr notch drawer keeps chamfers", !/[AC]/.test(hn.stroke), hn.stroke)
const hi = G.paths(Object.assign({ hx1: 180, hx2: 420, dx1: 100, dx2: 500, T: 20, d: 240 }, G.style("island", 7, 0)))
ok("Herdr island style scales shoulder past hostRadius and closes stepped fill at shoulder tops",
    G.style("island", 7, 0).s >= 7 && G.style("island", 0, 0).s === 0 && /180 .* Z$/.test(hi.fill) && !/ 18.5 /.test(hi.fill), hi.fill)
const po = readFileSync(root + "components/PopoutOutline.qml", "utf8")
ok("PopoutOutline inner line uses ContinuousCorner", /ContinuousCorner\.js/.test(po) && !/" A" \+ c/.test(po))

console.log(fails ? fails + " failed, " + pass + " passed" : "PASS " + pass + " continuous-corner checks")
process.exit(fails ? 1 : 0)
