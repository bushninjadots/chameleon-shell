#!/usr/bin/env node
// notes-check — services/notes/NotesLogic.js (kinds, cap, capture grammar, date words, reminders).
// Run: node tools/notes-check.mjs
import assert from "node:assert/strict"
import { readFileSync } from "node:fs"
import { fileURLToPath } from "node:url"
import vm from "node:vm"

const root = fileURLToPath(new URL("..", import.meta.url))
const strip = src => src.replace(/^\.(pragma|import)\b.*$/gm, "")
// NotesLogic imports TimeLogic as TL: load that first and inject it, the way QML would resolve the import
const TL = {}
vm.runInNewContext(strip(readFileSync(root + "services/time/TimeLogic.js", "utf8"))
    + "\n;Object.assign(TL, { parseClock })", { TL, Date, Math, Number, String, Object, Array, isFinite, Infinity })
const N = {}
vm.runInNewContext(strip(readFileSync(root + "services/notes/NotesLogic.js", "utf8"))
    + "\n;Object.assign(N, { normalize, sortItems, withCap, openTodoCount, ofKind, onDay, itemDays, resolveDay, parseCapture, dueReminders, markFired, nextReminder, editorPatch, ribbonDays, msToMidnight, leaveAction })",
    { N, TL, Date, Math, Number, String, Object, Array, isFinite, Infinity, RegExp })
const j = v => JSON.parse(JSON.stringify(v)) // also lifts values out of the vm realm for deepEqual
const ids = a => j(a).map(x => x.id)
let passed = 0
const check = (name, fn) => { fn(); passed++; console.log("PASS " + name) }

const FRI = new Date(2026, 11, 11, 10, 0).getTime() // Fri 2026-12-11 10:00 local

check("normalize-old-file", () => {
    const r = N.normalize([{ id: "n_1", text: "a", pinned: true, done: true, updatedAt: 5 }])
    assert.equal(r.length, 1)
    assert.equal(r[0].kind, "scratch")
    assert.equal(r[0].done, true)
    assert.equal(r[0].pinned, true)
    assert.equal(r[0].body, "")
    assert.equal(r[0].day, "")
    assert.equal(r[0].updatedAt, 5)
    assert.equal(r[0].remindAt, 0)
    assert.equal(r[0].fired, false)
})

check("normalize-garbage", () => {
    assert.deepEqual(j(N.normalize(null)), [])
    assert.deepEqual(j(N.normalize({})), [])
    const r = N.normalize([null, 3, { text: "" }, { id: "x", text: "ok", kind: "weird" }])
    assert.equal(r.length, 1)
    assert.equal(r[0].id, "x")
    assert.equal(r[0].kind, "scratch")
})

const mk = (i, kind, done) => ({ id: "i" + i, text: "t" + i, kind, done: !!done, updatedAt: i })

check("cap-prunes-done-scratch-first", () => {
    const items = []
    for (let i = 0; i < 500; i++) items.push(mk(i, i % 7 === 0 ? "todo" : i % 11 === 0 ? "note" : "scratch", [100, 200, 300].includes(i)))
    items.push(mk(900, "scratch", false))
    const r = N.withCap(items, 500)
    assert.equal(r.ok, true)
    assert.equal(r.items.length, 500)
    assert.ok(!r.items.some(x => x.id === "i100"), "oldest done scratch removed")
    assert.ok(r.items.some(x => x.id === "i200") && r.items.some(x => x.id === "i300"))
    assert.equal(r.items.filter(x => x.kind !== "scratch").length, items.filter(x => x.kind !== "scratch").length)
})

check("cap-refuses", () => {
    const items = []
    for (let i = 0; i < 501; i++) items.push(mk(i, i % 2 ? "todo" : "note", true))
    const r = N.withCap(items, 500)
    assert.equal(r.ok, false)
    assert.equal(r.items, items)
    assert.equal(N.withCap(items.slice(0, 500), 500).ok, true)
})

check("open-todo-count", () => {
    const l = [mk(1, "todo"), mk(2, "todo", true), mk(3, "scratch"), mk(4, "note"), mk(5, "todo")]
    assert.equal(N.openTodoCount(l), 2)
    assert.equal(N.openTodoCount([]), 0)
})

check("sort-kind-day", () => {
    const l = [{ ...mk(1, "scratch"), updatedAt: 1 }, { ...mk(2, "todo"), updatedAt: 9 }, { ...mk(3, "note"), pinned: true, updatedAt: 2, day: "2026-12-20" }]
    assert.deepEqual(ids(N.sortItems(l)), ["i3", "i2", "i1"])
    assert.deepEqual(ids(N.ofKind(l, "todo")), ["i2"])
    assert.deepEqual(ids(N.onDay(l, "2026-12-20")), ["i3"])
    assert.deepEqual(j(N.itemDays(l)), ["2026-12-20"])
})

check("resolve-day", () => {
    const d = t => N.resolveDay(t, FRI)
    assert.equal(d("fri"), "2026-12-11")
    assert.equal(d("friday"), "2026-12-11")
    assert.equal(d("mon"), "2026-12-14")
    assert.equal(d("13"), "2026-12-13")
    assert.equal(d("11"), "2026-12-11")
    assert.equal(d("10"), "2027-01-10")
    assert.equal(d("today"), "2026-12-11")
    assert.equal(d("tomorrow"), "2026-12-12")
    assert.equal(d("2026-12-20"), "2026-12-20")
    assert.equal(d("foo"), "")
    assert.equal(d("32"), "")
    assert.equal(d("2026-13-40"), "")
})

check("past-time-rolls", () => {
    let r = N.parseCapture("call @fri 09:00", "line", FRI)
    assert.equal(r.ok, true)
    assert.equal(r.day, "2026-12-18")
    assert.equal(r.text, "call")
    r = N.parseCapture("x @11 09:00", "line", FRI)
    assert.equal(r.day, "2027-01-11")
    r = N.parseCapture("call @fri 14:30", "todo", FRI)
    assert.equal(r.day, "2026-12-11")
    assert.equal(r.remindAt, new Date(2026, 11, 11, 14, 30).getTime())
    assert.equal(r.hint, "TODO \xb7 FRI 11 DEC 14:30")
    r = N.parseCapture("call @today 09:00", "line", FRI)
    assert.equal(r.ok, false)
    assert.equal(r.hint, "[!] TIME HAS PASSED")
})

check("parse-modes", () => {
    let r = N.parseCapture("buy milk", "line", FRI)
    assert.equal(r.ok, true); assert.equal(r.kind, "scratch"); assert.equal(r.text, "buy milk"); assert.equal(r.day, "")
    r = N.parseCapture("[] buy milk", "line", FRI)
    assert.equal(r.kind, "todo"); assert.equal(r.text, "buy milk")
    r = N.parseCapture("Trip plan @20", "note", FRI)
    assert.equal(r.kind, "note"); assert.equal(r.day, "2026-12-20"); assert.equal(r.text, "Trip plan")
    assert.equal(r.hint, "NOTE \xb7 SUN 20 DEC")
    r = N.parseCapture("buy milk", "todo", FRI)
    assert.equal(r.kind, "todo")
    r = N.parseCapture("", "line", FRI)
    assert.equal(r.ok, false)
    assert.equal(N.parseCapture("   ", "todo", FRI).ok, false)
    assert.equal(N.parseCapture("[] ", "line", FRI).ok, false)
    r = N.parseCapture("mail @bob about it", "line", FRI)
    assert.equal(r.ok, true); assert.equal(r.text, "mail @bob about it"); assert.equal(r.day, "")
    assert.equal(N.parseCapture("buy milk", "line", FRI).hint, "SCRATCH")
})

check("reminders", () => {
    const l = N.normalize([
        { id: "a", text: "a", remindAt: FRI - 1000 },
        { id: "b", text: "b", remindAt: FRI + 5000 },
        { id: "c", text: "c", remindAt: FRI + 1000 },
        { id: "d", text: "d", remindAt: FRI - 5000, fired: true },
        { id: "e", text: "e" }])
    assert.deepEqual(ids(N.dueReminders(l, FRI)), ["a"])
    const m = N.markFired(l, ["a"])
    assert.equal(m.find(x => x.id === "a").fired, true)
    assert.equal(l.find(x => x.id === "a").fired, false, "input untouched")
    assert.deepEqual(j(N.dueReminders(m, FRI)), [])
    assert.deepEqual(j(N.nextReminder(m, FRI)), { id: "c", at: FRI + 1000 })
    assert.equal(N.nextReminder([], FRI), null)
})

check("editor-patch", () => {
    assert.deepEqual(j(N.editorPatch("  Trip plan ", "pack\nbook")), { text: "Trip plan", body: "pack\nbook" })
    // an empty title takes the body's first non-empty line
    assert.deepEqual(j(N.editorPatch("   ", "\n  first line  \nsecond")), { text: "first line", body: "\n  first line  \nsecond" })
    assert.equal(N.editorPatch("", "  \n "), null, "nothing to keep: never written over an item")
    assert.equal(N.editorPatch(null, undefined), null)
})

check("ribbon-days", () => {
    const r = j(N.ribbonDays("2026-12-12", 0))
    assert.equal(r.length, 14)
    assert.equal(r[0], "2026-12-09"); assert.equal(r[3], "2026-12-12"); assert.equal(r[13], "2026-12-22")
    const n = j(N.ribbonDays("2026-12-30", 7))
    assert.equal(n[0], "2027-01-03"); assert.equal(n[13], "2027-01-16")
    assert.equal(j(N.ribbonDays("2026-03-02", -7))[0], "2026-02-20")
})

check("ms-to-midnight", () => {
    assert.equal(N.msToMidnight(new Date(2026, 11, 12, 23, 59, 0).getTime()), 60000)
    assert.equal(N.msToMidnight(new Date(2026, 11, 12, 0, 0, 0).getTime()), 86400000)
})

check("leave-action", () => {
    // a written (or unchanged) flush closes; "both empty" closes with the old text kept
    assert.equal(N.leaveAction("ok", true, false), "close")
    assert.equal(N.leaveAction("empty", false, false), "close")
    // a store refusal never closes on its own: Esc arms, a second Esc discards; Ctrl+Tab / a ribbon pick only stay
    assert.equal(N.leaveAction("refused", true, false), "stay")
    assert.equal(N.leaveAction("refused", true, true), "discard")
    assert.equal(N.leaveAction("refused", false, true), "stay")
})

console.log("notes-check: " + passed + " passed")
