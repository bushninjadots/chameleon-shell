#!/usr/bin/env node
// Chameleon · tools/chip-fit-check.mjs — modules/customizer/ChipFit.js: settings chips never get less room than they need.
import assert from "node:assert/strict"
import { readFileSync } from "node:fs"

const src = readFileSync(new URL("../modules/customizer/ChipFit.js", import.meta.url), "utf8").replace(/^\.pragma library$/m, "")
const fit = new Function(src + "; return fit")()

assert.deepEqual(fit([30, 40, 50], 200, 2), { columns: 3, cell: 65 }, "room to spare: one row of equal cells")
assert.deepEqual(fit([20, 20, 90], 140, 2), { columns: 3, cell: 0 }, "one row only at their own widths")
assert.deepEqual(fit([60, 60, 60, 60, 60, 60], 250, 2), { columns: 3, cell: 82 }, "3 + 3, not 4 + 2")
assert.equal(fit([300, 300], 200, 2).columns, 1, "never fewer than one column")
assert.deepEqual(fit([], 200, 2), { columns: 1, cell: 0 })
assert.deepEqual(fit([40, 40], 0, 2), { columns: 2, cell: 0 }, "before the first layout pass")

for (let avail = 120; avail <= 900; avail += 7)
    for (const w of [[52, 59, 86, 66, 73, 45], [109, 67, 67, 76, 50], [24, 40, 40], [72, 56, 64, 80, 72, 96, 80, 80, 112, 80, 72]]) {
        const r = fit(w, avail, 2)
        if (Math.max(...w) > avail) continue
        if (r.cell) assert.ok(r.cell >= Math.max(...w) && r.columns * (r.cell + 2) - 2 <= avail, `cells fit at ${avail}`)
        else assert.ok(r.columns === w.length && w.reduce((a, b) => a + b + 2, -2) <= avail, `row fits at ${avail}`)
    }
console.log("chip-fit-check passed")
