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
    + "\n;Object.assign(TL, { parseClock, MAX_NOTES })", { TL, Date, Math, Number, String, Object, Array, isFinite, Infinity })
const N = {}
vm.runInNewContext(strip(readFileSync(root + "services/notes/NotesLogic.js", "utf8"))
    + "\n;Object.assign(N, { normalize, sortItems, withCap, openTodoCount, ofKind, onDay, itemDays, resolveDay, parseCapture, dueReminders, markFired, nextReminder, editorPatch, ribbonDays, msToMidnight, leaveAction, searchItems, matchScore, marginRows, weekDays, marginHeader, pruneToCap, commitList, applyPatch, keepFired, dayNotesFull, sidePlacement, todoRows })",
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

check("normalize-repairs-ids-never-drops", () => {
    const r = j(N.normalize([{ text: "no id", createdAt: 7 }, { id: "", text: "empty id" }, { id: "a", text: "first a" }, { id: "a", text: "second a" }, { id: 5, text: "number id" }]))
    assert.equal(r.length, 5, "every line with text is kept")
    assert.deepEqual(r.map(x => x.text), ["no id", "empty id", "first a", "second a", "number id"])
    assert.equal(r[2].id, "a")
    assert.equal(new Set(r.map(x => x.id)).size, 5, "ids are unique")
    assert.ok(r.every(x => typeof x.id === "string" && x.id !== ""))
    assert.deepEqual(r.map(x => x.id), j(N.normalize([{ text: "no id", createdAt: 7 }, { id: "", text: "empty id" }, { id: "a", text: "first a" }, { id: "a", text: "second a" }, { id: 5, text: "number id" }])).map(x => x.id), "repair is stable")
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

check("commit-over-cap-never-blocks-shrinking", () => {
    const over = []
    for (let i = 0; i < 501; i++) over.push(mk(i, i % 2 ? "todo" : "note"))
    const removed = N.commitList(over, over.slice(1), 500)
    assert.equal(removed.ok, true, "a remove over the cap is allowed")
    assert.equal(removed.items.length, 500)
    const ticked = over.map((x, i) => i === 3 ? { ...x, done: true } : x)
    assert.equal(N.commitList(over, ticked, 500).ok, true, "a tick over the cap is allowed")
    assert.equal(N.commitList(over, over.concat([mk(999, "scratch")]), 500).ok, false, "growing over the cap is refused")
    // pruneToCap: done scratch only, as many as there are
    const mixed = over.concat([mk(1000, "scratch", true)])
    assert.equal(N.pruneToCap(mixed, 500).length, 501)
    assert.ok(!N.pruneToCap(mixed, 500).some(x => x.id === "i1000"))
    assert.equal(N.pruneToCap(over, 500).length, 501, "never drops a to-do or note")
})

check("patch-tick-keeps-order", () => {
    const l = N.sortItems([{ ...mk(1, "todo"), updatedAt: 30 }, { ...mk(2, "todo"), updatedAt: 20 }, { ...mk(3, "todo"), updatedAt: 10 }])
    assert.deepEqual(ids(l), ["i1", "i2", "i3"])
    const tick = N.applyPatch(l[1], { done: true }, 999)
    assert.equal(tick.done, true)
    assert.equal(tick.updatedAt, 20, "a tick does not move the item")
    assert.deepEqual(ids(N.sortItems(l.map(x => x.id === "i2" ? tick : x))), ["i1", "i2", "i3"])
    assert.equal(N.applyPatch(l[2], { kind: "note" }, 999).updatedAt, 10, "a kind change keeps its place")
    assert.equal(N.applyPatch(l[2], { text: "edited" }, 999).updatedAt, 999, "a text edit moves it up")
    assert.equal(N.applyPatch(l[2], { text: l[2].text }, 999), null, "unchanged")
    assert.equal(N.applyPatch(l[2], { text: "  " }, 999), null, "emptied")
    assert.equal(N.applyPatch(null, { done: true }, 999), null)
})

check("keep-fired-and-day-notes-full", () => {
    const mine = [{ id: "a", remindAt: 5, fired: true }, { id: "b", remindAt: 6, fired: true }]
    const fresh = j(N.keepFired([{ id: "a", remindAt: 5, fired: false }, { id: "b", remindAt: 9, fired: false }, { id: "c", remindAt: 5 }], mine))
    assert.equal(fresh[0].fired, true, "already sent: stays fired")
    assert.equal(fresh[1].fired, false, "a new time re-arms")
    assert.ok(!fresh[2].fired)
    assert.equal(N.dayNotesFull(199), false)
    assert.equal(N.dayNotesFull(200), true)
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

const it = (id, o) => Object.assign({ id, kind: "scratch", text: id, body: "", done: false, pinned: false, day: "", remindAt: 0, updatedAt: 1, createdAt: 1 }, o)

check("search-ranking", () => {
    // prefix > word-start > inside a word; case-insensitive; body counts
    assert.deepEqual(ids(N.searchItems([it("p", { text: "xcallx" }), it("q", { text: "a call" }), it("r", { text: "Call mum" })], "CALL")), ["r", "q", "p"])
    assert.deepEqual(ids(N.searchItems([it("a", { text: "zz", body: "x\ncall me" }), it("b", { text: "zz", body: "recall" })], "call")), ["a", "b"])
})

check("search-accents-multiword", () => {
    // accents fold on both sides; a multi-word query scores word-start at any word boundary
    assert.deepEqual(ids(N.searchItems([it("c", { text: "café run" }), it("x", { text: "cake" })], "cafe")), ["c"])
    assert.deepEqual(ids(N.searchItems([it("e", { text: "cafe" })], "CAFÉ")), ["e"])
    assert.equal(N.matchScore(it("m", { text: "a call mum" }), "call m"), 2)
    assert.deepEqual(ids(N.searchItems([it("in", { text: "recall mum" }), it("ws", { text: "a call mum" })], "call m")), ["ws", "in"])
})

check("search-ties-pinned-done", () => {
    const items = [it("old", { text: "call", updatedAt: 1 }), it("new", { text: "call", updatedAt: 5 }), it("pin", { text: "call", pinned: true, updatedAt: 0 }), it("dn", { text: "call", done: true, pinned: true, updatedAt: 99 }), it("pre", { text: "xx", body: "zz" })]
    assert.deepEqual(ids(N.searchItems(items, "call")), ["pin", "new", "old", "dn"])
})

check("search-blank", () => {
    assert.deepEqual(j(N.searchItems([it("a")], "")), [])
    assert.deepEqual(j(N.searchItems([it("a")], "   ")), [])
    assert.deepEqual(j(N.searchItems(null, "a")), [])
    assert.deepEqual(j(N.searchItems([it("a")], "zzz")), [])
})

check("margin-rows", () => {
    const T = "2026-12-12"
    const items = [
        it("und", { kind: "todo", updatedAt: 5 }), it("und2", { kind: "todo", updatedAt: 9 }),
        it("today", { kind: "todo", day: T, remindAt: 2000 }), it("today0", { kind: "todo", day: T, remindAt: 1000 }),
        it("over", { kind: "todo", day: "2026-12-10" }), it("over2", { kind: "todo", day: "2026-12-01" }),
        it("fut", { kind: "todo", day: "2026-12-20" }), it("done", { kind: "todo", done: true, day: T }),
        it("n", { kind: "note" }),
        it("s1", { updatedAt: 10 }), it("s2", { updatedAt: 20 }), it("s3", { updatedAt: 30 }), it("s4", { updatedAt: 40 }),
        it("s5", { updatedAt: 50 }), it("sd", { updatedAt: 60, done: true })
    ]
    const r = j(N.marginRows(items, T))
    assert.deepEqual(r.todos.map(x => x.id), ["over2", "over", "today0", "today", "und2", "und", "fut"])
    assert.deepEqual(r.scratch.map(x => x.id), ["s5", "s4", "s3", "s2"])
    assert.deepEqual(j(N.marginRows(null, T)), { todos: [], scratch: [] })
})

check("week-days", () => {
    assert.deepEqual(j(N.weekDays("2026-12-29")), ["2026-12-29", "2026-12-30", "2026-12-31", "2027-01-01", "2027-01-02", "2027-01-03", "2027-01-04"])
    assert.equal(j(N.weekDays("2026-02-25"))[6], "2026-03-03")
})

check("margin-header", () => {
    assert.deepEqual(j(N.marginHeader("2026-12-12")), { day: "SAT 12", month: "DECEMBER", spoken: "Saturday 12 December" })
    assert.deepEqual(j(N.marginHeader("2027-01-04")), { day: "MON 4", month: "JANUARY", spoken: "Monday 4 January" })
})

// ── Notes Side: placement ──
const SCR = { x: 0, y: 0, w: 1920, h: 1080, top: 40 } // free area y 40..1080 (1040 high)
const OPT = { w: 340, gap: 8, minH: 320 }
const P = (win, scr = SCR) => j(N.sidePlacement(win, scr, OPT))

check("side-placement-right-of-window", () => {
    assert.deepEqual(P({ x: 100, y: 100, w: 800, h: 600 }), { x: 908, y: 100, w: 340, h: 600, side: "right" })
})

check("side-placement-left-when-no-room-right", () => {
    // right edge 1700 + 8 + 340 > 1920; left room 1000 - 348 >= 0
    assert.deepEqual(P({ x: 1000, y: 100, w: 700, h: 600 }), { x: 652, y: 100, w: 340, h: 600, side: "left" })
})

check("side-placement-inside-when-no-room-either-side", () => {
    // maximised-ish: no room on either side -> inside the window's right edge
    assert.deepEqual(P({ x: 0, y: 40, w: 1920, h: 1040 }), { x: 1580, y: 40, w: 340, h: 1040, side: "inside" })
    assert.deepEqual(P({ x: 100, y: 100, w: 1700, h: 500 }), { x: 1460, y: 100, w: 340, h: 500, side: "inside" })
})

check("side-placement-null-window-centres-on-right-edge", () => {
    const r = P(null)
    assert.equal(r.side, "right")
    assert.equal(r.x, 1920 - 340 - 8)
    assert.equal(r.w, 340)
    assert.ok(r.h >= 320 && r.h <= 1040)
    assert.equal(r.y, 40 + Math.round((1040 - r.h) / 2), "vertically centred in the free area")
})

check("side-placement-clamps-to-bar-and-screen", () => {
    assert.equal(P({ x: 100, y: 0, w: 500, h: 600 }).y, 40, "never under the bar")
    assert.equal(P({ x: 100, y: 900, w: 500, h: 600 }).y, 480, "pulled up to fit")
    const tall = P({ x: 100, y: 40, w: 500, h: 5000 })
    assert.equal(tall.h, 1040)
    assert.equal(tall.y, 40)
})

check("side-placement-min-height", () => {
    const r = P({ x: 100, y: 100, w: 500, h: 120 })
    assert.equal(r.h, 320)
    assert.equal(r.y, 100)
    assert.equal(P({ x: 100, y: 1000, w: 500, h: 50 }).y, 1080 - 320, "min-height panel still fits the screen")
})

check("side-placement-secondary-screen-offsets", () => {
    const s2 = { x: 1920, y: 0, w: 1280, h: 1024, top: 36 }
    assert.deepEqual(P({ x: 1950, y: 80, w: 500, h: 400 }, s2), { x: 2458, y: 80, w: 340, h: 400, side: "right" })
    const l = P({ x: 2700, y: 80, w: 500, h: 400 }, s2)
    assert.equal(l.side, "left")
    assert.equal(l.x, 2700 - 8 - 340)
    const ins = P({ x: 1920, y: 36, w: 1280, h: 988 }, s2)
    assert.equal(ins.side, "inside")
    assert.equal(ins.x, 3200 - 340)
})

// ── Notes Side: to-do rows ──
const todo = (id, createdAt, extra = {}) => Object.assign({ id, kind: "todo", text: id, done: false, createdAt, updatedAt: createdAt, doneAt: 0 }, extra)

check("todo-rows-open-newest-first-done-today", () => {
    const now = new Date(2026, 11, 13, 15, 0).getTime()
    const todayAm = new Date(2026, 11, 13, 9, 0).getTime()
    const yest = new Date(2026, 11, 12, 22, 0).getTime()
    const items = [
        todo("old", 100), todo("new", 300), todo("mid", 200),
        todo("d_today", 50, { done: true, doneAt: todayAm }), todo("d_later", 60, { done: true, doneAt: now - 1000 }),
        todo("d_yest", 70, { done: true, doneAt: yest }),
        todo("d_legacy_today", 80, { done: true, updatedAt: todayAm + 3600000 }),
        { id: "s1", kind: "scratch", text: "s", done: false, createdAt: 999, updatedAt: 999 },
        { id: "nt", kind: "note", text: "n", done: false, createdAt: 998, updatedAt: 998 }]
    const r = j(N.todoRows(items, now))
    assert.deepEqual(r.open.map(x => x.id), ["new", "mid", "old"])
    assert.deepEqual(r.doneToday.map(x => x.id), ["d_later", "d_legacy_today", "d_today"])
})

check("todo-rows-empty-and-garbage", () => {
    assert.deepEqual(j(N.todoRows(null, 5)), { open: [], doneToday: [] })
    assert.deepEqual(j(N.todoRows([], 5)), { open: [], doneToday: [] })
})

check("done-at-set-on-tick-cleared-on-untick", () => {
    const it = N.normalize([{ id: "a", kind: "todo", text: "x", createdAt: 1, updatedAt: 1 }])[0]
    assert.equal(it.doneAt, 0)
    const t = N.applyPatch(it, { done: true }, 5000)
    assert.equal(t.doneAt, 5000)
    assert.equal(t.updatedAt, 1, "a tick still keeps its place")
    assert.equal(N.applyPatch(t, { done: false }, 6000).doneAt, 0)
})

console.log("notes-check: " + passed + " passed")
