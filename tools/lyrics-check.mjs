#!/usr/bin/env node
// lyrics-check — services/media/LyricsParse.js (LRC parsing, line lookup, fetch output).
// Run: node tools/lyrics-check.mjs
import assert from "node:assert/strict"
import { readFileSync } from "node:fs"
import { fileURLToPath } from "node:url"
import vm from "node:vm"

const root = fileURLToPath(new URL("..", import.meta.url))
const L = {}
vm.runInNewContext(readFileSync(root + "services/media/LyricsParse.js", "utf8").replace(/^\.pragma library\s*$/m, "")
    + "\n;Object.assign(L, { parseLrc, lineAt, parseFetch, steps, through, nudged })", { L, JSON, Math, Number, String })
const j = v => JSON.parse(JSON.stringify(v))
let passed = 0
const check = (name, fn) => { fn(); passed++; console.log("PASS " + name) }

check("parseLrc-basic-multi-stamp-offset-words", () => {
    const lrc = "[ar:Someone]\n[00:12.50]First line\n[00:05.00][01:00.1]Chorus\n[00:20.123]<00:20.20>Word <00:21.00>sync\n[00:30.00]\nnot a lyric"
    const lines = L.parseLrc(lrc)
    assert.deepEqual(j(lines.map(l => [l.t, l.text])), [[5, "Chorus"], [12.5, "First line"], [20.123, "Word sync"], [30, ""], [60.1, "Chorus"]])
    const off = L.parseLrc("[offset:+500]\n[00:10.00]a")
    assert.equal(off[0].t, 9.5)
})

check("lineAt-binary-search", () => {
    const lines = L.parseLrc("[00:05.00]a\n[00:10.00]b\n[00:15.00]c")
    assert.equal(L.lineAt(lines, 0), -1)
    assert.equal(L.lineAt(lines, 5), 0)
    assert.equal(L.lineAt(lines, 9.99), 0)
    assert.equal(L.lineAt(lines, 10), 1)
    assert.equal(L.lineAt(lines, 999), 2)
    assert.equal(L.lineAt([], 3), -1)
})

check("steps-rests", () => {
    const S = (lrc, len) => j(L.steps(L.parseLrc(lrc), len, 4).map(s => [s.t, s.text, s.from]))
    assert.deepEqual(S("[00:05.00]a\n[00:08.00]\n[00:10.00]b", 60), [[0, "", -1], [5, "a", 0], [10, "b", 2]])          // a short blank keeps the words up
    assert.deepEqual(S("[00:01.00]a\n[00:03.00]\n[00:04.00]\n[00:12.00]b", 60), [[1, "a", 0], [3, "", 1], [12, "b", 3]])  // blanks in a row are one rest
    assert.deepEqual(S("[00:01.00]a\n[00:50.00]", 52), [[1, "a", 0]])
    assert.deepEqual(S("[00:01.00]a\n[00:50.00]", 60), [[1, "a", 0], [50, "", 1]])
    assert.deepEqual(S("[00:06.00]\n[00:12.00]a", 60), [[0, "", -1], [12, "a", 1]])
    assert.deepEqual(j(L.steps([], 60, 4)), [])
})

check("through-a-step", () => {
    const s = L.steps(L.parseLrc("[00:01.00]a\n[00:05.00]b"), 9, 4)
    assert.deepEqual([L.through(s, 0, 3, 9), L.through(s, 1, 7, 9), L.through(s, 1, 99, 9), L.through(s, -1, 0, 9), L.through(s, 1, 5.5, 0)], [0.5, 0.5, 1, 0, 0.5])
})

check("nudged-songs", () => {
    assert.deepEqual(j(L.nudged(undefined, "a", 0.25, 3)), { a: 0.25 })
    assert.deepEqual(j(L.nudged({ a: 0.5, b: 1 }, "a", 0, 3)), { b: 1 })                 // on time again: forgotten
    assert.deepEqual(Object.keys(L.nudged({ a: 1, b: 1, c: 1 }, "d", -0.25, 3)), ["b", "c", "d"])
    assert.equal(L.nudged({}, "a", 99, 3).a, 5)
    assert.deepEqual(j(L.nudged({ a: 1 }, "", 1, 3)), { a: 1 })
})

check("parseFetch-states", () => {
    assert.equal(L.parseFetch('{"none":true}').none, true)
    assert.equal(L.parseFetch("garbage").none, true)
    const p = L.parseFetch(JSON.stringify({ synced: "[00:01.00]hi", plain: "hi" }))
    assert.equal(p.none, false)
    assert.equal(p.synced.length, 1)
    const plainOnly = L.parseFetch(JSON.stringify({ synced: "", plain: "line one\nline two" }))
    assert.equal(plainOnly.none, false)
    assert.equal(plainOnly.synced.length, 0)
    assert.deepEqual(j(plainOnly.plain), ["line one", "line two"])
})

check("lyrics-view-readability", () => {
    const src = readFileSync(root + "modules/music/LyricsView.qml", "utf8")
    const fadeBottom = Number((src.match(/FadeMask \{[^}]*fadeBottom: (0\.\d+)/) || [])[1])
    assert.ok(fadeBottom > 0 && fadeBottom <= 0.15, "lyrics bottom fade ~0.12: " + fadeBottom)
    const pastOpacity = Number((src.match(/opacity: line\.past \? (0\.\d+) : 1/) || [])[1])
    assert.ok(pastOpacity >= 0.7, "past lyric opacity >= 0.7: " + pastOpacity)
    assert.match(src, /color: line\.isCur \? Theme\.text : Theme\.textSecondary/, "current lyric keeps Theme.text on Theme.textSecondary")
})

console.log(passed + " checks passed")
