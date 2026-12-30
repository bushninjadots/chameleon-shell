#!/usr/bin/env node
// timeline-check — tests TimelineMerge.js, HerdrDecision.js, and Phase 04 QML hygiene.
import assert from "node:assert/strict"
import { readFileSync } from "node:fs"
import { join } from "node:path"
import { fileURLToPath } from "node:url"
import vm from "node:vm"

const root = fileURLToPath(new URL("..", import.meta.url))
const stripQs = s => s.replace(/^\.(pragma|import)\s+.*$/gm, "")
let pass = 0
function ok(name, cond, detail) { assert.ok(cond, name + (detail !== undefined ? " :: " + JSON.stringify(detail) : "")); pass++ }

const TM = {}
vm.runInNewContext(
    stripQs(readFileSync(join(root, "services/timeline/TimelineMerge.js"), "utf8"))
    + "\n;Object.assign(TM, { fmtAge, merge })",
    { TM, Math, String, Number, Array, Object, Date }
)

const now = 1_700_000_000_000
const sources = {
    notifications: [{ id: 1, appName: "Slack", summary: "Ping", body: "Deploy ready", timestamp: now - 30000 }],
    clipboard: [{ id: "10", text: "https://example.com", isImage: false }],
    captures: [{ path: "/tmp/shot.png", name: "shot.png", kind: "shot", tsMs: now - 5000 }],
    notes: [{ id: "n1", kind: "todo", text: "Review PR", day: "2026-12-13", updatedAt: now - 60000 }],
    agents: [{ address: "t1s", spaceName: "chameleon", appName: "Claude Code", state: "needs", sinceMs: now - 10000, title: "Waiting" }]
}

const all = TM.merge(sources, "all", "", now)
ok("TimelineMerge merges all 5 sources", all.length === 5 && all[0].kind === "clip" && all[1].kind === "shot")
ok("TimelineMerge filters by kind", TM.merge(sources, "note", "", now).length === 1 && TM.merge(sources, "agent", "", now)[0].kind === "agent")
ok("TimelineMerge searches case-insensitively", TM.merge(sources, "all", "deploy", now).length === 1 && TM.merge(sources, "all", "deploy", now)[0].id === "notif:1")
ok("TimelineMerge fmtAge formats s/m/h/d", TM.fmtAge(now - 5000, now) === "now" && TM.fmtAge(now - 120000, now) === "2m" && TM.fmtAge(now - 7200000, now) === "2h")

const HD = {}
vm.runInNewContext(
    stripQs(readFileSync(join(root, "services/herdr/HerdrDecision.js"), "utf8"))
    + "\n;Object.assign(HD, { extractPending, progressSummary })",
    { HD, Math, String, Number, Array, Object, Boolean, RegExp }
)
const d1 = HD.extractPending(["Running tests", "Approve file write?"], "needs")
ok("HerdrDecision extracts question prompt", d1.pending === true && d1.prompt.includes("Approve file write"))
const d2 = HD.extractPending(["Compiling module"], "working")
ok("HerdrDecision stays calm while working without prompt", d2.pending === false)
ok("HerdrDecision progressSummary", HD.progressSummary(2, 1, 3) === "1 needs you" && HD.progressSummary(2, 0, 3) === "2 working" && HD.progressSummary(0, 0, 3) === "3 done" && HD.progressSummary(0, 0, 0) === "Nothing running")

for (const rel of ["services/TimelineService.qml", "modules/TimelineDrawer.qml", "modules/herdr/HerdrDetailCard.qml", "modules/herdr/HerdrHeader.qml"]) {
    const src = readFileSync(join(root, rel), "utf8")
    ok(`${rel} <= 350 lines`, src.split("\n").length <= 350, src.split("\n").length)
    ok(`${rel} zero hex & literal font sizes`, !/#[0-9A-Fa-f]{3,8}\b/.test(src) && !/font\.pixelSize\s*:\s*\d/.test(src))
}

console.log(`timeline-check: ${pass}/${pass} checks passed`)
