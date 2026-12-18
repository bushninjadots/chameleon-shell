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
    + "\n;Object.assign(L, { parseLrc, lineAt, parseFetch })", { L, JSON, Math, Number, String })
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
