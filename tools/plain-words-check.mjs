#!/usr/bin/env node
// plain-words-check — what the panels make of names in capitals (components/PlainWords.js). Run: node tools/plain-words-check.mjs
import assert from "node:assert/strict"
import { readFileSync } from "node:fs"
import { runInNewContext } from "node:vm"

const say = runInNewContext(readFileSync(new URL("../components/PlainWords.js", import.meta.url), "utf8").replace(/^\.pragma library\s*/m, "") + "\n;say", { String, Object })
for (const [is, want] of [["ON THE EDGE", "On the edge"], ["BLUR ON · ANIMATED", "Blur on · Animated"], ["RELAY is a bar", "Relay is a bar"], ["25 CHANGED", "25 changed"],
    ["WI-FI", "Wi-Fi"], ["GPU AND CPU", "GPU and CPU"], ["HDMI-A-1", "HDMI-A-1"], ["SYS.CFG", "SYS.CFG"], ["Already plain", "Already plain"], ["ÚLTIMA VEZ", "Última vez"], ["", ""]])
    assert.equal(say(is), want)
assert.equal(say(undefined), ""); assert.equal(say(null), ""); assert.equal(say(42), "42")
console.log("plain-words-check: OK")
