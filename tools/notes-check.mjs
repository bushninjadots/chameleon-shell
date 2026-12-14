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
// NotesLogic imports NotesRepeat as R the same way
const R = {}
vm.runInNewContext(strip(readFileSync(root + "services/notes/NotesRepeat.js", "utf8"))
    + "\n;Object.assign(R, { REPEATS, ADVANCE_MS, cleanRepeat, repeatToken, repeatLabel, firstOccurrence, nextOccurrence, advancePatch, staleAnswer, logAdvance, recentAdvance, undoPatch, dropAdvance })",
    { R, Date, Math, Number, String, Object, Array, isFinite, Infinity, RegExp })
// NotesLogic imports NotesPlacement as P (placement, ribbon, side rows) the same way
const PL = {}
vm.runInNewContext(strip(readFileSync(root + "services/notes/NotesPlacement.js", "utf8"))
    + "\n;Object.assign(P, { ribbonDays, msToMidnight, leaveAction, sidePlacement, sideColumn, capturePlacement, sideTargetRect, specialShown, padSeed, todoRows })",
    { P: PL, Date, Math, Number, String, Object, Array, isFinite, Infinity })
const N = {}
vm.runInNewContext(strip(readFileSync(root + "services/notes/NotesLogic.js", "utf8"))
    + "\n;Object.assign(N, { normalize, sortItems, withCap, openTodoCount, ofKind, onDay, itemDays, resolveDay, parseCapture, dueReminders, markFired, nextReminder, reminderTitle, donePatch, snoozePatch, reminderAnswer, draftText, SNOOZE_MS, editorPatch, ribbonDays, msToMidnight, leaveAction, pruneToCap, commitList, applyPatch, keepFired, dayNotesFull, sidePlacement, capturePlacement, sideTargetRect, padSeed, todoRows, cleanSrc, srcLabel, windowFirst })",
    { N, TL, R, P: PL, Date, Math, Number, String, Object, Array, isFinite, Infinity, RegExp })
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

check("reminder-actions", () => {
    const todo = N.normalize([{ id: "t", kind: "todo", text: "ring", remindAt: FRI - 1000, fired: true }])[0]
    assert.equal(N.SNOOZE_MS, 600000)
    assert.deepEqual(j(N.snoozePatch(todo, FRI)), { remindAt: FRI + 600000, fired: false })
    assert.deepEqual(j(N.donePatch(todo)), { done: true })
    assert.equal(N.donePatch(Object.assign({}, todo, { done: true })), null, "already done: nothing to patch")
    assert.equal(N.snoozePatch(null, FRI), null)
    // the patches go through applyPatch: a snooze re-arms (not fired, due 10 min on), a done tick sets doneAt
    const s = N.applyPatch(todo, N.snoozePatch(todo, FRI), FRI)
    assert.equal(s.fired, false); assert.equal(s.remindAt, FRI + 600000)
    assert.deepEqual(j(N.dueReminders([s], FRI)), []); assert.deepEqual(ids(N.dueReminders([s], FRI + 600000)), ["t"])
    const d = N.applyPatch(todo, N.donePatch(todo), FRI)
    assert.equal(d.done, true); assert.equal(d.doneAt, FRI)
    const note = N.normalize([{ id: "s", text: "a line", remindAt: FRI - 1 }])[0]
    assert.equal(N.applyPatch(note, N.donePatch(note), FRI).done, true, "a scratch line is marked done too")
    // what notify-send printed -> the action
    assert.equal(N.reminderAnswer("done\n"), "done")
    assert.equal(N.reminderAnswer(" snooze "), "snooze")
    for (const out of ["", "\n", "default", "0", "DONE", undefined, null]) assert.equal(N.reminderAnswer(out), "", JSON.stringify(out))
    // the toast summary: "Reminder", plus the window tag label when the item has one
    assert.equal(N.reminderTitle(todo, "Reminder"), "Reminder")
    const tagged = N.normalize([{ id: "g", kind: "todo", text: "x", src: { app: "Kitty", title: "build log", addr: "0xa" } }])[0]
    assert.equal(N.reminderTitle(tagged, "Reminder"), "Reminder \xb7 kitty \xb7 build log")
})

check("draft-text", () => {   // a parked editor draft whose note vanished -> one line for the new-note field
    assert.equal(N.draftText({ id: "x", title: "Trip", body: "pack light\nsecond line" }), "Trip pack light second line")
    assert.equal(N.draftText({ id: "x", title: "", body: "only body" }), "only body")
    assert.equal(N.draftText({ id: "x", title: "only title", body: "  " }), "only title")
    assert.equal(N.draftText(null), "")
    assert.equal(N.draftText({}), "")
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

check("side-placement-window-partly-off-screen-stays-on-screen", () => {
    // a window hanging off the left edge: the panel beside it is pulled back onto the screen
    assert.deepEqual(P({ x: -600, y: 100, w: 500, h: 600 }), { x: 0, y: 100, w: 340, h: 600, side: "right" })
    // a window past the right edge: the left-side panel is clamped inside the screen
    const l = P({ x: 2400, y: 100, w: 400, h: 600 })
    assert.equal(l.side, "left")
    assert.equal(l.x, 1920 - 340)
    const s2 = { x: 1920, y: 0, w: 1280, h: 1024, top: 36 }
    assert.equal(P({ x: 1300, y: 80, w: 500, h: 400 }, s2).x, 1920, "a window mostly on the next screen: panel on this one")
})

check("side-placement-free-height-below-min", () => {
    // a short screen: the free area (260) is under minH, the panel takes the free height and stays below the bar
    const short = { x: 0, y: 0, w: 1920, h: 300, top: 40 }
    assert.deepEqual(P({ x: 100, y: 60, w: 500, h: 600 }, short), { x: 608, y: 40, w: 340, h: 260, side: "right" })
    const none = P(null, short)
    assert.equal(none.h, 260)
    assert.equal(none.y, 40)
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

// ── Notes Side: the window-clipped capture box ──
const CP = (win, h = 120, scr = SCR) => j(N.capturePlacement(win, scr, { w: 340, h, gap: 8 }))

check("capture-placement-at-window-top-edge-same-side-rule", () => {
    assert.deepEqual(CP({ x: 100, y: 100, w: 800, h: 600 }), { x: 908, y: 100, w: 340, h: 120, side: "right" })
    assert.deepEqual(CP({ x: 1000, y: 100, w: 700, h: 600 }), { x: 652, y: 100, w: 340, h: 120, side: "left" })
    assert.deepEqual(CP({ x: 0, y: 40, w: 1920, h: 1040 }), { x: 1580, y: 40, w: 340, h: 120, side: "inside" })
    assert.deepEqual(CP({ x: -600, y: 100, w: 500, h: 600 }), { x: 0, y: 100, w: 340, h: 120, side: "right" })
})

check("capture-placement-clamps-to-bar-and-screen", () => {
    assert.equal(CP({ x: 100, y: 0, w: 500, h: 600 }).y, 40, "never under the bar")
    assert.equal(CP({ x: 100, y: 1050, w: 500, h: 600 }).y, 1080 - 120, "pulled up to fit")
    assert.equal(CP({ x: 100, y: 100, w: 500, h: 30 }).h, 120, "the box keeps its own height, not the window's")
    assert.equal(CP({ x: 100, y: 100, w: 500, h: 600 }, 5000).h, 1040, "never taller than the free area")
})

check("capture-placement-no-window-top-right-under-the-bar", () => {
    assert.deepEqual(CP(null), { x: 1920 - 340 - 8, y: 48, w: 340, h: 120, side: "right" })
    assert.deepEqual(CP(undefined, 100, { x: 1920, y: 0, w: 1280, h: 1024, top: 36 }), { x: 1920 + 1280 - 340 - 8, y: 44, w: 340, h: 100, side: "right" })
})

check("capture-placement-matches-the-side-panel-x", () => {
    for (const w of [{ x: 100, y: 100, w: 800, h: 600 }, { x: 1000, y: 100, w: 700, h: 600 }, { x: 0, y: 40, w: 1920, h: 1040 }, { x: 2400, y: 100, w: 400, h: 600 }]) {
        const a = CP(w), b = P(w)
        assert.equal(a.x, b.x); assert.equal(a.side, b.side)
    }
})

// ── Notes Side: the tracked window, or none (the panel falls back to the screen's right edge) ──
const CL = (extra = {}) => Object.assign({ address: "0xa", at: [1100, 140], size: [800, 600], mapped: true, hidden: false, monitor: 0, workspace: { id: 1, name: "1" } }, extra)
const CTX = (extra = {}) => Object.assign({ originX: 1000, originY: 40, screen: { x: 8, y: 0, w: 1904, h: 1040 }, monitorId: 0,
    active: { address: "0xa", workspace: { id: 1 } }, activeWs: { id: 1, monitorID: 0 } }, extra)

check("side-target-rect-in-frame-coordinates", () => {
    assert.deepEqual(j(N.sideTargetRect(CL(), CTX())), { x: 100, y: 100, w: 800, h: 600 })
    // focus moved to another window on the same workspace: still tracked
    assert.deepEqual(j(N.sideTargetRect(CL(), CTX({ active: { address: "0xb", workspace: { id: 1 } } }))), { x: 100, y: 100, w: 800, h: 600 })
    // no workspace info (older feeds): rect only
    assert.deepEqual(j(N.sideTargetRect(CL({ workspace: undefined }), CTX({ activeWs: null }))), { x: 100, y: 100, w: 800, h: 600 })
    // partly off the screen still counts
    assert.ok(N.sideTargetRect(CL({ at: [500, 140] }), CTX()))
})

check("side-target-lost", () => {
    assert.equal(N.sideTargetRect(null, CTX()), null, "closed: gone from the clients")
    assert.equal(N.sideTargetRect(CL({ hidden: true }), CTX()), null, "hidden")
    assert.equal(N.sideTargetRect(CL({ mapped: false }), CTX()), null, "unmapped")
    assert.equal(N.sideTargetRect(CL({ at: [3000, 140] }), CTX()), null, "moved off this screen (right)")
    assert.equal(N.sideTargetRect(CL({ at: [100, 140] }), CTX()), null, "moved off this screen (left)")
    assert.equal(N.sideTargetRect(CL({ at: [1100, 1200] }), CTX()), null, "moved off this screen (below)")
    // the workspace switched on this monitor: the window is not shown
    assert.equal(N.sideTargetRect(CL(), CTX({ activeWs: { id: 2, monitorID: 0 }, active: { address: "0xc", workspace: { id: 2 } } })), null)
    // the active workspace reported is another monitor's (focus went there): this one still shows the window
    assert.ok(N.sideTargetRect(CL(), CTX({ activeWs: { id: 5, monitorID: 1 }, active: { address: "0xz", workspace: { id: 5 } } })))
    // a special-workspace drop-down: shown while it holds focus, lost once it is toggled away
    const drop = CL({ workspace: { id: -98, name: "special:term" } })
    assert.ok(N.sideTargetRect(drop, CTX({ active: { address: "0xa", workspace: { id: -98 } } })))
    assert.equal(N.sideTargetRect(drop, CTX({ active: { address: "0xb", workspace: { id: 1 } } })), null)
    assert.equal(N.sideTargetRect(drop, CTX({ active: null })), null)
})

check("side-target-special-workspace-from-monitors", () => {
    const drop = CL({ workspace: { id: -98, name: "special:term" } })
    const MON = sid => [{ id: 0, specialWorkspace: { id: sid, name: sid ? "special:term" : "" } }, { id: 1, specialWorkspace: { id: 0, name: "" } }]
    // shown on its monitor while a regular window holds focus: still shown
    assert.ok(N.sideTargetRect(drop, CTX({ active: { address: "0xb", workspace: { id: 1 } }, monitors: MON(-98) })))
    assert.ok(N.sideTargetRect(drop, CTX({ active: null, monitors: MON(-98) })))
    // toggled away: lost, even while a stale active window still points at it
    assert.equal(N.sideTargetRect(drop, CTX({ active: { address: "0xa", workspace: { id: -98 } }, monitors: MON(0) })), null)
    // another drop-down shown on its monitor
    assert.equal(N.sideTargetRect(drop, CTX({ monitors: MON(-97) })), null)
    // shown on another monitor, not the window's
    assert.equal(N.sideTargetRect(drop, CTX({ monitors: [{ id: 0, specialWorkspace: { id: 0 } }, { id: 1, specialWorkspace: { id: -98 } }] })), null)
    // feeds whose specialWorkspace has no id (an empty one is { address: "", type: "", name: "" }): by name
    assert.ok(N.sideTargetRect(drop, CTX({ active: null, monitors: [{ id: 0, specialWorkspace: { address: "0x1", type: "special", name: "special:term" } }] })))
    assert.equal(N.sideTargetRect(drop, CTX({ monitors: [{ id: 0, specialWorkspace: { address: "", type: "", name: "" } }] })), null)
    // an empty monitor list (older feeds): the focus rule
    assert.ok(N.sideTargetRect(drop, CTX({ active: { address: "0xa", workspace: { id: -98 } }, monitors: [] })))
})

// ── Notes Side: the one-time pad seed from scratch notes ──
check("pad-seed-scratch-oldest-first-newest-last", () => {
    const items = [
        { id: "c", kind: "scratch", text: "third", createdAt: 30, updatedAt: 31 },
        { id: "t", kind: "todo", text: "a to-do", createdAt: 15, updatedAt: 15 },
        { id: "a", kind: "scratch", text: "first", createdAt: 10, updatedAt: 50 },
        { id: "n", kind: "note", text: "a note", body: "x", createdAt: 5, updatedAt: 5 },
        { id: "b", kind: "scratch", text: "second", done: true, createdAt: 20, updatedAt: 20 },
        { id: "d", kind: "scratch", text: "legacy", updatedAt: 25 }]
    assert.equal(N.padSeed(items), "first\nsecond\nlegacy\nthird")
    assert.equal(N.padSeed([]), "")
    assert.equal(N.padSeed(null), "")
    assert.equal(N.padSeed([{ id: "t", kind: "todo", text: "x", createdAt: 1 }]), "")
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

check("clean-src-from-a-hypr-client", () => {
    assert.deepEqual(j(N.cleanSrc({ address: "0xabc", class: "kitty", title: "vim notes.md" })), { app: "kitty", title: "vim notes.md", addr: "0xabc" })
    assert.equal(N.cleanSrc({ address: "0xabc", initialClass: "foot", title: "t" }).app, "foot", "falls back to initialClass")
    const long = N.cleanSrc({ address: "0x1", class: "a".repeat(100), title: "t".repeat(300) })
    assert.equal(long.app.length, 64)
    assert.equal(long.title.length, 200)
    assert.equal(N.cleanSrc(null), null)
    assert.equal(N.cleanSrc({ class: "kitty", title: "x" }), null, "no address: nothing to focus")
    assert.equal(N.cleanSrc({ address: "0x1", class: "", title: "" }), null, "no app and no title")
    assert.equal(N.cleanSrc({ address: 5, class: "k", title: "x" }), null)
})

check("src-label", () => {
    assert.equal(N.srcLabel(null), "")
    assert.equal(N.srcLabel(undefined), "")
    assert.equal(N.srcLabel({ app: "Kitty", title: "vim", addr: "0x1" }), "kitty \xb7 vim")
    assert.equal(N.srcLabel({ app: "firefox", title: "Docs \u{2014} Firefox", addr: "0x1" }), "firefox \xb7 Docs", "em-dash app suffix stripped")
    assert.equal(N.srcLabel({ app: "firefox", title: "Docs - Firefox", addr: "0x1" }), "firefox \xb7 Docs", "hyphen app suffix stripped")
    const l = N.srcLabel({ app: "kitty", title: "x".repeat(60), addr: "0x1" })
    assert.equal(l, "kitty \xb7 " + "x".repeat(28) + "\u{2026}")
    assert.equal(N.srcLabel({ app: "kitty", title: "x".repeat(28), addr: "0x1" }), "kitty \xb7 " + "x".repeat(28), "exactly 28 stays")
    assert.equal(N.srcLabel({ app: "Kitty", title: "", addr: "0x1" }), "kitty")
    // cut by code points: an emoji is never split
    const e = "\u{1F600}"
    assert.equal(N.srcLabel({ app: "kitty", title: "x".repeat(27) + e, addr: "0x1" }), "kitty \xb7 " + "x".repeat(27) + e, "27 + emoji = 28 stays whole")
    assert.equal(N.srcLabel({ app: "kitty", title: "x".repeat(27) + e + e, addr: "0x1" }), "kitty \xb7 " + "x".repeat(27) + e + "\u{2026}", "cut after the whole emoji")
    assert.equal(N.srcLabel({ app: "kitty", title: "x".repeat(26) + e + e + e, addr: "0x1" }), "kitty \xb7 " + "x".repeat(26) + e + e + "\u{2026}")
    assert.equal(N.cleanSrc({ class: "k", title: e.repeat(250), address: "0x1" }).title, e.repeat(200), "title stored cut at 200 code points")
    // whitespace in a title collapses (one line)
    assert.equal(N.cleanSrc({ class: "kitty", title: "a\nb\t c ", address: "0x1" }).title, "a b c")
    assert.equal(N.srcLabel({ app: "kitty", title: "a\n\nb", addr: "0x1" }), "kitty \xb7 a b")
    // well-known app tails go even when the class differs
    assert.equal(N.srcLabel({ app: "zen", title: "Docs \u{2014} Zen Browser", addr: "0x1" }), "zen \xb7 Docs")
    assert.equal(N.srcLabel({ app: "firefox", title: "Docs \u{2014} Mozilla Firefox", addr: "0x1" }), "firefox \xb7 Docs")
    assert.equal(N.srcLabel({ app: "google-chrome", title: "Page - Google Chrome", addr: "0x1" }), "google-chrome \xb7 Page")
    assert.equal(N.srcLabel({ app: "chromium", title: "Page - Chromium", addr: "0x1" }), "chromium \xb7 Page")
    assert.equal(N.srcLabel({ app: "code", title: "main.rs - Visual Studio Code", addr: "0x1" }), "code \xb7 main.rs")
    assert.equal(N.srcLabel({ app: "kitty", title: "a - b", addr: "0x1" }), "kitty \xb7 a - b", "an unknown tail stays")
})

check("window-first-stable", () => {
    const mk = (id, src) => src ? { id, src } : { id }
    const a = { app: "kitty", title: "one", addr: "0x1" }, b = { app: "kitty", title: "one", addr: "0x2" }, c = { app: "kitty", title: "two", addr: "0x3" }
    const items = [mk("z"), mk("c", c), mk("b", b), mk("y"), mk("a", a)]
    const r = ids(N.windowFirst(items, { app: "kitty", title: "one", addr: "0x1" }))
    assert.deepEqual(r, ["a", "b", "z", "c", "y"], "same addr, then same app+title, then the rest in order")
    assert.deepEqual(ids(N.windowFirst(items, null)), ["z", "c", "b", "y", "a"])
    assert.deepEqual(ids(N.windowFirst(items, { app: "x", title: "y", addr: "0x9" })), ["z", "c", "b", "y", "a"])
    assert.deepEqual(ids(N.windowFirst(null, a)), [])
    assert.equal(items.length, 5, "input untouched")
})

check("src-survives-normalize-and-patch", () => {
    const src = { app: "kitty", title: "vim", addr: "0x1" }
    const it = N.normalize([{ id: "a", kind: "note", text: "x", src, createdAt: 1, updatedAt: 1 }])[0]
    assert.deepEqual(j(it.src), src, "round-trip")
    assert.deepEqual(j(N.normalize([it])[0]), j(it), "normalize is idempotent")
    assert.ok(!("src" in N.normalize([{ id: "b", text: "x" }])[0]), "no src key without one: old files save unchanged")
    assert.ok(!("src" in N.normalize([{ id: "b", text: "x", src: "junk" }])[0]), "garbage src dropped")
    assert.ok(!("src" in N.normalize([{ id: "b", text: "x", src: { app: "k" } }])[0]), "src without addr dropped")
    assert.equal(N.normalize([{ id: "b", text: "x", src: { app: "k".repeat(90), title: "t".repeat(300), addr: "0x1" } }])[0].src.app.length, 64)
    const kept = N.applyPatch(it, { text: "y" }, 9)
    assert.deepEqual(j(kept.src), src, "an edit keeps src")
    const moved = N.applyPatch(it, { src: { app: "foot", title: "t", addr: "0x2" } }, 9)
    assert.equal(moved.src.addr, "0x2")
    assert.ok(!("src" in N.applyPatch(it, { src: null }, 9)), "src: null clears it")
    assert.equal(N.applyPatch(it, { src: { app: "kitty", title: "vim", addr: "0x1" } }, 9), null, "an equal src is no change")
})

// ── repeating to-dos (@daily, @weekdays, @weekly, @monthly, @every-mon..sun) ──
const at = (y, m, d, h, mi) => new Date(y, m - 1, d, h, mi).getTime()
const rep = (repeat, day, remindAt, extra) => N.normalize([Object.assign({ id: "r", kind: "todo", text: "x", repeat, day, remindAt: remindAt || 0 }, extra || {})])[0]

check("repeat-grammar-first-due-day", () => {
    let r = N.parseCapture("take meds @daily 9:00", "line", FRI)   // 9:00 has passed on Fri 10:00 -> tomorrow, never TIME HAS PASSED
    assert.equal(r.ok, true); assert.equal(r.kind, "todo"); assert.equal(r.repeat, "daily"); assert.equal(r.text, "take meds")
    assert.equal(r.day, "2026-12-12"); assert.equal(r.clock, "09:00"); assert.equal(r.remindAt, at(2026, 12, 12, 9, 0))
    assert.equal(r.hint, "TODO \xb7 SAT 12 DEC 09:00 \xb7 \u{21bb} DAILY")
    r = N.parseCapture("take meds @daily 11:00", "line", FRI)
    assert.equal(r.day, "2026-12-11"); assert.equal(r.remindAt, at(2026, 12, 11, 11, 0))
    assert.equal(N.parseCapture("water plants @Daily", "note", FRI).kind, "todo", "a repeat makes a to-do in any mode, any case")
    assert.equal(N.parseCapture("[] x @daily", "line", FRI).repeat, "daily")
    r = N.parseCapture("standup @weekdays 9:30", "line", FRI)
    assert.equal(r.repeat, "weekdays"); assert.equal(r.day, "2026-12-14", "Fri 9:30 passed -> Mon, Sat/Sun skipped")
    assert.equal(N.parseCapture("standup @weekdays", "line", FRI).day, "2026-12-11")
    assert.equal(N.parseCapture("standup @weekdays", "line", at(2026, 12, 12, 10, 0)).day, "2026-12-14", "on a Saturday: Monday")
    r = N.parseCapture("bins @every-tue", "line", FRI)
    assert.equal(r.repeat, "tue"); assert.equal(r.day, "2026-12-15"); assert.equal(r.text, "bins"); assert.ok(r.hint.endsWith("\u{21bb} TUE"), r.hint)
    assert.equal(N.parseCapture("x @every-fri", "line", FRI).day, "2026-12-11")
    assert.equal(N.parseCapture("x @every-fri 9:00", "line", FRI).day, "2026-12-18")
    assert.equal(N.parseCapture("x @every-sunday", "line", FRI).repeat, "", "only the three-letter form")
    r = N.parseCapture("review @weekly", "line", FRI)
    assert.equal(r.repeat, "weekly"); assert.equal(r.day, "2026-12-11")
    assert.equal(N.parseCapture("review @weekly 9:00", "line", FRI).day, "2026-12-18")
    r = N.parseCapture("rent @monthly", "line", FRI)
    assert.equal(r.repeat, "monthly"); assert.equal(r.day, "2026-12-11")
    assert.equal(N.parseCapture("rent @monthly 9:00", "line", FRI).day, "2027-01-11")
    assert.equal(N.parseCapture("buy milk @fri", "line", FRI).repeat, "", "a one-off date: no repeat")
    r = N.parseCapture("mail @every-xyz", "line", FRI)
    assert.equal(r.ok, true); assert.equal(r.text, "mail @every-xyz"); assert.equal(r.repeat, "")
})

check("repeat-grammar-one-date-token-only", () => {
    for (const t of ["x @daily @fri", "x @fri @daily", "x @daily @weekly", "x @every-mon 9:00 @tomorrow", "x @2026-12-20 @monthly"]) {
        const r = N.parseCapture(t, "line", FRI)
        assert.equal(r.ok, false, t); assert.ok(r.hint.startsWith("[!] "), r.hint); assert.equal(r.error, "ONE DATE PER LINE")
    }
    assert.equal(N.parseCapture("x @daily @bob", "line", FRI).ok, true, "an @word that is no date stays text")
    assert.equal(N.parseCapture("x @daily @bob", "line", FRI).text, "x @bob")
})

check("repeat-normalize", () => {
    assert.deepEqual(j(R.REPEATS), ["daily", "weekdays", "weekly", "monthly", "mon", "tue", "wed", "thu", "fri", "sat", "sun"])
    assert.equal(rep("daily", "2026-12-11").repeat, "daily")
    assert.ok(!("repeat" in rep("hourly", "2026-12-11")), "unknown values dropped")
    assert.ok(!("repeat" in N.normalize([{ id: "o", text: "old" }])[0]), "old items unchanged: no repeat key")
    assert.ok(!("repeatDom" in rep("daily", "2026-12-11")))
    assert.equal(rep("monthly", "2027-01-31").repeatDom, 31, "monthly keeps its day of month")
    assert.equal(rep("monthly", "2027-02-28", 0, { repeatDom: 31 }).repeatDom, 31)
    assert.equal(rep("monthly", "2027-02-28", 0, { repeatDom: 40 }).repeatDom, 28, "a bad anchor falls back to the day")
    assert.ok(!("repeatDom" in rep("weekly", "2026-12-11", 0, { repeatDom: 3 })))
    const it = rep("daily", "2026-12-11")
    assert.deepEqual(j(N.normalize([it])[0]), j(it), "idempotent")
    assert.equal(N.applyPatch(it, N.editorPatch("new text", "body"), FRI).repeat, "daily", "an editor save keeps the repeat")
    assert.equal(R.repeatLabel("daily"), "\u{21bb} DAILY"); assert.equal(R.repeatLabel("weekdays"), "\u{21bb} WEEKDAYS")
    assert.equal(R.repeatLabel("monthly"), "\u{21bb} MONTHLY"); assert.equal(R.repeatLabel("tue"), "\u{21bb} TUE")
    assert.equal(R.repeatLabel(""), ""); assert.equal(R.repeatLabel(undefined), "")
})

check("repeat-next-occurrence", () => {
    const nx = (it, now) => j(R.nextOccurrence(it, now))
    assert.deepEqual(nx(rep("daily", "2026-12-11"), FRI), { day: "2026-12-12", remindAt: 0 })
    assert.deepEqual(nx(rep("daily", "2026-12-11", at(2026, 12, 11, 9, 0)), FRI), { day: "2026-12-12", remindAt: at(2026, 12, 12, 9, 0) })
    assert.deepEqual(nx(rep("daily", "2026-12-11", at(2026, 12, 11, 11, 0)), FRI), { day: "2026-12-12", remindAt: at(2026, 12, 12, 11, 0) }, "strictly after the current one")
    assert.equal(nx(rep("weekdays", "2026-12-11"), FRI).day, "2026-12-14", "Fri -> Mon")
    assert.equal(nx(rep("weekdays", "2026-12-10"), at(2026, 12, 10, 8, 0)).day, "2026-12-11")
    assert.equal(nx(rep("tue", "2026-12-15"), FRI).day, "2026-12-22")
    assert.equal(nx(rep("weekly", "2026-12-11"), FRI).day, "2026-12-18")
    // monthly: clamped to the month's last day, the anchor kept
    assert.equal(nx(rep("monthly", "2027-01-31"), at(2027, 1, 31, 8, 0)).day, "2027-02-28")
    assert.equal(nx(rep("monthly", "2027-02-28", 0, { repeatDom: 31 }), at(2027, 2, 28, 8, 0)).day, "2027-03-31")
    assert.equal(nx(rep("monthly", "2028-01-31"), at(2028, 1, 31, 8, 0)).day, "2028-02-29", "leap year")
    assert.equal(nx(rep("monthly", "2026-12-11"), FRI).day, "2027-01-11")
    // missed occurrences are skipped, never stacked
    assert.deepEqual(nx(rep("daily", "2026-12-01"), FRI), { day: "2026-12-11", remindAt: 0 })
    assert.deepEqual(nx(rep("daily", "2026-12-01", at(2026, 12, 1, 9, 0)), FRI), { day: "2026-12-12", remindAt: at(2026, 12, 12, 9, 0) })
    assert.deepEqual(nx(rep("daily", "2026-12-01", at(2026, 12, 1, 11, 0)), FRI), { day: "2026-12-11", remindAt: at(2026, 12, 11, 11, 0) })
    assert.equal(nx(rep("weekly", "2026-11-13"), FRI).day, "2026-12-11")
    assert.equal(nx(rep("monthly", "2026-10-31"), FRI).day, "2026-12-31")
    assert.equal(nx(rep("weekdays", "2026-11-02", at(2026, 11, 2, 9, 30)), at(2026, 12, 12, 10, 0)).day, "2026-12-14", "a long weekend offline: Monday")
    assert.equal(R.nextOccurrence(rep("", "2026-12-11"), FRI), null, "not repeating")
    assert.equal(nx(rep("daily", ""), FRI).day, "2026-12-12", "no day: from today")
})

check("repeat-done-advances", () => {
    const it = rep("daily", "2026-12-11", at(2026, 12, 11, 9, 0), { fired: true })
    const p = j(N.donePatch(it, FRI))
    assert.deepEqual(p, { done: false, day: "2026-12-12", remindAt: at(2026, 12, 12, 9, 0), fired: false })
    const d = N.applyPatch(it, N.donePatch(it, FRI), FRI)
    assert.equal(d.done, false); assert.equal(d.fired, false); assert.equal(d.day, "2026-12-12"); assert.equal(d.repeat, "daily"); assert.equal(d.doneAt, 0)
    assert.deepEqual(ids(N.dueReminders([d], at(2026, 12, 12, 9, 0))), ["r"], "armed for the next one")
    assert.deepEqual(j(N.donePatch(rep("", "", 0))), { done: true }, "one-off: ticked")
    assert.equal(N.donePatch(Object.assign({}, it, { done: true }), FRI), null)
    assert.equal(N.openTodoCount([d]), 1)
    // a snooze moves only this occurrence: the next one is back at the repeat's own time
    const s = N.applyPatch(it, N.snoozePatch(it, at(2026, 12, 11, 9, 0)), FRI)
    assert.equal(s.remindAt, at(2026, 12, 11, 9, 10)); assert.equal(s.repeatClock, "09:00")
    assert.deepEqual(j(R.nextOccurrence(s, at(2026, 12, 11, 9, 12))), { day: "2026-12-12", remindAt: at(2026, 12, 12, 9, 0) })
})

check("repeat-capture-carries-its-anchors", () => {
    let p = N.parseCapture("rent @monthly 9:00", "line", at(2027, 1, 30, 10, 0))   // 9:00 passed on Jan 30 -> clamped Feb 28
    assert.equal(p.day, "2027-02-28")
    assert.deepEqual(j(p.repeatFields), { repeat: "monthly", repeatClock: "09:00", repeatDom: 30 })
    const it = N.normalize([Object.assign({ id: "m", kind: "todo", text: p.text, day: p.day, remindAt: p.remindAt }, p.repeatFields)])[0]
    assert.equal(it.repeatDom, 30, "the day asked for, not the clamped one")
    assert.equal(R.nextOccurrence(it, at(2027, 2, 28, 9, 5)).day, "2027-03-30")
    // the clock is the typed one, never read back from remindAt (a DST gap can shift remindAt)
    assert.equal(N.parseCapture("x @daily 2:30", "line", FRI).repeatFields.repeatClock, "02:30")
    assert.deepEqual(j(N.parseCapture("x @weekly", "line", FRI).repeatFields), { repeat: "weekly" }, "no clock: no repeatClock")
    const shifted = N.normalize([{ id: "g", kind: "todo", text: "x", repeat: "daily", repeatClock: "02:30", day: "2026-12-11", remindAt: at(2026, 12, 11, 3, 30) }])[0]
    assert.equal(shifted.repeatClock, "02:30")
    assert.equal(R.nextOccurrence(shifted, at(2026, 12, 11, 3, 31)).remindAt, at(2026, 12, 12, 2, 30))
    assert.equal(N.parseCapture("buy milk @fri", "line", FRI).repeatFields, null)
})

check("repeat-only-on-todos", () => {
    const it = rep("daily", "2026-12-11", at(2026, 12, 11, 9, 0))
    const asNote = N.applyPatch(it, { kind: "note" }, FRI)
    assert.ok(!("repeat" in asNote) && !("repeatClock" in asNote), "a note does not repeat")
    assert.deepEqual(j(N.donePatch(asNote, FRI)), { done: true })
    assert.ok(!("repeat" in N.normalize([{ id: "s", text: "x", repeat: "daily" }])[0]), "a scratch line does not repeat")
})

check("repeat-stale-toast-and-second-press", () => {
    const occ = at(2026, 12, 11, 9, 0), t = at(2026, 12, 11, 9, 5)
    const it = rep("daily", "2026-12-11", occ, { fired: true })
    assert.equal(R.staleAnswer(it, occ), false, "the toast's own occurrence")
    const p = N.donePatch(it, t), moved = N.applyPatch(it, p, t)
    assert.equal(R.staleAnswer(moved, occ), true, "ticked meanwhile: the toast's Done / Snooze is stale")
    assert.equal(R.staleAnswer(rep("", "", occ), occ + 1), false, "a one-off is never stale")
    assert.equal(R.staleAnswer(it, 0), false)
    // the side panel's second press within ADVANCE_MS is ignored; after it, a tick is a tick
    const log = R.logAdvance({}, it, p, t)
    assert.equal(R.recentAdvance(log, moved, t + 1000), true)
    assert.equal(R.recentAdvance(log, moved, t + R.ADVANCE_MS), false)
    assert.equal(R.recentAdvance({}, moved, t), false)
    // undo: back to the occurrence it left, fired as it was (no second toast for it)
    const u = R.undoPatch(log, moved)
    assert.deepEqual(j(u), { day: "2026-12-11", remindAt: occ, fired: true })
    const back = N.applyPatch(moved, u, t + 2000)
    assert.equal(back.day, "2026-12-11"); assert.equal(back.remindAt, occ); assert.equal(back.fired, true)
    assert.deepEqual(j(N.dueReminders([back], t + 2000)), [], "an undone advance does not re-fire")
    assert.equal(R.undoPatch(log, back), null, "only from the occurrence it moved to")
    assert.equal(R.recentAdvance(log, back, t + 2000), false)
    assert.deepEqual(j(R.dropAdvance(log, "r")), {})
    const old = R.logAdvance({ z: { at: t - 120000, prev: {}, to: {} } }, it, p, t)
    assert.deepEqual(Object.keys(old), ["r"], "old entries are pruned")
})

check("invalid-iso-dates-and-capture-word-tokens", () => {
    const norm = j(N.normalize([
        { id: "bad1", text: "bad feb", day: "2026-02-31" },
        { id: "bad2", text: "bad mon", day: "2026-13-40" },
        { id: "good", text: "valid", day: "2026-12-20" }
    ]))
    assert.equal(norm[0].day, "")
    assert.equal(norm[1].day, "")
    assert.equal(norm[2].day, "2026-12-20")

    // skips non-date @word before @fri 14:30
    let r = N.parseCapture("mail @alice @fri 14:30", "line", FRI)
    assert.equal(r.ok, true)
    assert.equal(r.day, "2026-12-11")
    assert.equal(r.clock, "14:30")
    assert.equal(r.text, "mail @alice")

    // bare 4-digit year after @day is not treated as HH:MM
    r = N.parseCapture("renew @fri 2026", "line", FRI)
    assert.equal(r.ok, true)
    assert.equal(r.day, "2026-12-11")
    assert.equal(r.clock, "")
    assert.equal(r.remindAt, 0)
    assert.equal(r.text, "renew 2026")
})

check("notes-stage-no-hud-muted", () => {
    for (const rel of ["modules/notes/NotesStage.qml", "modules/notes/NotesList.qml", "modules/notes/NotesDayRibbon.qml", "modules/notes/NotesEditor.qml"]) {
        const src = readFileSync(root + rel, "utf8")
        assert.ok(!/\bTheme\.hudMuted\b/.test(src), rel + " must not use Theme.hudMuted (blacks out under hudContrast: dark)")
    }
    const stageSrc = readFileSync(root + "modules/notes/NotesStage.qml", "utf8")
    assert.ok(/Math\.max\(0\.54,\s*Theme\.hudScrimAlpha/.test(stageSrc), "NotesStage backdrop must keep >= 0.54 dark floor under blur")
})

console.log("notes-check: " + passed + " passed")
