#!/usr/bin/env node
// song-widgets-check — the Your songs and Artist wiki widgets: what they read out of the history (services/week/SongRules.js),
// that nothing leaves them or covers another part at any size (services/widgets/{Songs,Wiki}Layout.js), and what
// tools/artist-info.py reads out of an article.
import assert from "node:assert/strict"
import { readFileSync } from "node:fs"
import { execFileSync } from "node:child_process"
import { fileURLToPath } from "node:url"
import vm from "node:vm"

const at = p => fileURLToPath(new URL("../" + p, import.meta.url)), read = p => readFileSync(at(p), "utf8")
const load = p => { const c = {}; vm.runInNewContext(read(p).replace(/^\.pragma library/m, ""), c); return c }
const S = load("services/week/SongRules.js"), L = load("services/widgets/SongsLayout.js"), W = load("services/widgets/WikiLayout.js")
const plain = v => JSON.parse(JSON.stringify(v))
let n = 0
const check = (name, fn) => { fn(); n++; console.log("ok   " + name) }
const day = (...s) => ({ g: [], m: [], s })
const TODAY = "2026-12-26", SAT = 5            // a Saturday
const days = {
    "2026-11-02": day(["Tail", "Paper Comets", 400, "Orbit", 2]),
    "2026-12-20": day(["Tail", "Paper Comets", 200, "", 1], ["Frost", "Low Orchard", 30, "Frost Dates", 0]),
    "2026-12-22": day(["Tail", "Paper Comets", 200, "", 1], ["New", "paper comets", 800, "Orbit", 4]),
    "2026-12-26": day(["Tail", "Paper Comets", 600, "", 3], ["Frost", "Low Orchard", 90, "Frost Dates", 0])
}
check("the most played songs of a span, and only the ones that were played", () => {
    const r = S.range(days, "w", TODAY, SAT); assert.deepEqual(plain(r), { a: "2026-12-21", b: TODAY, label: "this week" })
    const t = S.top(days, r.a, r.b)
    assert.deepEqual(plain(t.map(e => [e.title, e.plays])), [["New", 4], ["Tail", 4]]); assert.equal(S.sum(t), 8); assert.equal(S.fresh(days, t, r.a), 1)
    const all = S.range(days, "a", TODAY, SAT); assert.equal(all.label, "since 2 November"); assert.equal(S.top(days, all.a, all.b)[0].plays, 7); assert.equal(S.top(days, all.a, all.b)[0].album, "Orbit")
    assert.equal(S.range(days, "m", TODAY, SAT).a, "2026-11-29")
})
check("a Monday with nothing yet shows last week", () => {
    assert.deepEqual(plain(S.range(days, "w", "2026-12-28", 0)), { a: "2026-12-21", b: "2026-12-27", label: "last week" })
    assert.equal(S.range({}, "w", TODAY, SAT).label, "this week"); assert.equal(S.range({}, "a", TODAY, SAT).a, TODAY); assert.equal(S.has({}), false); assert.equal(S.has(days), true); assert.equal(S.last({}), null)
})
check("one song's own numbers", () => {
    const s = S.song(days, "Tail", "Paper Comets", TODAY, SAT)
    assert.equal(s.plays, 7); assert.equal(s.best, 3); assert.equal(s.first, "2026-11-02"); assert.deepEqual(plain(s.weeks), [0, 0, 2, 0, 0, 0, 0, 0, 1, 4])
    assert.equal(S.heard(days, s, TODAY, 189), "2 November"); assert.equal(S.heard(days, S.song(days, "?", "?", TODAY, SAT), TODAY, 189), "today")
    const old = { "2026-06-20": day(["Tail", "Paper Comets", 200, "", 1]), ...days }
    assert.equal(S.heard(old, S.song(old, "Tail", "Paper Comets", TODAY, SAT), TODAY, 189), "months ago")
    assert.equal(S.byArtist(days, "PAPER comets"), 11); assert.equal(S.last(days).title, "Frost"); assert.equal(S.date("2025-12-26", TODAY), "26 December 2025")
    for (let d = new Date(2026, 2, 1, 12), i = 0; i < 300; i++, d.setDate(d.getDate() + 1)) {        // over both clock changes
        const k = S._key(d), wd = (d.getDay() + 6) % 7
        assert.equal(S.song({ [k]: day(["a", "b", 9, "", 1]) }, "a", "b", k, wd).weeks[9], 1, k)
        assert.equal(S.song({ [S._shift(k, -wd - 1)]: day(["a", "b", 9, "", 1]) }, "a", "b", k, wd).weeks[8], 1, k); assert.equal(S.song({ [S._shift(k, -wd - 7)]: day(["a", "b", 9, "", 1]) }, "a", "b", k, wd).weeks[8], 1, k)
    }
})
const over = (a, b) => a.x < b.x + b.w && b.x < a.x + a.w && a.y < b.y + b.h && b.y < a.y + a.h
const apart = (parts, w, h, tag) => { for (const a of parts) { assert(a.x >= -1 && a.y >= -1 && a.x + a.w <= w + 1 && a.y + a.h <= h + 1.5, "outside " + JSON.stringify(a) + tag); for (const b of parts) if (a !== b) assert(!over({ ...a, w: a.w - 1, h: a.h - 1.5 }, b), "overlap " + JSON.stringify([a, b]) + tag) } }
check("your songs: nothing leaves the widget or covers another part, at every size", () => {
    for (const look of ["top", "song", "strip"]) for (let w = 236; w <= 1900; w += 52) for (let h = 76; h <= 1060; h += 24) for (const o of [{ meta: 12, songs: 1 }, { meta: 12, songs: 23 }, { meta: 16, songs: 9 }]) {
        const p = L.plan(look, w, h, o), tag = ` ${look} ${w}x${h} ${JSON.stringify(o)} ${JSON.stringify(p)}`, parts = []
        if (look !== "strip") {
            const words = p.title * 1.2 + (p.artist ? p.line : 0) + p.plays * (look === "top" ? 1.25 : 1.15) + (p.rings ? 18 : 0)
            assert(words <= p.cover.w + 2, "words " + words + tag); assert(p.cover.w >= 30, tag)
            parts.push({ x: 0, y: 0, w, h: 28 }, { ...p.cover, h: p.cover.w }, { x: p.x, y: p.cover.y, w: p.w, h: p.cover.w })
        }
        if (look === "top" && p.sub) parts.push({ x: 0, y: 28, w, h: p.line })
        if (p.rows) parts.push({ x: 0, y: p.rows.y, w, h: p.rows.n * p.rows.h })
        if (p.facts) parts.push({ x: 0, y: p.facts.y, w, h: p.facts.h })
        if (p.chart) parts.push(p.chart, { x: 0, y: h - p.line, w, h: p.line })
        if (p.items) parts.push({ x: 0, y: 0, w: p.w, h }, { x: p.items.x, y: 0, w: p.items.w * p.items.n, h })
        apart(parts, w, h, tag)
    }
    assert.equal(L.plan("top", 492, 428, { meta: 12, songs: 23 }).rows.n, 5); assert(L.plan("song", 492, 428, { meta: 12, songs: 0 }).chart)
})
check("rings stay in their row, in one measure, and a week with a play has one", () => {
    const r = L.lines([{ x: 100, y: 5, w: 130, n: 14, tone: 3 }, { x: 100, y: 50, w: 130, n: 7, tone: 3 }, { x: 100, y: 90, w: 130, n: 0, tone: 3 }])
    assert.equal(r.filter(p => p.y === 5).length, 7); assert.equal(r.filter(p => p.y === 50).length, 4); assert(r.every(p => p.x < 230)); assert.equal(r.filter(p => p.y === 90).length, 0)
    for (const [w, h] of [[236, 48], [500, 120], [1800, 700]]) for (const most of [1, 9, 60, 900]) {
        const b = { x: 3, y: 7, w, h }, k = L.weeks(b, [0, 1, most, 0, 0, 0, 0, 0, 0, most])
        assert(k.every(p => p.x - p.size / 2 >= 3 && p.x + p.size / 2 <= 3 + w && p.y - p.size / 2 >= 6 && p.y + p.size / 2 <= 7 + h + 0.1), `${w}x${h} ${most}`); assert(k.length <= 900); assert(k.some(p => p.tone === 4))
    }
})
check("artist wiki: nothing leaves the widget or covers another part, at every size", () => {
    for (const look of ["page", "short", "records"]) for (let w = 224; w <= 1900; w += 52) for (let h = 80; h <= 1060; h += 20) for (const meta of [12, 16]) {
        const p = W.plan(look, w, h, { meta }), tag = ` ${look} ${w}x${h} ${meta} ${JSON.stringify(p)}`, parts = [{ x: 0, y: 0, w: p.pic, h: p.pic }, { x: p.x, y: 0, w: p.w, h: p.pic }]
        assert(p.name * 1.1 + 4 <= p.pic, "name " + tag)
        if (p.body) { assert(p.body.h >= p.line * 2, tag); parts.push({ x: 0, y: p.tabs, w, h: p.line + 12 }, { x: 0, w, ...p.body }, { x: 0, y: p.foot, w, h: p.line }) }
        if (p.records) parts.push({ x: 0, w, y: p.records.y, h: p.records.h })
        apart(parts, w, h, tag)
    }
    assert(W.plan("page", 528, 512, { meta: 12 }).body); assert(W.plan("records", 528, 368, { meta: 12 }).records)
})
check("what is said about an artist", () => {
    assert.deepEqual(plain(W.facts({ type: "Group", from: "Porto, Portugal", begin: "2014-05", end: "", tags: ["a", "b", "c", "d"] })), ["Band from Porto, Portugal", "Since 2014", "a, b, c"])
    assert.deepEqual(plain(W.facts({ type: "Person", from: "", begin: "1950", end: "" })), ["Solo artist", "Born in 1950"]); assert.deepEqual(plain(W.facts({ type: "Orchestra", begin: "1900", end: "1950" })), ["Orchestra", "1900 to 1950"])
    assert.deepEqual(plain([{ begin: "2014" }, { begin: "2014", end: "2016", ended: true }, { begin: "", end: "2016", ended: true }, { begin: "", end: "", ended: true }, { begin: "", end: "" }].map(W.years)), ["since 2014", "2014 to 2016", "2016", "before", ""])
    const al = [{ title: "Loose Orbit" }, { title: "夜" }]
    assert.equal(W.record(al, "Loose Orbit (Deluxe Edition)"), 0); assert.equal(W.record(al, "夜"), 1); assert.equal(W.record(al, ""), -1); assert.equal(W.record(al, "x"), -1)
})
check("an article and a band entry are read", () => assert.match(execFileSync("python3", ["-I", at("tools/artist-info-check.py")], { encoding: "utf8" }), /OK/))
check("lookups are only made for what may be looked up", () => {
    assert.match(read("services/WeekService.qml"), /"week" \|\| w\.type === "songs"/)
    const songs = read("modules/widgets/SongsWidget.qml"), wiki = read("modules/widgets/WikiWidget.qml")
    assert.match(songs, /s\.album \? CoverService\.url/); assert.equal(songs.match(/CoverService/g).length, 1)
    assert.match(wiki, /!MprisService\.untagged && \(!MprisService\.browser \|\| /)
})
console.log(`song-widgets-check: ${n} ok`)
