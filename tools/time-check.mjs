#!/usr/bin/env node
// time-check — services/time/TimeLogic.js (calendar notes + reminders, timers, stopwatch, pill text).
// Run: node tools/time-check.mjs
import assert from "node:assert/strict"
import { readFileSync } from "node:fs"
import { fileURLToPath } from "node:url"
import vm from "node:vm"

const root = fileURLToPath(new URL("..", import.meta.url))
const T = {}
vm.runInNewContext(readFileSync(root + "services/time/TimeLogic.js", "utf8").replace(/^\.pragma library\s*$/m, "")
    + "\n;Object.assign(T, { dayKey, normalizeState, notesFor, noteDays, parseClock, reminderAt, addNote, removeNote, mergeNotes, mergeState, nextReminder, dueReminders, markFired, addTimer, timerLeft, toggleTimer, removeTimer, dueTimers, nearestTimer, swRunning, swElapsed, swToggle, swLap, swReset, fmt, fmtLeft, pillText, ticking })",
    { T, Date, Math, Number, String, Object, Array, isFinite, Infinity })
const j = v => JSON.parse(JSON.stringify(v))
let passed = 0
const check = (name, fn) => { fn(); passed++; console.log("PASS " + name) }

check("dayKey-pads", () => {
    assert.equal(T.dayKey(new Date(2026, 0, 5, 23, 59)), "2026-01-05")
    assert.equal(T.dayKey(new Date(2026, 11, 31)), "2026-12-31")
})

check("normalizeState-drops-garbage", () => {
    const s = T.normalizeState({ notes: [{ id: "a", day: "2026-12-01", text: "x", remindAt: "5" }, { id: 1, day: "x", text: "y" }, null],
        timers: [{ id: "t", durationMs: 60000, endsAt: 10 }, { id: "bad", durationMs: 0 }], stopwatch: { startedAt: -3, laps: [1, "2"] } })
    assert.deepEqual(j(s), {
        notes: [{ id: "a", day: "2026-12-01", text: "x", remindAt: 5, fired: false }],
        timers: [{ id: "t", label: "", durationMs: 60000, endsAt: 10, pausedLeft: null }],
        stopwatch: { startedAt: 0, baseMs: 0, laps: [1, 2] }
    })
    assert.deepEqual(j(T.normalizeState(null)), { notes: [], timers: [], stopwatch: { startedAt: 0, baseMs: 0, laps: [] } })
})

check("parseClock-and-reminderAt", () => {
    assert.deepEqual(j(T.parseClock("14:30")), { h: 14, m: 30 })
    assert.deepEqual(j(T.parseClock("9.05")), { h: 9, m: 5 })
    assert.deepEqual(j(T.parseClock("930")), { h: 9, m: 30 })
    assert.equal(T.parseClock("24:00"), null)
    assert.equal(T.parseClock("nope"), null)
    assert.equal(T.reminderAt("2026-12-24", "18:00"), new Date(2026, 11, 24, 18, 0).getTime())
    assert.equal(T.reminderAt("2026-12-24", ""), 0)
})

check("notes-per-day-dots-and-reminders", () => {
    let n = []
    n = T.addNote(n, "a", "2026-12-24", "  gifts  ", T.reminderAt("2026-12-24", "18:00"))
    n = T.addNote(n, "b", "2026-12-24", "call mum", T.reminderAt("2026-12-24", "09:00"))
    n = T.addNote(n, "c", "2026-12-31", "party", 0)
    n = T.addNote(n, "d", "2026-12-31", "   ", 0)
    assert.equal(n.length, 3)
    assert.deepEqual(j(T.notesFor(n, "2026-12-24").map(x => x.id)), ["b", "a"])
    assert.deepEqual(j(T.noteDays(n)), { "2026-12-24": true, "2026-12-31": true })
    const at9 = new Date(2026, 11, 24, 9, 0).getTime()
    assert.deepEqual(j(T.nextReminder(n, 0)), { id: "b", at: at9 })
    assert.deepEqual(j(T.dueReminders(n, at9).map(x => x.id)), ["b"])
    n = T.markFired(n, ["b"])
    assert.equal(T.nextReminder(n, 0).id, "a")
    assert.deepEqual(j(T.dueReminders(n, at9)), [])
    n = T.removeNote(n, "a")
    assert.equal(T.nextReminder(n, 0), null)
})

check("timers-several-pause-nearest-due", () => {
    let t = []
    t = T.addTimer(t, "five", 5 * 60000, 1000, "5 MIN")
    t = T.addTimer(t, "ten", 10 * 60000, 1000, "10 MIN")
    t = T.addTimer(t, "tiny", 500, 1000, "")
    assert.equal(t.length, 2)
    assert.equal(T.nearestTimer(t, 1000).id, "five")
    t = T.toggleTimer(t, "five", 61000)                     // pause with 4 min left
    assert.equal(T.timerLeft(t[0], 999999), 240000)
    assert.equal(T.nearestTimer(t, 61000).id, "ten")
    t = T.toggleTimer(t, "five", 100000)                    // resume
    assert.equal(t[0].endsAt, 340000)
    assert.deepEqual(j(T.dueTimers(t, 340000).map(x => x.id)), ["five"])
    t = T.removeTimer(t, "five")
    assert.deepEqual(t.map(x => x.id), ["ten"])
})

check("stopwatch-toggle-lap-reset", () => {
    let s = T.swReset()
    assert.equal(T.swRunning(s), false)
    s = T.swToggle(s, 1000)
    assert.equal(T.swElapsed(s, 4000), 3000)
    s = T.swLap(s, 4000)
    s = T.swToggle(s, 6000)
    assert.equal(T.swElapsed(s, 99999), 5000)
    s = T.swToggle(s, 10000)
    assert.equal(T.swElapsed(s, 11000), 6000)
    assert.deepEqual(j(s.laps), [3000])
    assert.deepEqual(j(T.swReset()), { startedAt: 0, baseMs: 0, laps: [] })
})

check("format-and-pill", () => {
    assert.equal(T.fmt(754000), "12:34")
    assert.equal(T.fmt(3754000), "1:02:34")
    assert.equal(T.fmt(1550, true), "00:01.5")
    assert.equal(T.fmtLeft(59001), "01:00")
    assert.equal(T.fmtLeft(0), "00:00")
    const idle = T.normalizeState({})
    assert.equal(T.pillText(idle, 0), "")
    assert.equal(T.ticking(idle), false)
    const sw = { notes: [], timers: [], stopwatch: { startedAt: 1000, baseMs: 0, laps: [] } }
    assert.equal(T.pillText(sw, 66000), "SW 01:05")
    assert.equal(T.ticking(sw), true)
    const both = { notes: [], timers: [{ id: "x", label: "", durationMs: 9e5, endsAt: 1000 + 125000, pausedLeft: null }], stopwatch: sw.stopwatch }
    assert.equal(T.pillText(both, 1000), "T 02:05")
})

check("mergeNotes-keeps-early-notes", () => {
    const file = [{ id: "a", day: "2026-12-01", text: "from file", remindAt: 0, fired: false }]
    const local = [{ id: "b", day: "2026-12-24", text: "typed before load", remindAt: 0, fired: false }, { id: "a", day: "2026-12-01", text: "dup", remindAt: 0, fired: false }]
    const m = T.mergeNotes(file, local)
    assert.deepEqual(m.map(n => n.id), ["b", "a"])
    assert.equal(m[1].text, "from file")
    assert.deepEqual(j(T.mergeNotes(file, [])), j(file))
})

check("mergeState-keeps-early-timers-and-stopwatch", () => {
    const file = { notes: [], timers: [{ id: "f", label: "", durationMs: 60000, endsAt: 5, pausedLeft: null }], stopwatch: { startedAt: 0, baseMs: 900, laps: [] } }
    const early = { notes: [], timers: [{ id: "e", label: "tea", durationMs: 180000, endsAt: 9, pausedLeft: null }], stopwatch: { startedAt: 1234, baseMs: 0, laps: [] } }
    const m = T.mergeState(file, early)
    assert.deepEqual(m.timers.map(t => t.id), ["e", "f"])
    assert.equal(m.stopwatch.startedAt, 1234)
    const idle = T.mergeState(file, { notes: [], timers: [], stopwatch: T.swReset() })
    assert.equal(idle.stopwatch.baseMs, 900)
})

console.log(passed + " checks passed")
