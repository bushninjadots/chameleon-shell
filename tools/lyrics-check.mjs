#!/usr/bin/env node
// lyrics-check — services/media/LyricsParse.js (LRC parsing, line lookup, fetch output).
// Run: node tools/lyrics-check.mjs
import assert from "node:assert/strict"
import { readFileSync } from "node:fs"
import { fileURLToPath } from "node:url"
import vm from "node:vm"
import { execFileSync } from "node:child_process"

const root = fileURLToPath(new URL("..", import.meta.url))
const L = {}
vm.runInNewContext(readFileSync(root + "services/media/LyricsParse.js", "utf8").replace(/^\.pragma library\s*$/m, "")
    + "\n;Object.assign(L, { parseLrc, lineAt, parseFetch, steps, through, nudged, dueIn, sung })", { L, JSON, Math, Number, String })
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

check("offset-counts-for-every-line", () => {
    assert.deepEqual(j(L.parseLrc("[00:10.00]a\n[offset: +500]\n[00:20.00] [00:30.00]b").map(l => [l.t, l.text])), [[9.5, "a"], [19.5, "b"], [29.5, "b"]])
})

check("woken-when-the-next-line-is-due", () => {
    const s = L.parseLrc("[00:05.00]a\n[00:05.50]b\n[00:20.00]c")
    assert.deepEqual([L.dueIn(s, -1, 4.9, 1), L.dueIn(s, 0, 5, 1), L.dueIn(s, 0, 5, 2), L.dueIn(s, 1, 6, 1), L.dueIn(s, 2, 21, 1)].map(Math.round), [100, 500, 250, 1000, 1000])
})

check("short-pauses-keep-the-words", () => {
    const s = L.parseLrc("[00:01.00]a\n[00:03.00]\n[00:04.00]b\n[00:06.00]\n[00:07.00]\n[00:12.00]c\n[00:20.00]")
    assert.deepEqual([-1, 0, 1, 2, 3, 4, 5, 6].map(i => L.sung(s, i, 60, 4)), ["", "a", "a", "b", "", "", "c", ""])
})

const H = {}
vm.runInNewContext(readFileSync(root + "services/media/Playhead.js", "utf8").replace(/^\.pragma library\s*$/m, "")
    + "\n;Object.assign(H, { measure, holds, corrected, nextAsk })", { H, Math, Number })
const near = (a, b) => assert.ok(Math.abs(a - b) < 1e-6, a + " is not " + b)

check("the-clock-follows-the-player", () => {
    // Quickshell counts 200 s, the player said 1 s half a second ago
    const f = H.measure({ pos: 1, at: 9500 }, 200, 10000, 1, true)
    near(H.corrected(f, 200, 10000, 1, true), 1.5)
    near(H.corrected(f, 203, 13000, 1, true), 4.5)
    near(H.corrected(f, 30, 13000, 1, true), 30)            // Quickshell heard something new (a seek): that counts again
    near(H.corrected(f, 200, 10000, 1, false), 200)         // paused: another count
    near(H.corrected(H.measure({ pos: 7, at: 0 }, 9, 5000, 1, false), 9, 90000, 1, false), 7)
    near(H.corrected(H.measure({ pos: 10, at: 0 }, 10, 1000, 2, true), 12, 2000, 2, true), 14)
    near(H.corrected(null, 5, 0, 1, true), 5)
    assert.deepEqual([H.nextAsk(20000, 10, 100, 1), H.nextAsk(20000, 95, 100, 1), H.nextAsk(20000, 101, 100, 1), H.nextAsk(20000, 5, 0, 1)], [20000, 5400, 20000, 20000])
})

const python = (file, code) => JSON.parse(execFileSync("python3", ["-I", "-c",
    `import importlib.util as u, json\ns=u.spec_from_file_location("m", ${JSON.stringify(root + "tools/" + file)}); m=u.module_from_spec(s); s.loader.exec_module(m)\n` + code]).toString())

check("only-this-recording-gives-the-times", () => {
    const got = python("lyrics-fetch.py", `
T = "[ar:x]\\n[00:01.00]one\\n[00:02.00][00:03.00]two"
asked = []
def answers(get, hits):
    def f(path, params):
        asked.append(path)
        return get if path == "/get" else hits
    m.get = f
def run(get, hits, seconds, title="S"):
    answers(get, hits); return m.search("A", title, "", seconds)
print(json.dumps([
    run(None, [{"duration": 215, "syncedLyrics": T}, {"duration": 202, "syncedLyrics": T, "plainLyrics": "p"}], 200),
    run(None, [{"duration": 215, "syncedLyrics": T}], 200),
    run({"duration": 200, "plainLyrics": "p"}, [{"duration": 201, "syncedLyrics": T}], 200),
    run({"duration": 200, "syncedLyrics": T}, [], 0),
    run(None, [], 200)]))`)
    const T = "[ar:x]\n[00:01.00]one\n[00:02.00][00:03.00]two"
    assert.deepEqual(got, [{ synced: T, plain: "p" }, { synced: "", plain: "one\ntwo" }, { synced: T, plain: "" }, { synced: "", plain: "one\ntwo" }, null])
})

check("a-player-is-believed-only-when-it-moves", () => {
    const got = python("player-position.py", `
def run(answer):
    now = [0.0]
    def wait(s): now[0] += s
    def take(): return (answer(now[0]), now[0])
    return m.settle(take(), take, wait)
print(json.dumps([run(lambda t: 50 + t), run(lambda t: 0.0), run(lambda t: float(int(50.4 + t))), run(lambda t: 99.8 + t if t < 0.2 else t - 0.2)]))`)
    near(got[0][0] - got[0][1], 50)
    assert.equal(got[1], null)
    assert.ok(got[2][0] === 51 && got[2][1] >= 0.6 && got[2][1] < 0.7, "caught at the step: " + got[2])
    near(got[3][0] - got[3][1], -0.2)
})

console.log(passed + " checks passed")
