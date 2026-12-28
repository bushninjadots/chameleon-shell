#!/usr/bin/env node
// news-check — the spoken news: what it says, when it keeps quiet, what it takes as a source, and how it is wired up.
import { readFileSync } from "node:fs"
import { join } from "node:path"
import { fileURLToPath } from "node:url"
import { spawnSync } from "node:child_process"
import { createContext, runInContext } from "node:vm"
import assert from "node:assert/strict"

const root = fileURLToPath(new URL("..", import.meta.url)), read = p => readFileSync(join(root, p), "utf8")
const L = createContext({ qsTr: s => s }); runInContext(read("services/news/NewsLines.js").replace(/^\.pragma.*$/m, ""), L)
const R0 = o => "quiet" in o
const plain = o => JSON.parse(JSON.stringify(o))

// what it says
const vid = { kind: "youtube", source: "Tinkerer", title: "I BUILT a CLOCK 🎉 & it works | Ep. 4", text: "It runs on water" }
assert.equal(L.line(vid, "plain", 0), "New video from Tinkerer. I Built a Clock and it works, Ep. 4. It runs on water.")
for (let n = 0; n < 60; n++) {
    const s = L.line(vid, "host", n)
    assert.ok(s.includes("Tinkerer") && s.includes("runs on water.") && !/\{s\}|undefined|  /.test(s), s)
    const sad = L.line({ kind: "news", source: "Site", title: "Three killed in crash", text: "" }, "host", n)
    assert.ok(!L.REACT.some(r => sad.includes(r)), "no wisecracks after bad news: " + sad)
}
assert.ok(new Set([...Array(12)].map((_, n) => L.line(vid, "host", n))).size > 6, "it does not repeat itself")
assert.equal(L.line({ kind: "news", source: "$& $1", title: "T", text: "" }, "plain", 0), "$ and $1. T.", "a name is only a name")
assert.equal(L.sounded("the kernel, Hyprland."), "the kernel, Hyperland.")
assert.equal(L.spoken("see https://x.test/a now"), "see now")
assert.equal(L.spoken("libstdc++, etc. by next week"), "libstdc plus plus, and so on by next week")

// how much
const many = [..."aaaaaaab"].map((from, i) => ({ from, i }))
const p = L.pick(many)
assert.deepEqual(plain(p.show.map(x => x.i)), [0, 7, 1, 2, 3, 4], "every source gets its turn")
assert.deepEqual(plain(L.pick(many, i => i.from === "a").say.map(x => x.i)), [7], "a silent source is shown and not said")
assert.equal(p.say.length, 3); assert.equal(p.left, 2)

// system updates
assert.equal(L.updates([], 0, 0), null)
const up = L.updates(["firefox 133.0-1 -> 134.0-1", "linux 6.12.1 -> 6.12.3", "zlib 1:1.3-1 -> 1:1.4-1", "hyprland 0.52.1 -> 0.53.0", "steam 1.0 -> 1.1"], 12, 2)
assert.equal(up.say, "There are 12 system updates waiting, 2 of them from the AUR. The big ones are the kernel, Hyprland, Firefox 134 and Steam. You'll need to restart the computer afterwards.")
assert.equal(up.text, "Kernel, Hyprland, Firefox 134 and Steam. 2 from the AUR. Needs a restart afterwards.")
assert.equal(L.updates(["zlib 1 -> 2", "linux-firmware 1 -> 2"], 2, 0).say, "There are 2 system updates waiting. Nothing big among them.")
assert.equal(L.updates(["yay 12.0 -> 12.1"], 1, 1).text, "yay. 1 from the AUR.")

// when it keeps quiet
const calm = { night: "23-8", hour: 12 }
assert.equal(L.hushed(calm), "")
for (const k of ["locked", "dnd", "mic", "sharing", "game", "quiet", "radio"]) assert.notEqual(L.hushed({ ...calm, [k]: true }), "", k)
assert.deepEqual([22, 23, 0, 7, 8].map(h => L.night("23-8", h)), [false, true, true, true, false])
assert.deepEqual([[0, "0-9"], [9, "0-9"], [3, ""], [3, "x"]].map(([h, s]) => L.night(s, h)), [true, false, false, false])

// sources
const s = { ok: true, kind: "news", url: "https://www.site.test/feed", name: "" }
assert.deepEqual(plain(L.add([], s)), [{ kind: "news", url: s.url, name: "site.test" }])
assert.equal(L.source({ ...s, quiet: true }).quiet, true); assert.equal(R0(L.source(s)), false)
assert.equal(L.add([s], s), null, "once is enough"); assert.equal(L.source({ kind: "news", url: "file:///etc/passwd", name: "x" }), null)
assert.deepEqual(plain(L.now("NOW 1 8.4")), { n: 1, ms: 8400 }); assert.equal(L.now("hello"), null)

// the settings accept what the card writes, and nothing else
const N = createContext({}), R = createContext({ LayoutNames: N }), code = f => read("services/state/" + f).replace(/^\.(pragma|import).*$/mg, "")
runInContext(code("LayoutNames.js"), N); runInContext(code("StateRules.js"), R)
const card = read("modules/customizer/NewsCard.qml")
for (const [, path, opts] of card.matchAll(/settingPath: "news\.(\w+)"\s*options: \[([^\]]*)\]/g))
    for (const [, v] of opts.matchAll(/\bv: ("[^"]*"|\d+)/g)) assert.equal(R.newsError("news." + path, JSON.parse(v)), "", path + " " + v)
const bad = { enabled: 1, voice: "bob", every: 1, night: "25-8", sources: [{ kind: "news", url: "javascript:1", name: "" }] }
for (const k in bad) assert.match(R.newsError("news." + k, bad[k]), /^ERR/, k)
assert.equal(R.newsError("news.sources", plain(L.add([], s))), "")
assert.deepEqual(L.VOICES.map(v => v.v).filter(v => R.newsError("news.voice", v)).length, 0)

// wiring
const service = read("services/NewsService.qml"), state = read("services/state/LayoutState.qml")
assert.match(state, /news: \{ enabled: false,/, "off until someone switches it on")
assert.match(read("services/state/PresetApply.js"), /"radio", "news"\]/, "a look never changes what you follow")
assert.match(service, /onHushChanged: \{ if \(hush && speaking && !talker\.asked\) stop\(\)/, "a call that starts silences it")
assert.match(service, /running: root\.live/, "nothing runs while it is off")
assert.match(read("services/NotificationService.qml"), /!live\?\.own && Target\.opens/, "its own notes never look for a window")
assert.match(read("integrations/radio/station.sh"), /== voices \]\]; then get_voices; exit 0/)
const say = spawnSync(join(root, "tools/news-say.py"), { input: "{}", env: { ...process.env, XDG_DATA_HOME: "/nonexistent" } })
assert.equal(say.status, 3, "without the voices it says so")
console.log("news-check passed")
