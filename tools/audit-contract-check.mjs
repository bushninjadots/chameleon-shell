#!/usr/bin/env node
import assert from "node:assert/strict"
import {readFileSync, readdirSync} from "node:fs"
import vm from "node:vm"
import { validatorSource } from "./validator-source.mjs"
const read = p => readFileSync(new URL("../" + p, import.meta.url), "utf8")
const load = (p, globals={}) => {
    const ctx = vm.createContext(globals)
    vm.runInContext((/StateValidator/.test(p) ? validatorSource() : read(p)).replace(/^\.(pragma|import).*$/gm, ""), ctx)
    return ctx
}
const V = load("services/state/StateValidator.js")
const H = load("services/state/StateHelpers.js")
const P = load("services/state/PresetApply.js", {H})
const defs = {layout:{contextProfile:"off",appImageAutoRegister:false},theme:{},geometry:{},hud:{},hypr:{}}
assert.equal(V.checkDocument("layout", {contextProfile:"battery"}, defs.layout), "")
for (const bad of [null, [], {contextProfile:"invented"}, {appImageAutoRegister:"false"}, JSON.parse('{"__proto__":{"bad":true}}'), {unknown:Infinity}, {unknown:"x".repeat(65537)}])
    assert.notEqual(V.checkDocument("layout", bad, defs.layout), "", JSON.stringify(bad)?.slice(0,100))
for (const file of readdirSync(new URL("../presets/", import.meta.url)).filter(s=>s.endsWith(".json"))) {
    const preset=JSON.parse(read("presets/"+file))
    for (const domain of Object.keys(defs)) if (preset[domain]!==undefined)
        assert.equal(V.checkDocument(domain,preset[domain],defs[domain]),"",file+":"+domain)
}
const O=load("services/hypr/HyprOptions.js")
assert.equal(O.validPath("__proto__:oops"),false)
assert.equal(O.validPath("general:border_size"),true)
assert.equal(O.canonicalPath("general:col.active_border"),"general:col:active_border")
assert.equal(O.validPath("general:col.active_border"),true)
assert.equal(O.legacyPath("general:col:active_border"),"general:col.active_border")
assert.equal(O.setNested({},"a:constructor:b",1),false)
assert.match(O.toLua({general:{border_size:2}}),/border_size = 2/)
assert.match(O.toLua({end:1}), /\["end"\] = 1/)
const S=load("modules/customizer/SettingsIndex.js", {Common: load("modules/customizer/SettingsCommon.js")})
assert.equal(S.search("x".repeat(5000)).length,0)
console.log("audit-contract-check: passed")
