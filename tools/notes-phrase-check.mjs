#!/usr/bin/env node
// notes-phrase-check — services/notes/NotesPhrase.js (days and times written in plain words) and NotesBoard.js (the rows of
// the page of notes), loaded in node. Run: node tools/notes-phrase-check.mjs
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
const P = load("notes/NotesPhrase.js"), B = load("notes/NotesBoard.js")
const now = new Date(2026, 11, 23, 12, 0).getTime()          // a Wednesday, noon
const day = d => "2026-12-" + d
const is = (line, text, kind, d = "", clock = "", repeat = "") => {
    const p = P.read(line, false, now)
    assert.deepEqual([p.text, p.kind, p.day, p.clock, p.repeat], [text, kind, d, clock, repeat], line)
}
is("ring the dentist friday 14:30", "ring the dentist", "todo", day(25), "14:30")
is("ring the dentist on friday at 14:30", "ring the dentist", "todo", day(25), "14:30")
is("ring the dentist @fri 14:30", "ring the dentist", "todo", day(25), "14:30")
is("call tomorrow", "call", "todo", day(24))
is("call 14:30", "call", "todo", day(23), "14:30")
is("call 9:15", "call", "todo", day(24), "9:15".padStart(5, "0"))
is("film tonight", "film", "todo", day(23), "20:00")
is("gym every monday 07:00", "gym", "todo", day(28), "07:00", "mon")
is("tea daily", "tea", "todo", day(23), "", "daily")
is("stand up every weekday 9:30", "stand up", "todo", day(24), "09:30", "weekdays")
is("report by friday", "report by friday", "todo", day(25))
is("plan for tomorrow", "plan for tomorrow", "todo", day(24))
for (const plain of ["the sun", "where the cat sat", "friday", "pay 14.30", "friday is quiet", "mail bob@fri", "x"]) is(plain, plain, "note")
is("[] milk", "milk", "todo")
assert.equal(P.read("milk", true, now).kind, "todo")
assert.equal(P.read("  ", false, now).ok, false)
assert.equal(P.read("call today 09:00", false, now).error, "TIME HAS PASSED")
assert.equal(P.when(day(25), "14:30", "", now), "Friday 25 December at 14:30")
assert.equal(P.when(day(28), "07:00", "mon", now), "Monday 28 December at 07:00, every Monday")
assert.equal(P.when(day(24), "", "daily", now), "tomorrow, every day")
assert.equal(P.onDay("pay rent", day(28), now), "pay rent @" + day(28))
assert.equal(P.onDay("pay rent 14:30", day(28), now), "pay rent @" + day(28) + " 14:30")
assert.equal(P.onDay("pay rent friday", day(28), now), "pay rent friday")
assert.equal(P.onDay("pay rent @fri", day(28), now), "pay rent @fri")
assert.equal(P.read(P.onDay("pay rent 14:30", day(28), now), false, now).day, day(28))
assert.equal(P.plain("[!] NOTES FILE UNREADABLE · NOT SAVING"), "[!] Notes file unreadable, not saving")
console.log("PASS plain words -> day, time, repeat")

const item = (id, o) => Object.assign({ id, text: id, kind: "todo", body: "", day: "", remindAt: 0, done: false, doneAt: 0, createdAt: 1 }, o)
const items = [item("late", { day: day(20) }), item("noon", { day: day(23), remindAt: now + 36e5 }), item("early", { day: day(23), remindAt: now + 6e5 }), item("far", { day: day(27) }),
    item("any", {}), item("gone", { done: true, doneAt: 5 }), item("tagged", { kind: "note", body: "\n one\ntwo", src: { app: "firefox", title: "t", addr: "0x1" } }), item("plain", { kind: "note" }), item("line", { kind: "scratch" })]
const keys = o => Array.from(B.rows(items, { tab: "all", query: "", day: day(23), now, ...o }), r => r.key).join(" ")
assert.equal(keys({}), "h:Late late h:Today early noon h:Later far h:Any time any h:Notes tagged plain h:Loose lines line")
assert.equal(keys({ win: { app: "firefox", title: "", addr: "0x9" } }).split(" h:Any time any ")[1], "h:With Firefox tagged h:Notes plain h:Loose lines line")
assert.match(keys({ tab: "todo" }), /h:Done gone$/)
const vault = { places: [{ id: "p1", name: "Radio" }], at: { tagged: "p1", early: "home" }, ties: [], no: [] }
assert.match(keys({ tab: "vault", vault, place: "p1" }), /^p:home h:Projects p:p1 tagged new p:misc$/)
assert.match(keys({ tab: "vault", vault, place: "misc" }), /p:misc plain line /, "what has no place is in Misc")
assert.equal(keys({ tab: "vault" }), "p:home h:Projects new p:misc", "no vault yet")
assert.equal(keys({ tab: "days", dated: [{ id: "t", text: "x", day: day(23), remindAt: 0, time: true, body: "" }] }), "h:Today early noon t")
assert.equal(keys({ query: "TWO" }), "h:1 found tagged")
const list = B.rows(items, { tab: "all", query: "", day: "", now })
assert.equal(list.find(r => r.key === "far").right, "Sunday")
assert.equal(list.find(r => r.key === "tagged").sub, "one")
assert.equal(B.step(list, "", 1), "late"); assert.equal(B.step(list, "late", 1), "early"); assert.equal(B.step(list, "early", -1), "late"); assert.equal(B.step(list, "late", -1), "")
console.log("PASS the page's rows")
