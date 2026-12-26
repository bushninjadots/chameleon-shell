#!/usr/bin/env node
// week-check — the Your week widget: its history (services/week/WeekRules.js), and that its dots and words stay inside it and
// apart at any size (services/widgets/WeekLayout.js).
import assert from "node:assert/strict"
import { readFileSync } from "node:fs"
import vm from "node:vm"

const read = p => readFileSync(new URL("../" + p, import.meta.url), "utf8")
const load = p => { const c = {}; vm.runInNewContext(read(p).replace(/^\.pragma library/m, ""), c); return c }
const R = load("services/week/WeekRules.js"), L = load("services/widgets/WeekLayout.js")
const plain = v => JSON.parse(JSON.stringify(v))
let n = 0
const check = (name, fn) => { fn(); n++; console.log("ok   " + name) }
const at = (y, m, d, h = 15) => new Date(y, m - 1, d, h)
const sat = at(2026, 12, 26)

check("a week runs from Monday to Sunday, over a new year too", () => {
    assert.deepEqual(plain(R.keys(sat, 0)), ["2026-12-21", "2026-12-22", "2026-12-23", "2026-12-24", "2026-12-25", "2026-12-26", "2026-12-27"])
    assert.equal(R.keys(at(2027, 1, 3, 23), 0)[0], "2026-12-28"); assert.equal(R.keys(at(2026, 12, 27, 0), 0)[6], "2026-12-27")
    assert.equal(R.keys(at(2026, 10, 26), 1)[6], "2026-10-25")
})
check("time adds up per game and per artist", () => {
    let d = R.addGame({}, "2026-12-26", "steam:1", "Cinder Keep", 600)
    d = R.addGame(d, "2026-12-26", "steam:1", "", 300); d = R.addGame(d, "2026-12-25", "steam:2", "Saltglass", 700)
    d = R.addMusic(d, "2026-12-26", "Paper Comets", "file:///a.jpg", 60); d = R.addMusic(d, "2026-12-25", "paper comets", "", 60); d = R.addMusic(d, "2026-12-25", "__proto__", "", 30)
    const t = plain(R.total(d, R.keys(sat, 0)))
    assert.deepEqual(t.games, [{ id: "steam:1", name: "Cinder Keep", secs: 900 }, { id: "steam:2", name: "Saltglass", secs: 700 }])
    assert.equal(t.artists[0].secs, 120); assert.equal(t.artists[0].art, "file:///a.jpg"); assert.equal(t.artists[1].name, "__proto__")
    assert.equal(t.game, 1600); assert.equal(t.music, 150); assert.equal(R.peak(d, "g"), 900)
    d = R.addSong(R.addSong(R.addSong(d, "2026-12-26", "Tail", "Paper Comets", 30, "", 0), "2026-12-26", "Tail", "Paper Comets", 30, "Comets", 1), "2026-12-26", "Tail", "Low Orchard", 5, "", 0)
    assert.deepEqual(plain(d["2026-12-26"].s), [["Tail", "Paper Comets", 60, "Comets", 1], ["Tail", "Low Orchard", 5, "", 0]])
    let turn = null, plays = []
    for (const [id, secs] of [["a", 60], ["a", 45], ["a", 95], ["a", 100], ["b", 20], ["a", 20]]) { const p = R.playing(turn, id, secs, 200); turn = p.turn; plays.push(p.plays) }
    assert.deepEqual(plays, [0, 1, 0, 1, 0, 0])      // half of it, then on repeat half of the next round; a short listen is none
    assert.deepEqual(plain(R.parse(JSON.stringify({ days: d }))), plain(d))
})
check("a file that is no history is not taken for an empty one", () => {
    for (const bad of ["", "{", "[]", "null", '{"days":[]}', "3"]) assert.equal(R.parse(bad), null)
    assert.deepEqual(plain(R.parse('{"days":{"x":1,"2026-12-26":{"g":[["a","A",-5],["b","B",10],7],"m":"no"}}}')), { "2026-12-26": { g: [["b", "B", 10]], m: [], s: [] } })
})
check("half a year is kept, and one can look back as far as there is something", () => {
    const d = R.addGame(R.addGame({}, "2026-01-01", "a", "A", 60), "2026-12-07", "a", "A", 60)
    assert.deepEqual(Object.keys(R.prune(d, sat)), ["2026-12-07"]); assert.equal(R.weeksBack(R.prune(d, sat), sat), 2); assert.equal(R.weeksBack({}, sat), 0)
})
check("the words", () => {
    assert.deepEqual([0, 59, 60, 3600, 43800].map(R.time), ["0 min", "0 min", "1 min", "1 h", "12 h 10 min"])
    assert.deepEqual([0, 1, 2, 4].map(b => R.label(sat, b)), ["This week", "Last week", "7 to 13 December", "23 to 29 November"]); assert.equal(R.label(sat, 3), "30 November to 6 December")
    assert.equal(R.versus(7200, 3600, 0), "1 h more than last week"); assert.equal(R.versus(3600, 7200, 0), "2 h last week")
    assert.equal(R.versus(3600, 7200, 1), "1 h less than the week before"); assert.equal(R.versus(3600, 0, 0), ""); assert.equal(R.versus(60, 60, 0), "the same as last week")
})
check("a day's dots are the day's time, and a short day still has one", () => {
    assert.deepEqual(plain(L.share([3000, 1000, 1000], 10)), [5, 2, 1]); assert.deepEqual(plain(L.share([70, 100], 10)), [0, 1]); assert.deepEqual(plain(L.share([], 10)), []); assert.deepEqual(plain(L.share([20], 10)), [0])
})
const week = (g, m) => Array.from({ length: 7 }, (_, i) => ({ games: [{ rank: 0, secs: g * i / 6 * 0.7 }, { rank: 4, secs: g * i / 6 * 0.3 }], music: m * (6 - i) / 6 }))
check("dots stay inside, apart, and off the row of days", () => {
    for (const [W, H] of [[200, 90], [250, 150], [420, 300], [900, 500], [1300, 1000]]) for (const [g, m] of [[600, 0], [18000, 9000], [0, 30000], [86400, 86400]]) {
        const k = L.measure({ x: 10, y: 4, w: W, h: H }, g, m, 12), d = L.dots(k, week(g, m)), tag = `${W}x${H} ${g}/${m} unit ${k.unit} z ${k.z}`
        const seen = new Set()
        for (const p of d) {
            assert(p.x - p.size / 2 >= 10 + k.gutter - 1 && p.x + p.size / 2 <= 11 + W, tag); assert(p.y - p.size / 2 >= 2 && p.y + p.size / 2 <= 6 + H, tag + " y " + p.y)
            assert(p.y + p.size / 2 <= k.y0 + 0.01 || p.y - p.size / 2 >= k.y0 + k.axis - 0.01, tag)
            const s = p.x.toFixed(2) + " " + p.y.toFixed(2); assert(!seen.has(s), tag); seen.add(s)
        }
        assert(d.length <= 7 * 2 * 145)
        if (W >= 420 && g <= 18000 && m <= 9000) assert.equal(k.unit, 10, tag)
    }
})
check("nothing leaves the widget or covers another part, at every size", () => {
    const over = (a, b) => a.x < b.x + b.w && b.x < a.x + a.w && a.y < b.y + b.h && b.y < a.y + a.h
    for (const look of ["days", "cover", "strip"]) for (let W = 236; W <= 1900; W += 52) for (let H = 76; H <= 1060; H += 24) for (const o of [{ meta: 12, rows: 0, artists: 0 }, { meta: 12, rows: 4, artists: 3 }, { meta: 16, rows: 4, artists: 3, square: true }]) {
        const p = L.plan(look, W, H, o), tag = `${look} ${W}x${H} ${JSON.stringify(o)} ${JSON.stringify(p)}`
        const words = { x: p.text.x, y: p.text.y, w: p.text.w, h: p.head + p.num * 1.15 + (p.second ? p.meta * 1.35 * p.sub : 0) }
        const parts = [words, p.chart, p.picture, p.list && { ...p.list, h: p.list.n * p.list.row }, p.artists && { ...p.artists, h: p.artists.n * (p.artists.size + 8) - 8 + (p.artists.title ? p.meta * 1.35 + 4 : 0) }].filter(Boolean)
        for (const a of parts) { assert(a.x >= -1 && a.y >= -1 && a.x + a.w <= W + 1 && a.y + a.h <= H + 2, "outside " + JSON.stringify(a) + " " + tag); for (const b of parts) if (a !== b) assert(!over({ ...a, w: a.w - 1, h: a.h - 1.5 }, b), "overlap " + JSON.stringify([a, b]) + tag) }
        if (p.chart) assert(p.chart.w >= 90 && p.chart.h >= 70, "chart " + tag)
    }
})
check("it counts only with its widget on a display, and never writes over a file it could not read", () => {
    const s = read("services/WeekService.qml")
    assert.match(s, /gameId: on \? /); assert.match(s, /artist: on && /); assert.match(s, /if \(!loaded \|\| error\) return/); assert.match(s, /running: root\.counting/)
    assert.match(read("modules/EssentialsHost.qml"), /WeekService\.counting/)
})
console.log(`week-check: ${n} ok`)
