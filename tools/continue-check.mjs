#!/usr/bin/env node
// continue-check — the Continue playing widget: which game stands first and which beside it (services/games/LibraryRules.js),
// and that nothing overlaps or leaves the widget at any size (services/widgets/ContinueLayout.js).
import assert from "node:assert/strict"
import { readFileSync } from "node:fs"
import vm from "node:vm"

const load = p => { const c = {}; vm.runInNewContext(readFileSync(new URL("../" + p, import.meta.url), "utf8").replace(/^\.pragma library/m, ""), c); return c }
const R = load("services/games/LibraryRules.js"), C = load("services/widgets/ContinueLayout.js")
let n = 0
const check = (name, fn) => { fn(); n++; console.log("ok   " + name) }

const g = (id, last, more = {}) => ({ id, name: id, last, installed: true, progress: -1, ...more })
const games = [g("half", 90, { installed: false }), g("a", 80), g("b", 70), g("c", 60), g("new", 0), g("load", 0, { installed: false, progress: 0.4 })]
const ids = l => [...l].map(x => x.id).join()
check("the last game you can play stands first", () => assert.equal(R.lead(games, "", "").id, "a"))
check("a game that starts or runs comes before it", () => { assert.equal(R.lead(games, "", "c").id, "c"); assert.equal(R.lead(games, "b", "c").id, "b") })
check("a game that has left the list does not", () => assert.equal(R.lead(games, "gone", "gone").id, "a"))
check("nothing played yet: the first there is", () => { assert.equal(R.lead([g("x", 0), g("y", 0)], "", "").id, "x"); assert.equal(R.lead([], "", ""), null) })
check("beside it: recent, pinned or nothing", () => {
    assert.equal(ids(R.beside(games, "a", "recent", [])), "b,c,new,load")
    assert.equal(ids(R.beside(games, "a", "pinned", ["c", "a", "gone", "half", "b"])), "c,b")
    assert.equal(ids(R.beside(games, "a", "none", ["c"])), "")
})

const over = (a, b) => a.x < b.x + b.w && b.x < a.x + a.w && a.y < b.y + b.h && b.y < a.y + a.h
check("every layout holds at every size", () => {
    for (const look of ["cover", "picture", "strip"]) for (let W = 236; W <= 1900; W += 52) for (let H = 60; H <= 1060; H += 25) for (const [count, row] of [[0, false], [0, true], [3, true], [24, true]]) {
        const p = C.plan(look, W, H, count, row, 12), at = `${look} ${W}x${H} ${count}`
        const shelf = [...p.small, ...(p.all ? [p.all] : [])]
        assert.ok(p.small.length <= count && (row || !shelf.length), at)
        for (const r of [p.big, ...shelf]) assert.ok(r.w > 0 && r.h > 0 && r.x >= -1 && r.y >= -1 && r.x + r.w <= W + 1 && r.y + r.h <= H + 1, at + " outside " + JSON.stringify(r))
        shelf.forEach((r, i) => { if (look !== "picture") assert.ok(!over(r, p.big), at + " on the cover"); if (i) assert.ok(r.x >= shelf[i - 1].x + shelf[i - 1].w, at + " on its neighbour") })
        assert.ok(p.text.w > 0 && p.text.x + p.text.w <= W + 1, at + " words")
        if (shelf.length && look !== "cover") assert.ok(shelf[0].x >= p.text.x + (look === "strip" ? p.text.w + 10 + p.button.w : p.text.w), at + " shelf on the words")
        if (shelf.length && look === "cover") assert.ok(p.base <= shelf[0].y && p.top + p.text.px * 1.2 * p.text.lines + p.text.meta * 2.6 + 10 + p.button.h <= p.base + 8, at + " words on the shelf")
        const block = p.text.px * 1.15 * p.text.lines + p.text.meta * (p.text.second ? 2.6 : 1.3)
        assert.ok(block + (look !== "strip" && p.button.h ? p.button.h + 10 : 0) <= H + 2, at + " words too tall")
        if (p.text.wrap) assert.ok(p.text.px * 2.3 + p.text.meta * 1.3 <= H + 2, at + " wrapped name too tall")
        if (look === "picture") assert.ok(p.shade > 0 && p.shade * H <= p.base - p.text.px * 1.15 * p.text.lines - p.text.meta * (p.text.second ? 2.6 : 1.3) + 0.03 * H, at + " words above the shade")
        assert.ok(p.button.x + (p.button.w || 100) <= W + 1 && p.button.y + p.button.h <= H + 1, at + " button")
    }
})
check("the sizes it starts with show games beside the first", () => {
    assert.equal(C.plan("cover", 620, 268, 24, true, 12).small.length, 4)
    assert.ok(C.plan("picture", 620, 332, 24, true, 12).small.length >= 2 && C.plan("strip", 748, 92, 24, true, 12).small.length >= 3)
})
console.log(`continue-check: ${n} ok`)
