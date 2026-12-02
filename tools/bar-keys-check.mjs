#!/usr/bin/env node
// bar-keys-check — modules/bar/BarKeys.js (chameleon-89x F6 rotation). Run: node tools/bar-keys-check.mjs
import assert from "node:assert/strict"
import { readFileSync } from "node:fs"
import vm from "node:vm"

const src = readFileSync(new URL("../modules/bar/BarKeys.js", import.meta.url), "utf8").replace(/^\.pragma library\s*$/m, "")
const K = {}
vm.runInNewContext(src + "\n;Object.assign(K, { target, railActive, ring, step })", { K })
const j = v => JSON.parse(JSON.stringify(v))
let n = 0
const eq = (a, b) => { assert.deepEqual(j(a), b); n++ }
eq(K.target("eDP-1", "top"), "eDP-1")
eq(K.target("eDP-1", "left"), "eDP-1/left")
eq(K.railActive({ enabled: true, center: ["updates"] }), true)
eq(K.railActive({ enabled: true, top: [], center: [], bottom: [] }), false)     // empty rail: nothing to focus
eq(K.railActive({ enabled: false, center: ["shot"] }), false)
eq(K.railActive(undefined), false)
eq(K.ring("eDP-1", { bottom: true }), ["eDP-1", "eDP-1/bottom"])                // today's top <-> bottom
eq(K.ring("eDP-1", { right: true, bottom: true, left: true }), ["eDP-1", "eDP-1/right", "eDP-1/bottom", "eDP-1/left"])
eq(K.ring("DP-2", { left: true }), ["DP-2", "DP-2/left"])
const all = K.ring("eDP-1", { right: true, bottom: true, left: true })
eq(K.step("eDP-1", all, 1), "eDP-1/right")
eq(K.step("eDP-1/left", all, 1), "eDP-1")                                       // wraps clockwise
eq(K.step("eDP-1", all, -1), "eDP-1/left")                                      // Shift+F6 goes back
eq(K.step("eDP-1", ["eDP-1"], 1), "eDP-1")                                       // nowhere else: stay
eq(K.step("eDP-1/right", ["eDP-1", "eDP-1/bottom"], 1), "eDP-1")                // a rail that went away: restart
eq(K.step("", [], 1), "")
console.log("bar-keys-check: " + n + " checks passed")
