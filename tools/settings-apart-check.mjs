#!/usr/bin/env node
// settings-apart-check — Settings, taken apart (modules/apart/ApartMath.js): every page of Settings lies on one of the seven
// layers, the sheets stay on the screen at every size, the thread of changes counts its steps right both ways, and what you carry lands where
// you let it go.
import assert from "node:assert/strict"
import { readFileSync } from "node:fs"
import vm from "node:vm"

const load = f => {
    const src = readFileSync(new URL(`../${f}`, import.meta.url), "utf8").replace(/^\.(pragma|import).*$/gm, "")
    const names = [...src.matchAll(/^(?:function|var|const) (\w+)/gm)].map(m => m[1])
    return vm.runInNewContext(`(function(){${src}\n;return {${names.join(",")}}})()`, {})
}
const A = load("modules/apart/ApartMath.js"), N = load("modules/customizer/SettingsNav.js")
let cases = 0
const it = (name, f) => { try { f(); cases++ } catch (e) { console.error(`FAIL ${name}: ${e.message}`); process.exitCode = 1 } }
const plain = v => JSON.parse(JSON.stringify(v))

it("every page of Settings lies on a layer, HOME on none", () => {
    const tabs = N.TABS.map(t => t.v)
    assert.ok(tabs.length >= 6)
    for (const tab of tabs) {
        if (tab === "home") { assert.equal(A.layerOf("home", ""), -1); continue }
        const pages = N.sectionsFor(tab)
        assert.ok(pages.length, tab)
        for (const s of pages) assert.ok(A.layerOf(tab, s.v) >= 0, `${tab}/${s.v} is on no layer`)
    }
    assert.equal(A.LAYERS[A.layerOf("desktop", "wallpaper")].v, "wall")
    assert.equal(A.LAYERS[A.layerOf("desktop", "widgets")].v, "widgets")
})
it("each layer opens a page that exists and lies on it", () => {
    A.LAYERS.forEach((l, i) => {
        const [tab, s] = l.open.split("/")
        assert.ok(N.sectionsFor(tab).some(x => x.v === s), `${l.open} is no page`)
        assert.equal(A.layerOf(tab, s), i, l.open)
    })
})
it("the stack stays on the screen, whatever is picked out", () => {
    for (const [w, h] of [[3840, 2160], [2560, 1440], [1920, 1080], [1366, 768], [1280, 800], [1080, 1920], [1024, 768], [800, 600]])
        for (const looks of [0, 120]) {
            const words = Math.min(640, Math.max(440, w * 0.27)), room = A.rooms(w, h, w, h, words, 260, looks)
            for (let hot = -1; hot < A.LAYERS.length; hot++) A.LAYERS.forEach((l, i) => {
                const m = A.matrix(A.pose("apart", i, -1, hot, room), w, h)
                for (const [x, y] of [[0, 0], [w, 0], [0, h], [w, h]]) {
                    const p = A.at(m, x, y)
                    assert.ok(p.x >= -1 && p.x <= w + 1 && p.y >= 48 && p.y <= h - 48, `${w}x${h} hot ${hot}: ${l.v} reaches ${Math.round(p.x)},${Math.round(p.y)}`)
                }
            })
            assert.ok(room.words.x >= 0 && room.words.x + room.words.w <= w && room.words.y >= 0 && room.words.y + room.words.h <= h, `${w}x${h}: the words leave the screen`)
        }
})
it("a letter, a digit or the slash starts a search; control keys do not", () => {
    for (const t of ["a", "Z", "7", "/", "é", "ж", "界"]) assert.ok(A.starts(t), t)
    for (const t of ["", " ", "\r", "\t", "\u001b", "\u007f", "ab"]) assert.ok(!A.starts(t), JSON.stringify(t))
})
it("a look you did not keep says so on the thread", () => {
    const put = (at, a, b) => ({ file: "geometry", at, changes: [..."abcdefgh"].map((k, i) => ({ path: ["bezel", k], old: i + a, now: i + b })) })
    const list = A.thread([put(1000, 0, 50), put(20000, 50, 0)], [], 24).list.map(k => k.label)
    assert.equal(list[1], "Back to before the look"); assert.notEqual(list[0], list[1])
    assert.notEqual(A.thread([put(1000, 0, 50), put(20000, 50, 90)], [], 24).list[1].label, "Back to before the look")
})
it("a clock hand never reads an hour as never, and one key press never shortens a longer time", () => {
    assert.equal(A.handAt(0), 0); assert.equal(A.handAt(900), 90)
    for (const s of [3600, 7200]) assert.ok(A.handAt(s) > 350 && A.handAt(s) < 360, String(s))
    assert.equal(A.minuteBy(300, 1), 360); assert.equal(A.minuteBy(60, -1), 0); assert.equal(A.minuteBy(0, -1), 0)
    assert.equal(A.minuteBy(3600, 1), 3600); assert.equal(A.minuteBy(7200, 1), 7200); assert.equal(A.minuteBy(7200, -1), 3540)
})
const edit = (path, old, now, at, file = "geometry") => ({ file, at, changes: [{ path: path.split("."), old, now }] })
const drag = [30, 31, 32, 33].map((v, i) => edit("bars.top.height", v, v + 1, 1000 + i * 300))
it("one pull of a slider is one knot, with its last value", () => {
    const t = A.thread([...drag, edit("global.cornerRadius", 8, 12, 9000)], [], 24)
    assert.equal(t.list.length, 2); assert.equal(t.now, 2)
    assert.equal(t.list[0].n, 4); assert.match(t.list[0].label, /^Bar: height, 34$/)
    assert.equal(t.list[1].label, "Shape: corner radius, 12")
})
it("going back and forward counts every step", () => {
    const t = A.thread(drag, [edit("b.c", 0, 1, 90000), edit("a.b", 0, 1, 50000)], 24)   // redo: the next one is last
    assert.deepEqual(plain([t.list.length, t.now]), [3, 1])
    assert.equal(A.steps(t, 0), -4); assert.equal(A.steps(t, 1), 0); assert.equal(A.steps(t, 3), 2)
})
it("what is written in one moment is one knot; many things at once are a whole look", () => {
    const many = f => ({ file: f, at: 5000, changes: Array.from({ length: 5 }, (_, i) => ({ path: ["k" + i], old: 0, now: 1 })) })
    const t = A.thread([many("theme"), many("geometry"), many("layout")], [], 24)
    assert.equal(t.list.length, 1); assert.equal(t.list[0].n, 3); assert.equal(t.list[0].label, "A whole look")
})
it("the lamp moves two numbers and is one knot; two switches in a row are two", () => {
    const lamp = [["side", 1000], ["drop", 1400], ["side", 1800]].map(([k, at], i) => edit(`shadows.${k}`, i, i + 1, at, "layout"))
    const t = A.thread(lamp, [], 24)
    assert.equal(t.list.length, 1); assert.equal(t.list[0].label, "Shadows: the lamp")
    const flips = [edit("launcherStyle", "inkform", "classic", 1000, "layout"), edit("launcherStyle", "classic", "inkform", 2000, "layout")]
    assert.equal(A.thread(flips, [], 24).list.length, 2)
    assert.equal(A.thread(flips, [], 24).list[0].label, "Launcher: style, classic")
})
it("a module lands where you let it go", () => {
    const S = ["left", "center", "right"], mids = { left: [20, 60, 100], center: [900], right: [1700, 1750] }, at = x => plain(A.slot(S, mids, x, 1800))
    assert.deepEqual(at(5), { section: "left", at: 0 }); assert.deepEqual(at(70), { section: "left", at: 2 }); assert.deepEqual(at(400), { section: "left", at: 3 })
    assert.deepEqual(at(880), { section: "center", at: 0 }); assert.deepEqual(at(950), { section: "center", at: 1 })
    assert.deepEqual(at(1300), { section: "right", at: 0 }); assert.deepEqual(at(1790), { section: "right", at: 2 })
    assert.deepEqual(plain(A.slot(S, { left: [20, 900], center: [], right: [] }, 800, 1800)), { section: "left", at: 1 })
    assert.deepEqual(plain(A.slot(S, {}, 900, 1800)), { section: "center", at: 0 })
})
it("a clock hand points at its minute", () => {
    assert.deepEqual([[0, -9], [9, 0], [0, 9], [-9, 0], [-0.1, -9]].map(([x, y]) => A.minuteAt(x, y)), [0, 15, 30, 45, 0])
})
it("a long history shows its newest knots", () => {
    const t = A.thread(Array.from({ length: 90 }, (_, i) => edit("k" + i, 0, 1, i * 10000)), [], 24)
    assert.equal(t.list.length, 24); assert.equal(t.now, 24); assert.match(t.list[23].label, /k89|k 89/)
})
it("windows never leave the room they are drawn in", () => {
    const room = { w: 1920, h: 1080, inner: 6, outer: 12, top: 40, bottom: 0, left: 0, right: 0, column: 0.5, main: 0.55 }
    for (const how of ["dwindle", "master"]) for (const side of ["left", "right", "top", "bottom", "center"]) for (let n = 1; n <= 6; n++) {
        const tiles = A.tiles(how, { ...room, side }, n)
        assert.equal(tiles.length, n, how)
        for (const r of tiles) assert.ok(r.x >= 11.9 && r.y >= 51.9 && r.x + r.w <= 1908.1 && r.y + r.h <= 1068.1, `${how} ${side} ${n}: ${JSON.stringify(r)}`)
        tiles.forEach((r, i) => tiles.slice(i + 1).forEach(q => assert.ok(r.x + r.w <= q.x + 0.1 || q.x + q.w <= r.x + 0.1 || r.y + r.h <= q.y + 0.1 || q.y + q.h <= r.y + 0.1, `${how} ${side} ${n}: windows overlap`)))
    }
    assert.equal(A.tiles("scrolling", room, 2)[0].x, 12 + 1896 / 4 + 6)
})
console.log(process.exitCode ? "settings-apart: FAILED" : `settings-apart: ${cases} cases passed`)
