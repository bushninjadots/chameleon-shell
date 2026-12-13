#!/usr/bin/env node
// keynav-check — validates components/InkMotion.js, components/KeyNav.js, and InkPointerReaction.qml hygiene.
import assert from "node:assert/strict"
import { readFileSync } from "node:fs"
import { join } from "node:path"
import { fileURLToPath } from "node:url"
import vm from "node:vm"

const root = fileURLToPath(new URL("..", import.meta.url))
const stripQs = s => s.replace(/^\.(pragma|import)\s+.*$/gm, "")
let pass = 0
function ok(name, cond) { assert.ok(cond, name); pass++ }

// 1. InkMotion
const IM = {}
vm.runInNewContext(
    stripQs(readFileSync(join(root, "components/InkMotion.js"), "utf8"))
    + "\n;Object.assign(IM, { OPEN_MS, CLOSE_MS, HOVER_MS, MORPH_MS, SCALE_CLOSED, clamp01, duration, scaleFor, translateY })",
    { IM, Math, Number, isFinite }
)
ok("InkMotion reducedMotion scaleFor is 1.0", IM.scaleFor(0.2, true) === 1.0)
ok("InkMotion normal scaleFor interpolates", Math.abs(IM.scaleFor(0, false) - IM.SCALE_CLOSED) < 1e-6 && IM.scaleFor(1, false) === 1.0)
ok("InkMotion reducedMotion translateY is 0", IM.translateY(0, 24, true) === 0)
ok("InkMotion normal translateY interpolates", IM.translateY(0, 20, false) === 20 && IM.translateY(1, 20, false) === 0)
ok("InkMotion duration routes through animMsFn", IM.duration(220, ms => 0) === 0 && IM.duration(220, ms => ms * 0.5) === 110)

// 2. KeyNav
const KN = {}
vm.runInNewContext(
    stripQs(readFileSync(join(root, "components/KeyNav.js"), "utf8"))
    + "\n;Object.assign(KN, { KEY_ESCAPE, KEY_TAB, KEY_BACKTAB, KEY_RETURN, KEY_UP, KEY_DOWN, KEY_SLASH, KEY_1, KEY_9, KEY_J, KEY_K, KEY_N, KEY_P, MOD_SHIFT, MOD_CTRL, MOD_ALT, nextIndex, action })",
    { KN, Math, Number, Boolean }
)
ok("KeyNav nextIndex wraps and clamps", KN.nextIndex(0, -1, 4, true) === 3 && KN.nextIndex(0, -1, 4, false) === 0 && KN.nextIndex(0, 1, 0, true) === -1)
ok("KeyNav Up/Down/Esc", KN.action(KN.KEY_UP, 0).kind === "move" && KN.action(KN.KEY_UP, 0).delta === -1 && KN.action(KN.KEY_DOWN, 0).delta === 1 && KN.action(KN.KEY_ESCAPE, 0).kind === "dismiss")
ok("KeyNav j/k act outside text input and stay inert inside", KN.action(KN.KEY_J, 0, { inTextInput: false }).kind === "move" && KN.action(KN.KEY_J, 0, { inTextInput: true }).kind === "none")
ok("KeyNav Ctrl+N/P act inside text input", KN.action(KN.KEY_N, KN.MOD_CTRL, { inTextInput: true }).delta === 1 && KN.action(KN.KEY_P, KN.MOD_CTRL, { inTextInput: true }).delta === -1)
ok("KeyNav / and Ctrl+K trigger search properly", KN.action(KN.KEY_SLASH, 0, { inTextInput: false }).kind === "search" && KN.action(KN.KEY_SLASH, 0, { inTextInput: true }).kind === "none" && KN.action(KN.KEY_K, KN.MOD_CTRL, { inTextInput: true }).kind === "search")
ok("KeyNav numbers 1..9 guarded in text input unless Alt", KN.action(KN.KEY_1, 0, { inTextInput: true }).kind === "none" && KN.action(KN.KEY_1, KN.MOD_ALT, { inTextInput: true }).index === 0 && KN.action(KN.KEY_9, 0, { inTextInput: false }).index === 8)
ok("KeyNav Ctrl+Tab / Backtab switch tabs", KN.action(KN.KEY_TAB, KN.MOD_CTRL).kind === "tab" && KN.action(KN.KEY_BACKTAB, KN.MOD_CTRL | KN.MOD_SHIFT).delta === -1)

// 3. Static hygiene on InkPointerReaction.qml
const ipr = readFileSync(join(root, "components/InkPointerReaction.qml"), "utf8")
ok("InkPointerReaction <= 250 lines", ipr.split("\n").length <= 250)
ok("InkPointerReaction zero hex colors", !/#[0-9A-Fa-f]{3,8}\b/.test(ipr))
ok("InkPointerReaction zero literal font sizes", !/font\.pixelSize\s*:\s*\d/.test(ipr))

console.log(`keynav-check: ${pass}/${pass} checks passed`)
