#!/usr/bin/env node
// front-page-check — the Front page widget: which stories stand on it and in which order (services/news/PageRules.js), that
// nothing leaves it or covers another part at any size (services/widgets/PaperLayout.js), and that Cham knows every kind of news.
import assert from "node:assert/strict"
import { existsSync, readFileSync } from "node:fs"
import vm from "node:vm"

const read = p => readFileSync(new URL("../" + p, import.meta.url), "utf8")
const load = p => { const c = {}; vm.runInNewContext(read(p).replace(/^\.(pragma|import).*$/mg, ""), c); return c }
const plain = o => JSON.parse(JSON.stringify(o))
const P = load("services/news/PageRules.js"), L = load("services/widgets/PaperLayout.js")
const it = (id, at, more) => ({ id, at, kind: "news", from: "s", title: "Title " + id, text: "Text " + id, ...more })

// what stands on the page
const ids = l => plain(l.map(i => i.id))
assert.deepEqual(ids(P.stories([it("a", 5), it("b", 9)], [it("f", 7, { kind: "fact", from: "", title: "Did you know?", text: "that ducks can sleep with one eye open?" })], null)), ["b", "f", "a"], "newest first")
assert.equal(P.headline({ kind: "fact", title: "Did you know?", text: "that ducks can sleep with one eye open?" }), "Ducks can sleep with one eye open")
assert.equal(P.headline(it("x", 1, { title: "gcc 17 is out" })), "gcc 17 is out", "a source's own title stays as it is")
assert.deepEqual(ids(P.stories([it("a", 5), it("b", 9)], [], { id: "updates", kind: "updates", title: "4 updates" })), ["b", "a", "updates"], "updates never lead over news")
assert.deepEqual(ids(P.stories([], [], { id: "updates", kind: "updates", title: "4 updates" })), ["updates"])
assert.deepEqual(ids(P.stories([it("a", 5), it("a", 5), it("c", 4, { title: "title A" }), it("d", 3, { title: "" })], [], null)), ["a"], "no story twice, none without words")
const loud = [1, 2, 3, 4, 5, 6].map(n => it("l" + n, 100 - n, { from: "loud" }))
assert.deepEqual(ids(P.stories([...loud, it("q", 1, { from: "quiet" })], [], null)), ["l1", "l2", "l3", "q", "l4", "l5", "l6"], "one source does not fill the page")
assert.equal(P.stories(Array.from({ length: 40 }, (_, n) => it("n" + n, n, { from: n })), [], null).length, P.MOST)

// the order: new on top, the rest stays; picked to the top; turned
assert.deepEqual(plain(P.merged([], [it("a"), it("b")])), ["a", "b"])
assert.deepEqual(plain(P.merged(["b", "a", "gone"], [it("a"), it("n"), it("b")])), ["n", "b", "a"])
assert.deepEqual(plain(P.lifted(["a", "b", "c"], "c")), ["c", "a", "b"]); assert.deepEqual(plain(P.lifted(["a", "b"], "z")), ["a", "b"])
assert.deepEqual(plain(P.turned(["a", "b", "c"])), ["b", "c", "a"]); assert.deepEqual(plain(P.turned([])), [])
assert.equal(P.ago(0, 9), ""); assert.equal(P.ago(100, 100), "1 min"); assert.equal(P.ago(0.1, 7200), "2 h"); assert.equal(P.ago(1, 3 * 86400), "3 d")

// Cham has a scene for every kind of news there is, and draws every scene
const kinds = [...read("services/news/NewsLines.js").matchAll(/kind: "(\w+)"/g), ...read("tools/news.py").matchAll(/"kind": "(\w+)"/g)].map(m => m[1])
const cham = read("modules/widgets/paper/PaperCham.qml"), photo = f => existsSync(new URL(`../modules/widgets/paper/cham/${f}.png`, import.meta.url))
for (const s of new Set(["paper", "sleep", ...Object.values(P.SCENES)])) assert.ok(photo(s) && photo(s + "-grey") && (["music", "sleep"].includes(s) || photo(s + "2")), "scene " + s)
assert.ok(!/NewsVoice|loud|mouth/.test(cham), "Cham does not speak along")
for (const k of ["youtube", "podcast", "social", "game", "project", "group", "fact", "music", "site", "updates"]) assert.ok(P.SCENES[k], k)
for (const k of kinds) assert.ok(P.SCENES[k] || ["news", "topic", "hello", "missed"].includes(k), "no scene for " + k)
assert.equal(P.scene(null), "sleep"); assert.equal(P.scene({ kind: "news" }), "paper")
assert.equal(P.mood(it("a")), P.mood(it("a")))

// the layout at every size and text size: inside the widget, nothing on top of another part
let n = 0
for (const style of ["page", "column", "strip"]) for (let w = 172; w <= 1180; w += 24) for (let h = 76; h <= 1060; h += 24) for (const meta of [9, 12, 16]) for (const rest of [0, 1, 3, 7]) {
    const t = L.type(style, w, h, { meta })
    for (const lines of [1, t.lines]) {
        const p = L.plan(style, w, h, { meta }, Math.ceil(t.big * 1.25 * lines), rest), parts = [p.mast, p.pic, p.cap, p.lead, ...p.rows, p.foot].filter(r => r && r.w > 0 && r.h > 0), at = JSON.stringify([style, w, h, meta, rest, lines, p])
        const tight = h < t.big * 1.25 * lines + p.line + 4         // smaller than its own headline: cut, not covered
        parts.forEach((r, i) => {
            assert.ok(Object.values(r).every(Number.isFinite), at)
            if (tight) return
            assert.ok(r.x >= -0.5 && r.y >= -0.5 && r.x + r.w <= w + 1.5 && r.y + r.h <= h + 1.5, "outside: " + at)
            for (const o of parts.slice(i + 1)) assert.ok(r.x + r.w <= o.x + 1 || o.x + o.w <= r.x + 1 || r.y + r.h <= o.y + 1 || o.y + o.h <= r.y + 1, "covered: " + JSON.stringify([r, o]) + at)
        })
        assert.ok(p.rows.length <= rest); n++
    }
}

// how it behaves
const voice = read("services/NewsVoice.qml"), widget = read("modules/widgets/PaperWidget.qml"), page = read("services/NewsPage.qml"), press = read("modules/widgets/paper/PressPicture.qml")
assert.match(voice, /on: taken && !onPage && /, "what is asked for on the page does not open at the bar too")
assert.match(voice, /shown: on \|\| pages > 0 && talking/, "and it still moves with the voice")
assert.match(page, /_wanted: shown && pictures \?/, "no picture is fetched without a page on screen, or when switched off")
assert.match(widget, /running: root\.visible && root\.motionOn && .*"stay".*!NewsVoice\.talking && !root\.still && .*hovered/, "it turns by itself only when nobody reads or listens")
assert.match(widget, /onDestruction: if \(_counted\) NewsVoice\.pages--/)
assert.match(press, /if \(motionOn && here\) sweep\.restart\(\); else press = 1/, "less motion: the picture is simply there")
for (const f of ["PaperWidget.qml", "paper/PaperStory.qml", "paper/PaperCaption.qml", "paper/PaperCham.qml", "paper/PressPicture.qml"]) {
    const s = read("modules/widgets/" + f)
    assert.ok(s.split("\n").length <= 250, f); assert.ok(!/#[0-9A-Fa-f]{6}\b/.test(s) && !/pixelSize\s*:\s*\d/.test(s), f)
}
console.log(`front-page-check passed (${n} layouts)`)
