#!/usr/bin/env node
// state-revert-check — cases for services/state/StateDiff.js revertChange (the SYS.CFG 10 s auto-revert).
// Run: node tools/state-revert-check.mjs   (exit 1 on any failure)
import { readFileSync } from "node:fs"
import { fileURLToPath } from "node:url"
import vm from "node:vm"

const src = readFileSync(fileURLToPath(new URL("../services/state/StateDiff.js", import.meta.url)), "utf8")
const R = {}
vm.runInNewContext(src.replace(/^\.pragma library\s*$/m, "") + "\n;Object.assign(R, { changedPaths, revertChange, count })", { R, JSON, Array, Object })

let fails = 0
const check = (name, ok, got) => { if (ok) console.log("ok   " + name); else { fails++; console.log("FAIL " + name + "  got: " + JSON.stringify(got)) } }
const copy = o => JSON.parse(JSON.stringify(o))
const eq = (a, b) => JSON.stringify(a) === JSON.stringify(b)

// a preset preview locks the palette; the user then turns wallpaper colours on before the countdown ends
const before = { source: "matugen", tokens: { a: "#111" }, motion: "m3" }
const after = { source: "static", lockPalette: true, restore: { source: "matugen" }, tokens: { a: "#f00" }, motion: "m3" }
let cur = { source: "matugen", tokens: { a: "#111" }, motion: "m3" }   // useSource("matugen") lifted the lock
let got = R.revertChange(copy(before), copy(after), copy(cur))
check("a palette switch made during the countdown survives the revert", eq(got, cur), got)

cur = copy(after)
got = R.revertChange(copy(before), copy(after), copy(cur))
check("untouched since the preview: everything goes back", eq(got, before), got)

cur = Object.assign(copy(after), { motion: "snappy" })
got = R.revertChange(copy(before), copy(after), copy(cur))
check("an unrelated edit is kept, the preview's values go back", eq(got, Object.assign(copy(before), { motion: "snappy" })), got)

const lb = { bars: { top: { left: ["clock"], shape: "cutout" } } }
const la = { bars: { top: { left: ["clock", "net"], shape: "islands" } } }
cur = { bars: { top: { left: ["clock", "net"], shape: "notch" } } }
got = R.revertChange(copy(lb), copy(la), copy(cur))
check("arrays are leaves; a re-edited key keeps the newer value", eq(got, { bars: { top: { left: ["clock"], shape: "notch" } } }), got)

check("no change, no paths", R.changedPaths({ a: 1 }, { a: 1 }).length === 0, R.changedPaths({ a: 1 }, { a: 1 }))
check("added and removed keys are paths", eq(R.changedPaths({ a: 1 }, { b: 2 }), [["a"], ["b"]]), R.changedPaths({ a: 1 }, { b: 2 }))

// two risky changes reverted newest first chain back to the first snapshot
const s0 = { x: 1, y: 1 }, s1 = { x: 2, y: 1 }, s2 = { x: 2, y: 3 }
cur = copy(s2)
cur = R.revertChange(copy(s1), copy(s2), cur)
cur = R.revertChange(copy(s0), copy(s1), cur)
check("stacked changes unwind to the first snapshot", eq(cur, s0), cur)

process.exit(fails ? 1 : 0)
