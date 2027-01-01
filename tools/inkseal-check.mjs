#!/usr/bin/env node
// inkseal-check — cases for lock/Seal.js (what the lock's ink does: levels, drops, burst, rest, layout).
// Run: node tools/inkseal-check.mjs   (exit 1 on any failure)
import { readFileSync } from "node:fs"
import { fileURLToPath } from "node:url"
import vm from "node:vm"

const src = readFileSync(fileURLToPath(new URL("../lock/Seal.js", import.meta.url)), "utf8")
const S = {}
vm.runInNewContext(src.replace(/^\.pragma library\s*$/m, "") +
    "\n;Object.assign(S, { make, setLen, setMode, begin, pour, step, scatter, pourAmount, matrix, wantsFinger, capsFrom, split, layout, EVENTS, POUR, COVER })", { S, Math, String })

let fails = 0
const check = (name, ok, got) => { if (ok) console.log("ok   " + name); else { fails++; console.log("FAIL " + name + "  got: " + JSON.stringify(got)) } }
const run = (s, ms, still) => { let moving = true; for (let t = 0; t < ms; t += 16) moving = S.step(s, 0.016, still); return moving }

// the level must not tell how many letters there are
const levels = n => Array.from({ length: 40 }, (_, i) => { const s = S.make(i * 7919 + 1); S.setLen(s, n); return s.level })
const six = levels(6), eight = levels(8)
check("same length, different level", Math.max(...six) - Math.min(...six) > 0.05, six)
check("levels of 6 and 8 letters overlap", Math.max(...six) > Math.min(...eight), [Math.max(...six), Math.min(...eight)])
check("never full, however long", Math.max(...levels(200)) <= 1 && Math.max(...levels(20)) < 1, Math.max(...levels(20)))

let s = S.make(5)
S.setLen(s, 5); S.setLen(s, 2)
const two = s.amounts.reduce((a, b) => a + b, 0)
check("deleting takes back what was poured", Math.abs(s.level - two) < 1e-9 && s.amounts.length === 2, s.level)
S.setLen(s, 0)
check("nothing typed is an empty ring", s.level === 0 && s.amounts.length === 0, s.level)
S.setLen(s, 60)
check("events fit the shader", s.events.length <= S.EVENTS, s.events.length)
check("three matrices of 16 numbers", [0, 1, 2].every(n => { const m = S.matrix(s, n); return m.length === 16 && m.every(Number.isFinite) }))

S.setMode(s, "check")
check("checking closes the ring", s.level === 1, s.level)
check("checking keeps moving", run(s, 3000), s)
S.setMode(s, "bad")
check("wrong password empties the ring", s.level === 0 && s.len === 0, s.level)
S.step(s, 0.1); check("and throws the time apart", S.scatter(s) > 0.9, S.scatter(s))
check("then everything stands still", run(s, 4000) === false && S.scatter(s) === 0, s)

s = S.make(3); S.setLen(s, 3); S.setMode(s, "check"); S.setMode(s, "idle")
check("a second question starts from an empty ring", s.level === 0 && s.len === 0, s.level)

s = S.make(9); S.begin(s, true)
check("the cover starts at nothing, without a face", S.pourAmount(s) === 0 && s.face === 0, s)
run(s, S.COVER + 32); check("and ends full", S.pourAmount(s) === 1, S.pourAmount(s))
S.pour(s, "drain"); run(s, S.POUR + 32); check("the drain ends", S.pourAmount(s) === 1, S.pourAmount(s))

s = S.make(4); S.begin(s, false)
check("no motion: one step and it is done", S.step(s, 0, true) === false && s.sharp === 1 && s.face === 1, s)
S.setLen(s, 4); S.setMode(s, "ok")
check("no motion: unlocked at once", S.step(s, 0, true) === false && s.ok === 1 && s.level === 1 && s.events.length === 0, s)

check("finger messages", S.wantsFinger("Place your finger on the reader") && S.wantsFinger("Swipe your right index finger") && !S.wantsFinger("Verification code:"))
check("caps from a letter", S.capsFrom("A", false, false) && S.capsFrom("a", true, false) && !S.capsFrom("a", false, true) && !S.capsFrom("A", true, true))
check("caps unchanged by a digit", S.capsFrom("1", false, true) === true && S.capsFrom("", false, false) === false)
check("AM/PM split", S.split("10:41 PM").join("|") === "10:41|PM" && S.split("22:41").join("|") === "22:41|", S.split("10:41 PM"))
for (const [w, h] of [[1920, 1080], [3440, 1440], [1080, 1920], [1280, 720], [2560, 1600]]) for (const t of ["22:41", "10:41 PM", "Wed 10:41 PM", "22:41:07"]) {
    const l = S.layout(w, h, t), p = S.split(t), wide = (p[0].length * 0.6 + (p[1] ? 0.14 + 1.2 * 0.42 : 0)) * l.font
    check(`${t} fits the ring at ${w}x${h}`, l.cx - l.r > 0 && l.cy - l.r > 0 && l.cy + l.r < h - 120 && wide < l.r * 1.75, l)
}
const only = {}; vm.runInNewContext(src.replace(/^\.pragma library\s*$/m, "") + "\nout.timeOnly = timeOnly", { out: only, Math, String })
for (const [is, want] of [["ddd d MMM  HH:mm", "HH:mm"], ["HH:mm", "HH:mm"], ["hh:mm AP", "hh:mm AP"], ["ddd hh:mm AP", "hh:mm AP"], ["HH:mm:ss ddd d", "HH:mm:ss"], ["h ap", "h ap"], ["HH", "HH"], ["ddd", "ddd"], ["d. MMMM 'Uhr' HH:mm", "HH:mm"], ["HH'h'mm", "HH'h'mm"]])
    check(`the lock's clock for "${is}"`, only.timeOnly(is) === want, only.timeOnly(is))
console.log(fails ? `${fails} failed` : "all passed")
process.exit(fails ? 1 : 0)
