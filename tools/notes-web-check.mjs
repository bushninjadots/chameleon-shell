#!/usr/bin/env node
// notes-web-check — services/notes/NotesWeb.js (places, joined notes, guesses) and NotesForce.js (where the graph's dots lie), loaded
// in node. Run: node tools/notes-web-check.mjs
import assert from "node:assert/strict"
import { readFileSync } from "node:fs"
import vm from "node:vm"

const dir = new URL("../services/", import.meta.url), cache = {}
function load(path) {                       // a .pragma library file with its .imports
    if (cache[path]) return cache[path]
    const src = readFileSync(new URL(path, dir), "utf8"), box = { console }
    const base = path.slice(0, path.lastIndexOf("/") + 1)
    for (const [, file, name] of src.matchAll(/^\.import "([^"]+)" as (\w+)/gm)) box[name] = load(new URL(file, "x:/" + base).pathname.slice(1))
    vm.runInNewContext(src.replace(/^\.(pragma|import).*$/gm, ""), box)
    return (cache[path] = box)
}
const W = load("notes/NotesWeb.js"), F = load("notes/NotesForce.js")
const plain = v => JSON.parse(JSON.stringify(v)), same = (a, b, m) => assert.deepEqual(plain(a), plain(b), m)
const note = (id, text, body = "", o = {}) => ({ id, text, body, kind: "note", done: false, ...o })

// ── the file ──
for (const bad of [null, [], "x", 3]) assert.equal(W.clean(bad), null, "not a vault: " + JSON.stringify(bad))
same(W.clean({}), W.empty(), "an empty one")
same(W.clean({ places: [{ id: "a", name: " Radio\n show " }, { id: "a", name: "Twice" }, { id: "b", name: "radio show" }, { id: "home", name: "X" }, { id: "c", name: "Misc" }, null, { id: "d" }],
    at: { n1: "a", n2: "home", n3: "gone", n4: 5 }, ties: [["n1", "n2"], ["n2", "n1"], ["n1", "n1"], ["n1"], "x"], no: 7 }),
    { version: 1, places: [{ id: "a", name: "Radio show" }], at: { n1: "a", n2: "home" }, ties: [["n1", "n2"]], no: [] }, "cleaned")
console.log("PASS the vault's file")

// ── places ──
let v = W.empty()
assert.equal(W.placeOf(v, "n1"), "misc")
v = W.addPlace(v, "Photo book", "p1").vault
assert.equal(W.addPlace(v, "photo BOOK", "p2").id, "p1", "the same name is the same place")
assert.equal(W.addPlace(v, "  ", "p2").id, ""); assert.equal(W.addPlace(v, "misc", "p2").id, "misc")
v = W.move(v, "n1", "p1"); assert.equal(W.placeOf(v, "n1"), "p1")
assert.equal(W.placeOf(W.move(v, "n1", "misc"), "n1"), "misc")
assert.equal(W.renamePlace(v, "p1", "Home"), null, "taken"); assert.equal(W.renamePlace(v, "p1", "Album").places[0].name, "Album")
same(W.dropPlace(v, "p1"), W.empty(), "its notes go to Misc")
same(W.places(v).map(p => p.id), ["home", "p1", "misc"])
same(W.tag(v, "buy a tripod #photo"), { text: "buy a tripod", place: "p1" })
same(W.tag(v, "#home water the fern friday 10:00"), { text: "water the fern friday 10:00", place: "home" })
same(W.tag(v, "#photo-book x"), { text: "x", place: "p1" })
for (const t of ["issue #12", "a #tag of nothing", "c#home", "# home", "#h"]) same(W.tag(v, t), { text: t, place: "" }, t)
console.log("PASS places")

// ── joined ──
const items = [note("a", "Flat papers", "see [[boiler pressure]] and [[Nobody]]"), note("b", "Boiler pressure", "back to [[Flat papers]], [[Boiler pressure]]"), note("c", "Coffee"), note("d", "Gone", "[[Coffee]]", { done: true })]
let j = W.join(W.empty(), "c", "a")
same(W.web(items, j).edges, [["c", "a"], ["a", "b"]], "ties and [[ ]] , each pair once, nothing done")
same(W.web(items, j).near.a, ["c", "b"])
j = W.cut(j, "a", "c"); same([j.ties, j.no], [[], [["a", "c"]]]); same(W.join(j, "a", "c").no, [], "joined again")
assert.equal(W.unlink("x [[Flat papers]] y [[flat papers]] [[Other]]", "Flat papers"), "x Flat papers y flat papers [[Other]]")
assert.equal(W.relink("x [[Flat papers]] [[Other]]", "flat papers", "Papers"), "x [[Papers]] [[Other]]")
assert.equal(W.typing("see [[fla", 9), "fla"); assert.equal(W.typing("see [[a]] b", 11), null); assert.equal(W.typing("see [[a\nb", 9), null)
same(W.links("a [[b]] [[c d]]"), [{ from: 2, to: 7, name: "b" }, { from: 8, to: 15, name: "c d" }])
console.log("PASS joined")

// ── guesses ──
const loose = [note("a", "Second screen", "see Turned screens swap sides"), note("b", "Turned screens swap sides"), note("c", "Lentils", "with lemon"), note("d", "Lemon cake"), note("e", "Plain", "about something"),
    note("f", "Tabs", "", { src: { app: "firefox", title: "Docs", addr: "0x1" } }), note("g", "Later", "", { src: { app: "firefox", title: "Docs", addr: "0x2" } })]
const g = W.guesses(loose, W.empty(), [])
same(g.map(x => [x[0], x[1], x[2]]).sort(), [["a", "b", "names"], ["c", "d", "word"], ["f", "g", "window"]].sort()); assert.equal(g.find(x => x[2] === "word")[3], "lemon")
assert.ok(!W.guesses(loose, W.cut(W.empty(), "b", "a"), []).some(x => W.pair(x[0], x[1]) === "a|b"), "cut: not offered again")
assert.ok(!W.guesses(loose, W.empty(), [["a", "b"]]).some(x => W.pair(x[0], x[1]) === "a|b"), "joined: no guess")
const many = Array.from({ length: 500 }, (_, i) => note("n" + i, "Note " + i, `word${"abcdefghij"[i % 10]}${"klmnopqrst"[(i / 10 | 0) % 10]}x something ${"uvwxy"[i % 5]}lantern`))
const t0 = performance.now(), full = W.web(many, W.empty()), ms = performance.now() - t0
const count = {}; full.guesses.forEach(x => { count[x[0]] = (count[x[0]] || 0) + 1; count[x[1]] = (count[x[1]] || 0) + 1 })
assert.ok(Math.max(0, ...Object.values(count)) <= 2, "at most two for a note"); assert.ok(ms < 400, "500 notes in " + ms.toFixed(0) + " ms")
console.log("PASS guesses")

// ── the dots ──
let vault = W.addPlace(W.empty(), "One", "p1").vault
const some = Array.from({ length: 40 }, (_, i) => note("n" + i, "N" + i)); some.forEach((n, i) => { if (i % 3) vault = W.move(vault, n.id, i % 3 === 1 ? "home" : "p1") })
for (let i = 3; i < 30; i += 3) vault = W.join(vault, "n0", "n" + i)
const web = W.web(some, vault), ground = F.anchors(W.places(vault), 420, 780)
const run = () => { const d = F.place({}, web.nodes, ground, web.near); return [d, F.settle(d, web, ground, 1)] }
const [dots, heat] = run()
assert.equal(heat, 0, "it comes to rest"); same(run()[0], dots, "the same notes lie the same way")
const all = Object.values(dots); assert.ok(all.every(d => Number.isFinite(d.x) && Number.isFinite(d.y)))
let near = Infinity; all.forEach((a, i) => all.slice(i + 1).forEach(b => near = Math.min(near, Math.hypot(a.x - b.x, a.y - b.y)))); assert.ok(near > 6, "no two on one spot: " + near)
for (const n of web.nodes) { const d = dots[n.id], own = Math.hypot(d.x - ground[n.place].x, d.y - ground[n.place].y); assert.ok(Object.keys(ground).every(p => p === n.place || Math.hypot(d.x - ground[p].x, d.y - ground[p].y) > own * 0.8), n.id + " is on its own ground") }
const cam = F.fit(F.box(dots, web.nodes.map(n => n.id)), 420, 780, 52, 1.9)
assert.ok(all.every(d => Math.abs((d.x - cam.x) * cam.k) < 210 && Math.abs((d.y - cam.y) * cam.k) < 390), "all in the frame")
assert.ok(F.settle(F.place({}, full.nodes, F.anchors(W.places(W.empty()), 420, 780), full.near), full, F.anchors(W.places(W.empty()), 420, 780), 1, 300000) > F.REST, "a very full one is not run to its end at once")
const placed = F.names([{ id: "a", x: 50, y: 50, r: 5, w: 80, h: 16, must: true }, { id: "b", x: 60, y: 54, r: 5, w: 80, h: 16 }, { id: "c", x: 58, y: 48, r: 5, w: 300, h: 16 }], [], 400, 400)
assert.ok(placed.a && placed.b && Math.abs(placed.a.y - placed.b.y) >= 14 || placed.a.x !== placed.b.x, "names don't cover each other")
assert.ok(F.reach(5, 3, { x: 0, y: 0 }, { x: 10, y: 0 }) === 3 && F.reach(13, 4, { x: 0, y: 0 }, { x: 10, y: 0 }) === 5)
console.log("PASS the dots")
