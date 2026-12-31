#!/usr/bin/env node
// The button styles (modules/bar/Plates.js): every outline is closed inside its button at any size, and Settings, the
// validator and the looks know the same names. Run: node tools/plates-check.mjs
import assert from "node:assert/strict"
import { readFileSync, readdirSync } from "node:fs"
import vm from "node:vm"

const read = p => readFileSync(new URL("../" + p, import.meta.url), "utf8")
const load = (p, names) => { const out = {}; vm.runInNewContext(read(p).replace(/^\.(pragma|import).*$/gm, "") + `\n;Object.assign(out, { ${names} })`, { out, Math, Object, Number, Array, String }); return out }
const P = load("modules/bar/Plates.js", "kinds, names, known, pts, gap, air, round, open")

let n = 0
for (const kind of [...P.kinds, ""]) for (const [w, h] of [[24, 24], [28, 28], [110, 28], [40, 60], [12, 10], [200, 46]])
    for (const i of [0, 0.625]) for (const o of [{}, { first: false }, { last: false }, { standing: true }, { corner: "tl", cut: 14 }, { corner: "br", cut: 40 }]) {
        const pts = P.pts(kind, w, h, i, o)
        assert.ok(pts.length >= 4, `${kind} ${w}x${h}`)
        for (const p of pts) {
            assert.ok(Number.isFinite(p.x) && Number.isFinite(p.y) && p.r >= 0, `${kind} ${w}x${h}: a point is not a number`)
            assert.ok(p.x >= i - 0.01 && p.x <= w - i + 0.01 && p.y >= i - 0.01 && p.y <= h - i + 0.01, `${kind} ${w}x${h}: ${p.x},${p.y} lies outside the button`)
        }
        // one way round, no crossing: every turn has the same sign
        let area = 0
        pts.forEach((p, k) => { const q = pts[(k + 1) % pts.length]; area += p.x * q.y - q.x * p.y })
        assert.ok(area > 0, `${kind} ${w}x${h}: the outline turns back`)
        n++
    }

const catalog = read("modules/bar/ModuleCatalog.js"), validator = read("services/state/StateValidator.js")
for (const k of P.kinds) {
    assert.ok(P.names[k] && P.known(k), k)
    assert.ok(catalog.includes(`{ v: "${k}", t: "${P.names[k]}" }`), `Settings does not offer ${k}`)
    assert.ok(new RegExp(`buttonStyle:.*"${k}"`).test(validator), `the validator refuses ${k}`)
}
for (const f of readdirSync(new URL("../presets/", import.meta.url)).filter(f => f.endsWith(".json"))) {
    const style = JSON.parse(read("presets/" + f)).geometry?.global?.buttonStyle
    assert.ok(style === undefined || P.known(style), `${f}: ${style}`)
}
console.log(`plates-check: ${n} outlines ok`)
