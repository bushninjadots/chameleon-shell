#!/usr/bin/env node
// notif-keep-check — the notifications kept over a restart: what is written and read back, and the search.
// Run: node tools/notif-keep-check.mjs
import assert from "node:assert/strict"
import { readFileSync } from "node:fs"
import { join } from "node:path"
import { runInNewContext } from "node:vm"
import { fileURLToPath } from "node:url"

const root = fileURLToPath(new URL("..", import.meta.url)), read = f => readFileSync(join(root, f), "utf8")
const K = runInNewContext(read("services/notify/NotifKeep.js").replace(/^\.pragma library\s*/m, "") + "\n;({ pack, unpack, matches, daysAgo, sourceOf, sourceKey, sources, inSource, words, wish, oneLine })", { JSON, Date, Math, isFinite })
const note = (id, more) => ({ id, appName: "Mail", summary: "Subject " + id, body: "Text", urgency: "normal", timestamp: 1000 + id, actions: [{ id: "x", label: "X" }], image: "image://qsimage/1",
    appIcon: "mail", desktopEntry: "org.mail", pid: 77, dismissed: false, toastActive: true, read: false, passing: false, ...more })

const back = K.unpack(K.pack([note(3, { urgency: "critical", read: true }), note(2, { dismissed: true }), note(1, { passing: true }), note(9)]))
assert.equal(back.length, 2, "what you took away, and what its sender marked as passing, is not kept")
assert.deepEqual([back[0].summary, back[0].urgency, back[0].read, back[0].timestamp, back[0].appIcon, back[0].desktopEntry], ["Subject 3", "critical", true, 1003, "mail", "org.mail"])
for (const e of back) assert.ok(e.id < -1 && !e.toastActive && !e.dismissed && e.actions.length === 0 && e.pid === 0 && e.image === "", "an old one never pops up, has no buttons and no process")
assert.equal(new Set(back.map(e => e.id)).size, 2)
assert.ok(!/77|qsimage/.test(K.pack([note(1)])), "the process and the picture are not written")
assert.equal(K.unpack(K.pack(back)).length, 2, "kept again at the next restart")
assert.equal(K.unpack(K.pack(Array.from({ length: 80 }, (_, i) => note(i)))).length, 50)
assert.equal(K.unpack(K.pack([note(1, { body: "x".repeat(9000) })]))[0].body.length, 2000)
for (const bad of ["", "{", "[]", "null", "{\"notifications\":3}"]) assert.equal(K.unpack(bad), null)
assert.equal(K.unpack('{"notifications":[null,3,{"summary":"x"},{"summary":{"a":1},"body":"b","timestamp":5,"urgency":"__proto__"}]}').length, 1)
assert.equal(K.unpack('{"notifications":[{"summary":{"a":1},"body":"b","timestamp":5,"urgency":"odd"}]}')[0].urgency, "normal")

const n = note(1, { appName: "Señal", summary: "Dinner tonight?", body: "Bring the café beans" })
for (const q of ["", "  ", "senal", "DINNER cafe", "beans señal"]) assert.ok(K.matches(n, q), q)
assert.ok(!K.matches(n, "dinner lunch"), "every word has to be there")
const day = (d, h) => new Date(2026, 9, d, h).getTime()
assert.deepEqual([K.daysAgo(day(25, 0), day(25, 23)), K.daysAgo(day(24, 23), day(25, 0)), K.daysAgo(day(20, 12), day(26, 1))], [0, 1, 6])

// source sorting: native appName preserved, browser web apps named cleanly, empty -> SYSTEM
const gh = note(10, { appName: "GitHub", summary: "PR #101 merged" })
const ghWeb = note(11, { appName: "Zen", summary: "github.com: Review requested", body: "chameleon-shell" })
const ghLow = note(12, { appName: "github", summary: "Issue opened" })
const dc = note(13, { appName: "Discord", summary: "Message" })
const empty = note(14, { appName: "  ", summary: "System alert" })
assert.equal(K.sourceOf(ghWeb), "GitHub")
assert.equal(K.sourceOf(empty), "SYSTEM")
assert.equal(K.sourceKey(gh), K.sourceKey(ghLow))
assert.equal(K.sourceKey(gh), K.sourceKey(ghWeb))
assert.deepEqual(JSON.parse(JSON.stringify(K.sources([gh, ghWeb, ghLow, dc, empty]))), [
    { key: "github", label: "GitHub", count: 3 },
    { key: "discord", label: "Discord", count: 1 },
    { key: "system", label: "SYSTEM", count: 1 },
])
assert.equal(K.inSource(ghWeb, "github"), true)
assert.equal(K.inSource(dc, "github"), false)
assert.equal(K.inSource(dc, ""), true)

const s = read("services/NotificationService.qml"), store = read("services/notify/NotifStore.qml")
assert.match(s, /Component\.onCompleted: root\.notifications = store\.load\(\)/, "there before anyone counts them")
assert.match(read("shell.qml"), /onDestruction: \{ NotesService\.flushNow\(\); NotificationService\.flushNow\(\) \}/)
assert.match(store, /"-m", "600"/, "only you can read the file")
assert.match(store, /Keep\.pack\(on \? list : \[\]\)/, "turned off, it is erased")
// what a program writes is shown: only the tags of the notification standard go
assert.equal(K.words("Vec<String> and a < b and c > d"), "Vec<String> and a < b and c > d")
assert.equal(K.words("<b>New</b> mail<br>from <a href=\"https://x\">Ana</a>"), "New mail\nfrom Ana")
assert.equal(K.words("5 &lt; 6 &amp;&amp; &quot;yes&quot;"), "5 < 6 && \"yes\"")
// how long it stays is the sender's wish (milliseconds; 0: until you take it away), within reason
const wish = v => ({ ...K.wish(v) })
assert.deepEqual(wish(20000), { holdMs: 20000, stays: false })
assert.deepEqual(wish(0), { holdMs: 0, stays: true })
for (const none of [-1, undefined, null, "x"]) assert.deepEqual(wish(none), { holdMs: 0, stays: false })
assert.equal(K.wish(900).holdMs, 2000); assert.equal(K.wish(100).holdMs, 2000, "a tenth of a second is not a hundred seconds"); assert.equal(K.wish(5).holdMs, 5000); assert.equal(K.wish(9e6).holdMs, 60000)
// the notch's one line is enough only when there is nothing more to read or press
assert.ok(K.oneLine(note(1, { body: " ", actions: [{ id: "default" }] })))
for (const more of [{ body: "Text", actions: [] }, { body: "" }, { body: "", actions: [], stays: true }, { body: "", actions: [], hasInlineReply: true }]) assert.ok(!K.oneLine(note(1, more)))
console.log("notif-keep-check: OK")
