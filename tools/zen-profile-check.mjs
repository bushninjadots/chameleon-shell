import assert from "node:assert/strict"
import vm from "node:vm"
import {readFileSync} from "node:fs"
const ctx = vm.createContext({})
vm.runInContext(readFileSync(new URL("../services/ContextRules.js", import.meta.url), "utf8").replace(/^\.pragma library\s*$/m, ""), ctx)
for (const profile of ["gaming", "battery"]) {
    const fx = ctx.effects(profile)
    assert.equal(fx.pollScale, profile === "battery" ? 3 : 2)
    assert.equal(fx.lowMotion, true)
    assert.equal(fx.suspendInkBackdrop, true)
    assert.equal(fx.suspendHyprFx, true)
    assert.equal(fx.pointerInkOverride, "off")
}
for (const profile of ["off", "normal", "coding", "music"]) {
    assert.equal(ctx.effects(profile).pollScale, 1)
    assert.equal(ctx.effects(profile).lowMotion, false)
}
for (const profile of ["focus", "presentation"]) {
    assert.equal(ctx.effects(profile).pollScale, 1.5)
    assert.equal(ctx.effects(profile).lowMotion, false)
}
assert.equal(ctx.effects("presentation").hideAllToasts, true)
assert.equal(ctx.effects("gaming").suspendOverlays, true)
assert.equal(ctx.effects("focus").quietToasts, true)
assert.equal(ctx.effects("coding").elevateHerdr, true)
assert.equal(ctx.effects("music").expandMedia, true)
assert.equal(ctx.effects("focus", {focus: {inkGlyph: "custom"}}, true).inkGlyphOverride, "custom")
assert.equal(ctx.effects("focus", {}, false).inkGlyphOverride, "")
const inherited = Object.create({focus: {inkGlyph: "spiral", barQuiet: false}})
assert.equal(ctx.effects("focus", inherited).inkGlyphOverride, "eclipse")
assert.equal(ctx.effects("focus", inherited).barQuiet, true)
console.log("existing performance profiles: passed")
