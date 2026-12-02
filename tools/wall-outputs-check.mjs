#!/usr/bin/env node
// wall-outputs-check — services/wallpaper/WallOutputs.js (chameleon-kmv). Run: node tools/wall-outputs-check.mjs
import assert from "node:assert/strict"
import { readFileSync } from "node:fs"
import vm from "node:vm"

const src = readFileSync(new URL("../services/wallpaper/WallOutputs.js", import.meta.url), "utf8").replace(/^\.pragma library\s*$/m, "")
const W = {}
vm.runInNewContext(src + "\n;W.newOutputs = newOutputs", { W })
const j = v => JSON.parse(JSON.stringify(v))
let n = 0
const eq = (a, b) => { assert.deepEqual(j(a), b); n++ }
eq(W.newOutputs(["eDP-1"], ["eDP-1"]), [])                          // nothing changed
eq(W.newOutputs(["eDP-1"], ["eDP-1", "HDMI-A-1"]), ["HDMI-A-1"])     // hotplug
eq(W.newOutputs(["eDP-1", "HDMI-A-1"], ["eDP-1"]), [])              // unplug: nothing to paint
eq(W.newOutputs(["eDP-1"], ["DP-2", "eDP-1", "DP-3"]), ["DP-2", "DP-3"])
eq(W.newOutputs([], ["eDP-1"]), ["eDP-1"])
eq(W.newOutputs(["a"], ["b", "b", "", null]), ["b"])                 // dedupe, drop empty
eq(W.newOutputs(undefined, undefined), [])
console.log("wall-outputs-check: " + n + " checks passed")
