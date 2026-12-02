#!/usr/bin/env node
// netlist-sync-check — modules/connections/NetListSync.js: in-place Wi-Fi list edits (WS3 V7).
// Run: node tools/netlist-sync-check.mjs
import assert from "node:assert/strict"
import { readFileSync } from "node:fs"
import { fileURLToPath } from "node:url"
import vm from "node:vm"

const root = fileURLToPath(new URL("..", import.meta.url))
const S = {}
vm.runInNewContext(readFileSync(root + "modules/connections/NetListSync.js", "utf8").replace(/^\.pragma library\s*$/m, "")
    + "\n;Object.assign(S, { plan, apply })", { S })
const j = v => JSON.parse(JSON.stringify(v))
let passed = 0
const check = (name, fn) => { fn(); passed++; console.log("PASS " + name) }

check("identical-scan-is-a-no-op", () => {
    assert.deepEqual(j(S.plan(["a", "b", "c"], ["a", "b", "c"])), [])
})
check("signal-reorder-moves-only", () => {
    const ops = S.plan(["a", "b", "c", "d"], ["c", "a", "b", "d"])
    assert.ok(ops.every(o => o.op === "move"))
    assert.equal(ops.length, 1)
    assert.deepEqual(j(S.apply(["a", "b", "c", "d"], ops)), ["c", "a", "b", "d"])
})
check("join-leave-insert-remove", () => {
    const ops = S.plan(["a", "b", "c"], ["b", "x", "c", "y"])
    assert.deepEqual(j(S.apply(["a", "b", "c"], ops)), ["b", "x", "c", "y"])
    assert.equal(ops.filter(o => o.op === "remove").length, 1)
    assert.equal(ops.filter(o => o.op === "insert").length, 2)
})
check("empty-edges", () => {
    assert.deepEqual(j(S.apply([], S.plan([], ["a", "b"]))), ["a", "b"])
    assert.deepEqual(j(S.apply(["a", "b"], S.plan(["a", "b"], []))), [])
})
check("random-fuzz-500", () => {
    const pool = "abcdefghijklmnopqrstuvwxyz".split("")
    let seed = 7
    const rnd = () => (seed = (seed * 1103515245 + 12345) % 2147483648) / 2147483648
    const pick = () => { const s = pool.filter(() => rnd() < 0.5); for (let i = s.length - 1; i > 0; i--) { const k = Math.floor(rnd() * (i + 1)); [s[i], s[k]] = [s[k], s[i]] } return s }
    for (let t = 0; t < 500; t++) {
        const a = pick(), b = pick()
        const ops = S.plan(a, b)
        assert.deepEqual(j(S.apply(a, ops)), b)
        assert.ok(ops.length <= a.length + b.length)
    }
})
console.log(passed + " checks passed")
