#!/usr/bin/env node
import assert from "node:assert/strict"
import {readdirSync, readFileSync} from "node:fs"
import {runInNewContext} from "node:vm"
import { validatorSource } from "./validator-source.mjs"

const read = path => readFileSync(new URL("../" + path, import.meta.url), "utf8")
const load = path => runInNewContext((/StateValidator/.test(path) ? validatorSource() : read(path)).replace(/^\.pragma library/m, "") + "\nthis")
const logic = load("services/ArrivalLogic.js")
const validator = load("services/state/StateValidator.js")
for (const mode of ["ambient", "reactive", "conscious", "hybrid"])
    assert.equal(validator.checkValue("layout", "arrivalMode", mode), "")
assert.match(validator.checkValue("layout", "arrivalMode", "unknown"), /^ERR/)
for (const n of [0, 0.5, 1]) assert.equal(validator.checkValue("layout", "arrivalIntensity", n), "")
for (const n of [-1, 1.01, "0.5"]) assert.match(validator.checkValue("layout", "arrivalIntensity", n), /^ERR/)

const agents = ["working", "needs", "idle", "done"].map((state, i) => ({address: "t" + i, state}))
const team = logic.pack(agents)
assert.equal(team.bits, 1 + 3 * 4 + 2 * 64)
assert.equal(team.bits, logic.pack([...agents].reverse()).bits)
assert.equal(team.waiting, true)
assert.equal(team.working, true)
assert.equal(team.done.join(), "t3")
assert.equal(logic.pack(null).count, 0)
const many = Array.from({length: 10}, (_, i) => ({address: "t" + i, state: i === 9 ? "fault" : "working"}))
assert.equal(logic.pack(many).count, 8)
assert.equal(logic.pack(many).bits & 3, 3)

const state = {base: "spiral"}
for (const [changes, shape] of [
    [{}, "spiral"], [{hot:true}, "nebula"], [{music:true}, "vortex"],
    [{working:true}, "vortex"], [{conscious:true}, "logogram"], [{low:true}, "fracture"],
    [{event:"bloom"}, "bloom"], [{transfer:true}, "halo"], [{waiting:true}, "eclipse"],
    [{gaming:true}, "fracture"], [{focus:true}, "halo"]
]) {
    assert.equal(logic.shape(Object.assign(state, changes)), shape)
    assert.ok(validator.enums.inkGlyph.includes(shape))
}
for (const file of ["inkfx/InkOrb", "launcher/InkformCanvas", "overview/canvas/CanvasSearchInk", "bento/BentoOrbHero", "bento/BentoInkBackdrop"])
    assert.match(read("modules/" + file + ".qml"), /ArrivalRing \{/)
for (const file of readdirSync(new URL("../lock/", import.meta.url)).filter(f => f.endsWith(".qml")))
    assert.doesNotMatch(read("lock/" + file), /^import qs\./m, file)
for (const name of ["inkseal-clock.vert", "inkseal-ring.vert", "inkseal-cover.frag", "inkwell-dot.frag"])
    assert.deepEqual(readFileSync(new URL(`../lock/${name}.qsb`, import.meta.url)),
        readFileSync(new URL(`../components/shaders/${name}.qsb`, import.meta.url)), name)
console.log("PASS Arrival modes, intensity, agent sectors, event priority, shared surfaces and standalone lock")
