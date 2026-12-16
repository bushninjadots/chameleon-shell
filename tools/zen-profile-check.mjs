import assert from "node:assert/strict"
import vm from "node:vm"
import {readFileSync} from "node:fs"
const ctx = vm.createContext({})
vm.runInContext(readFileSync(new URL("../services/ContextRules.js", import.meta.url), "utf8").replace(/^\.pragma library\s*$/m, ""), ctx)
const zen = ctx.effects("zen")
assert.equal(zen.pollScale, 4)
assert.equal(zen.lowMotion, true)
assert.equal(zen.suspendInkBackdrop, true)
assert.equal(zen.suspendHyprFx, true)
assert.equal(zen.pointerInkOverride, "off")
assert.equal(zen.hideAllToasts, false)
assert.equal(zen.quietToasts, false)
assert.equal(ctx.effects("normal").pollScale, 1)
assert.equal(ctx.effects("normal").suspendHyprFx, false)
assert.equal(ctx.effects("battery").pollScale, 2)
assert.equal(ctx.effects("gaming").pollScale, 2)
console.log("zen-profile-check: passed")
