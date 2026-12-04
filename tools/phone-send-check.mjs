#!/usr/bin/env node
// phone-send-check — services/phone/PhoneSendLogic.js. Run: node tools/phone-send-check.mjs
import assert from "node:assert/strict"
import { readFileSync } from "node:fs"
import vm from "node:vm"

const src = readFileSync(new URL("../services/phone/PhoneSendLogic.js", import.meta.url), "utf8")
    .replace(/^\.pragma library\s*$/m, "")
const L = {}
vm.runInNewContext(src + "\n;L.filePath = filePath; L.itemPayload = itemPayload; L.buildCommand = buildCommand; L.stdinFor = stdinFor; L.resultForExit = resultForExit", { L })
let n = 0
const ok = (c, m) => { assert.ok(c, m); n++ }

ok(L.filePath("file:///tmp/a%20b.png") === "/tmp/a b.png", "file URI decodes")
ok(JSON.stringify(L.itemPayload({ kind: "file", value: "file:///tmp/a%20b.png" }))
    === JSON.stringify({ kind: "files", paths: ["/tmp/a b.png"] }), "file item -> file payload")
ok(JSON.stringify(L.itemPayload({ kind: "link", value: "https://a.b/?x=1&y=2#z" }))
    === JSON.stringify({ kind: "text", text: "https://a.b/?x=1&y=2#z" }), "link item -> text payload")
ok(L.itemPayload({ kind: "text", value: "note" }).kind === "text", "text item -> text payload")
ok(L.buildCommand("localgo", "Pixel 9", { kind: "files", paths: ["/tmp/a b.png"] }).join("|")
    === "/usr/bin/timeout|45|localgo|send|--to|Pixel 9|--timeout|45|/tmp/a b.png", "files argv")
ok(L.buildCommand("localgo", "Pixel 9", { kind: "text", text: "a&b" }).join("|")
    === "/usr/bin/timeout|45|localgo|send|--to|Pixel 9|--timeout|45|--stdin", "text argv")
ok(L.stdinFor({ kind: "text", text: "a&b" }) === "a&b" && L.stdinFor({ kind: "files", paths: [] }) === "", "stdin only for text")
ok(L.resultForExit(124) === "timeout" && L.resultForExit(0) === "ok" && L.resultForExit(1) === "failed", "exit mapping")
ok(L.resultForExit(127) === "missing", "missing CLI maps to missing")
console.log("phone-send-check: " + n + " checks passed")
