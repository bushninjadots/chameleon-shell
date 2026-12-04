#!/usr/bin/env node
import assert from "node:assert/strict"
import { readFileSync } from "node:fs"
import vm from "node:vm"

const source = readFileSync(new URL("../modules/wallpaper/WallpaperCarouselMotion.js", import.meta.url), "utf8")
const { wrap, visibleCards, edgeFade, projectedTarget } = vm.runInNewContext(
    source.replace(/^\.pragma library/m, "") + "\n;({ wrap, visibleCards, edgeFade, projectedTarget })")

assert.equal(wrap(0, 0), -1)
assert.equal(wrap(-1, 7), 6)
assert.equal(wrap(8, 7), 1)
assert.equal(visibleCards(0, 0, 7).length, 0)
assert.equal(visibleCards(0, 1, 7)[0].index, 0)
for (const count of [2, 4, 7, 23]) {
    const cards = visibleCards(-7.3, count, 7)
    assert.equal(cards.length, Math.min(count, 7))
    assert.equal(new Set(cards.map(card => card.index)).size, cards.length)
    assert(cards.some(card => card.index === wrap(-7, count)))
}
// Passing the half-step recycles only one physical delegate, including at a playlist wrap.
for (const position of [-1, 0, 6, 11]) {
    const before = visibleCards(position, 12, 7)
    const after = visibleCards(position + 1, 12, 7)
    assert.equal(before.filter((card, i) => card.offset !== after[i].offset).length, 1)
}
assert.equal(edgeFade(-3.5, 7), 0)
assert.equal(edgeFade(3.5, 7), 0)
assert.equal(edgeFade(0, 7), 1)
assert.equal(projectedTarget(1.2, 0), 1)
assert.equal(projectedTarget(1.2, 1000), 4)
assert.equal(projectedTarget(1.2, -1000), -2)
console.log("Wallpaper carousel selection and momentum checks passed")
