#!/usr/bin/env node
// corner-shapes-check — components/CornerShapes.js: nothing overlaps, nothing leaves the piece, whatever sits in a corner.
import { readFileSync } from "node:fs"
import vm from "node:vm"
const src = readFileSync(new URL("../components/CornerShapes.js", import.meta.url), "utf8").replace(/^\.pragma.*$/m, "")
const S = vm.runInNewContext(src + "\n;({ kinds, layout, paths, place, kindOf, hubIndex, row, bloom, bands, CELL })", { Math, Object, Number, Array, String })
let bad = 0, n = 0
const ok = (c, what) => { n++; if (!c) { bad++; console.log("FAIL " + what) } }
const hubs = [{ w: 40, h: 40 }, { w: 60, h: 44 }, { w: 24, h: 24 }], tall = { w: 34, h: 92 }, one = { w: 32, h: 32 }
for (const kind of S.kinds) for (const hub of hubs) for (let e = 0; e <= 8; e++) for (const big of [-1, 0, 1, e - 1]) {
    if (big >= e || (e === 0 && big >= 0)) continue
    const cells = Array.from({ length: e }, (_, i) => i === big ? tall : one), s = S.layout(kind, cells, hub, 10), name = `${kind}, ${e} cells, tall ${big}, hub ${hub.w}`
    const B = cells.map((c, i) => ({ x: s.at[i].x, y: s.at[i].y, w: s.at[i].w || (c === one ? S.CELL : c.w), h: c === one ? S.CELL : c.h, cut: s.at[i].cut || 0 }))
    B.push({ x: s.hub.x, y: s.hub.y, w: hub.w, h: hub.h, cut: 0 })
    for (const [i, a] of B.entries()) {
        ok(a.x - a.w / 2 >= 3 && a.y - a.h / 2 >= 3 && a.x + a.w / 2 <= s.w && a.y + a.h / 2 <= s.h, `${name}: box ${i} stays inside`)
        const fx = a.x + a.w / 2, fy = a.y + a.h / 2
        if (kind === "wedge") ok(fx + fy - a.cut <= s.D + 0.01, `${name}: box ${i} stays inside the cut`)
        for (const b of B.slice(i + 1)) {
            const round = kind === "quarter" && a.h === S.CELL && b.h === S.CELL && a.w === S.CELL && b.w === S.CELL
            const clear = round ? Math.hypot(a.x - b.x, a.y - b.y) >= S.CELL : Math.abs(a.x - b.x) >= (a.w + b.w) / 2 - 0.5 || Math.abs(a.y - b.y) >= (a.h + b.h) / 2 - 0.5
            ok(clear, `${name}: boxes ${i} and ${B.indexOf(b)} overlap`)
        }
    }
    for (const c of ["tl", "tr", "bl", "br"]) { const p = S.paths(s, c, 3, 0); ok(/^M .* Z$/.test(p.plate) && !/NaN|undefined/.test(p.plate + p.edge), `${name}: outline ${c}`) }
    // opening into a panel: it starts as the piece and ends as the panel, every place in between is a number, the row overlaps nowhere
    const r = S.row(s, cells, hub), W = Math.max(340, r.w), H = r.h + 300, at = t => S.bloom(s, r, W, H, t), near = (a, b) => Math.abs(a - b) < 0.6
    const first = at(0), last = at(1)
    ok(near(first.hub.x, s.hub.x) && first.at.every((p, i) => near(p.x, s.at[i].x) && near(p.y, s.at[i].y)), `${name}: opens from where its modules are`)
    ok(near(last.box.w, W) && near(last.box.h, H), `${name}: ends as large as the panel`)
    const line = cells.map((c, i) => ({ x: r.at[i].x, w: c === one ? S.CELL : c.w })).concat([{ x: r.hub.x, w: hub.w }]).sort((a, b) => a.x - b.x)
    ok(line.every((p, i) => !i || p.x - p.w / 2 >= line[i - 1].x + line[i - 1].w / 2) && line[line.length - 1].x + line[line.length - 1].w / 2 <= (s.m || 0) + W, `${name}: the row overlaps nowhere`)
    for (const t of [0, 0.3, 0.7, 1, 1.04]) for (const c of ["tl", "br"]) { const p = S.paths(at(t), c, 3, 0); ok(/^M .* Z$/.test(p.plate) && !/NaN|undefined/.test(p.plate + p.edge), `${name}: open ${t}`) }
}
ok(S.kindOf("semicircle", true) === "quarter" && S.kindOf("chamfer", false) === "wedge" && S.kindOf("concave") === "bracket", "saved shapes of earlier versions")
ok(S.kindOf("auto", true) === "wedge" && S.kindOf("", false) === "quarter" && S.kindOf("island", true) === "island", "the automatic shape follows the bar")
ok(S.hubIndex(["launcher", "workspaces"]) === 1 && S.hubIndex(["net", "volume"]) === 0, "the hub is the module with a large face")
console.log(bad ? `${bad} of ${n} failed` : `corner-shapes-check: ${n} ok`)
process.exit(bad ? 1 : 0)
