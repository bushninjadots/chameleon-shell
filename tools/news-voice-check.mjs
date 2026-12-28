#!/usr/bin/env node
// news-voice-check — the pop-up while a news voice talks: the loudness and word times that tools/news-say.py sends, what
// services/news/NewsWords.js makes of them, that every look in the settings exists, and that nothing moves unasked.
import assert from "node:assert/strict"
import { readFileSync } from "node:fs"
import vm from "node:vm"

const read = p => readFileSync(new URL("../" + p, import.meta.url), "utf8")
const load = p => { const c = { qsTr: s => s, LayoutNames: {} }; vm.runInNewContext(read(p).replace(/^\.(pragma|import).*$/mg, ""), c); return c }
const plain = o => JSON.parse(JSON.stringify(o))
const W = load("services/news/NewsWords.js"), L = load("services/news/NewsLines.js"), R = load("services/state/StateRules.js")

// a sentence: two moments, silent and then loud in every band
const s = W.sentence("SAY " + JSON.stringify({ n: 1, i: 0, secs: 0.4, b: "0".repeat(9) + "o".repeat(9).repeat(3), w: [[0, "libstdc"], [0.1, "plus"], [0.2, "plus,"], [0.3, "and"], [0.4, "so"], [0.5, "on"], [0.6, "for"], [0.7, "Hyperland."]], from: 0.5, to: 1 }))
assert.deepEqual(plain(s.words), [{ t: 0, w: "libstdc++," }, { t: 0.3, w: "etc." }, { t: 0.6, w: "for" }, { t: 0.7, w: "Hyprland." }], "written as it was, not as it sounds")
assert.equal(W.level(s.b, 0, 8), 0); assert.equal(W.level(s.b, 0.02, 8), 1); assert.ok(Math.abs(W.level(s.b, 0.01, 3) - 0.5) < 1e-6)
for (const t of [-1, 9, NaN]) assert.equal(W.level(s.b, t, 0), 0, "silent outside the sentence")
assert.equal(W.soft("", 1, 0), 0)
for (const l of ["NOW 1 2.0", "SAY", "SAY {", "SAY {}", "SAY 3", ""]) assert.equal(W.sentence(l), null, l)

// read along: no word is lost, no group is too long, a full stop ends one
const words = "The compiler packages are being replaced. You have to say yes to that when you update.".split(" ").map((w, i) => ({ t: i / 4, w }))
const gs = W.groups(words, 18)
assert.equal(gs.map(g => g.text).join(" "), words.map(w => w.w).join(" "))
assert.ok(gs.every(g => g.text.length <= 18)); assert.ok(gs.some(g => g.text.endsWith("replaced.")))
assert.equal(W.groupAt(gs, -1), 0); assert.equal(W.groupAt(gs, 99), gs.length - 1); assert.equal(W.groupAt([], 1), -1)
assert.equal(W.groups([{ t: 0, w: "x".repeat(60) }], 18).length, 1)

// the looks: the settings, the service and the card know the same
for (const k of W.LOOKS) assert.equal(R.newsError("news.look", k), "", k)
assert.match(R.newsError("news.look", "disco"), /^ERR/)
const card = read("modules/customizer/NewsCard.qml"), row = card.slice(card.indexOf('settingPath: "news.look"'))
assert.deepEqual([...row.slice(0, row.indexOf("current:")).matchAll(/\bv: "(\w+)"/g)].map(m => m[1]), plain(W.LOOKS))
assert.match(read("services/state/LayoutState.qml"), /news: \{ enabled: false, look: "edge",/)

// the voices: what they say, and who says it
assert.deepEqual(plain(L.VOICES.map(v => v.v)), ["max", "vera", "george", "isabella", "dad"])
assert.equal(L.human("It is new. It does not work and you will not like it"), "It's new. It doesn't work and you won't like it")
assert.equal(L.human('They said "it is not over".'), 'They said "it is not over".', "somebody's own words stay")
assert.equal(L.human("That is what it is."), "That's what it is.")
const sad = { kind: "news", source: "Site", title: "Three killed in crash", text: "" }, item = { kind: "news", source: "Site", title: "A thing", text: "" }
for (const v of L.VOICES) for (let n = 0; n < 20; n++) {
    assert.ok(!plain(L.REACTS[v.v]).some(r => L.line(sad, "host", n, v.v).includes(r)), "no wisecracks after bad news")
    assert.ok(L.line(sad, "plain", n, v.v) === "Site. Three killed in crash.")
}
assert.ok(new Set([...Array(12)].map((_, n) => L.line(item, "host", n, "dad"))).size > 5)

// quiet when it should be
const voice = read("services/NewsVoice.qml")
assert.match(voice, /running: root\.shown && !root\.still/); assert.match(voice, /still: Theme\.reducedMotion/)
assert.match(voice, /plain \|\| InkLevel\.off/, "no ink when ink is off")
assert.match(read("modules/news/NewsInk.qml"), /InkLevel\.share/)
assert.match(read("services/NewsService.qml"), /quiet: ms > 0 && NewsVoice\.taken/, "one pop-up for one story")
assert.match(read("services/NotificationService.qml"), /toastActive: !note\.quiet && /)
console.log("news-voice-check passed")
