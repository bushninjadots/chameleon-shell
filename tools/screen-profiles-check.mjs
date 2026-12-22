#!/usr/bin/env node
// screen-profiles-check — tests per-monitor BarGeometry overrides, StateValidator screenProfiles, and picker hygiene.
import assert from "node:assert/strict"
import { readFileSync } from "node:fs"
import { join } from "node:path"
import { fileURLToPath } from "node:url"
import vm from "node:vm"
import { validatorSource } from "./validator-source.mjs"

const root = fileURLToPath(new URL("..", import.meta.url))
const stripQs = s => s.replace(/^\.(pragma|import)\s+.*$/gm, "")
let pass = 0
function ok(name, cond, detail) { assert.ok(cond, name + (detail !== undefined ? " :: " + JSON.stringify(detail) : "")); pass++ }

const G = {}
vm.runInNewContext(stripQs(readFileSync(join(root, "components/Geometry.js"), "utf8")) + "\n;Object.assign(G, { path })", { G, Math, String, Number, Array, Object, isFinite })

const BG = {}
vm.runInNewContext(
    stripQs(readFileSync(join(root, "modules/bar/BarGeometry.js"), "utf8"))
    + "\n;Object.assign(BG, { effectiveProfile, metrics, sectionModules })",
    { BG, Geometry: G, Math, String, Number, Array, Object, Boolean }
)

const prof = BG.effectiveProfile({ "DP-1": { barShape: "notch", height: 34, gapsOut: 12, density: "full", left: ["workspaces"] } }, "DP-1", 2560, 1)
const m = BG.metrics({ enabled: true, shape: "islands", height: 30, gapsOut: 6, left: ["workspaces", "pinned"] }, false, prof, false)
ok("metrics honors per-monitor barShape/height/gapsOut/density", m.shape === "notch" && m.height === 34 && m.inset === 12 && m.density === "full")

const mOff = BG.metrics({ enabled: true, shape: "islands" }, false, { enabled: false }, false)
ok("metrics honors per-monitor enabled=false", mOff.active === false)

ok("sectionModules overrides when list present and falls back otherwise",
    BG.sectionModules({ left: ["a", "b"], right: ["c"] }, prof, "left").length === 1
    && BG.sectionModules({ left: ["a", "b"], right: ["c"] }, prof, "right")[0] === "c")

const SV = {}
vm.runInNewContext(stripQs(validatorSource()) + "\n;Object.assign(SV, { checkValue })",
    { SV, Math, String, Number, Array, Object, Boolean })
ok("StateValidator accepts screenProfiles overrides",
    !SV.checkValue("layout", "screenProfiles.DP-1", { barShape: "notch", density: "full", height: 34, gapsOut: 8, left: ["clock"] }))
ok("StateValidator rejects bad screenProfiles.DP-1.barShape",
    Boolean(SV.checkValue("layout", "screenProfiles.DP-1.barShape", "invalid")))

const pickerSrc = readFileSync(join(root, "modules/customizer/MonitorProfilePicker.qml"), "utf8")
const decalsSrc = readFileSync(join(root, "modules/customizer/BarDecalsTab.qml"), "utf8")
ok("MonitorProfilePicker & BarDecalsTab <= 350 lines", pickerSrc.split("\n").length <= 350 && decalsSrc.split("\n").length <= 350)
ok("MonitorProfilePicker zero hex & literal font sizes", !/#[0-9A-Fa-f]{3,8}\b/.test(pickerSrc) && !/font\.pixelSize\s*:\s*\d/.test(pickerSrc))

console.log(`screen-profiles-check: ${pass}/${pass} checks passed`)
