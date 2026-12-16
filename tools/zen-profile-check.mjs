import assert from "node:assert/strict"
import vm from "node:vm"
import {readFileSync} from "node:fs"
const ctx = vm.createContext({})
vm.runInContext(readFileSync(new URL("../services/ContextRules.js", import.meta.url), "utf8").replace(/^\.pragma library\s*$/m, ""), ctx)
for (const profile of ["gaming", "battery"]) {
    const fx = ctx.effects(profile)
    assert.equal(fx.pollScale, 2)
    assert.equal(fx.lowMotion, true)
    assert.equal(fx.suspendInkBackdrop, true)
    assert.equal(fx.suspendHyprFx, true)
    assert.equal(fx.pointerInkOverride, "off")
}
for (const profile of ["off", "normal", "coding", "music", "focus", "presentation"]) {
    assert.equal(ctx.effects(profile).pollScale, 1)
    assert.equal(ctx.effects(profile).lowMotion, false)
}
console.log("existing performance profiles: passed")
