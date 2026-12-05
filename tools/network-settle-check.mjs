#!/usr/bin/env node
// Regression checks for NetworkService's Wi-Fi Process completion/settle fallback.
import assert from "node:assert/strict"
import { readFileSync } from "node:fs"

const source = readFileSync(new URL("../services/NetworkService.qml", import.meta.url), "utf8")
const complete = source.match(/function _completeWifiAction\(code, missingExitSignal\) \{([\s\S]*?)\n    \}/)?.[1] || ""
const runningChanged = source.match(/onRunningChanged: if \(!running[^\n]*\) \{([\s\S]*?)\n        \}/)?.[1] || ""
assert.match(complete, /if \(!wifiConnectProc\._requestKind\)/, "completed action must make duplicate completion a no-op")
assert.match(complete, /_requestId = 0/)
assert.match(complete, /_requestKind = ""/)
assert.match(complete, /_requestTarget = ""/)
assert.match(source, /onRunningChanged: if \(!running && _requestKind !== ""\)/, "settle timer must only start for a live action")
assert.match(runningChanged, /wifiActionSettleTimer\.restart\(\)/)
assert.match(source, /onExited: \(code\) => \{\s*wifiActionSettleTimer\.stop\(\)\s*root\._completeWifiAction\(code, false\)/)
assert.match(source, /interval: 1500[\s\S]*?root\._completeWifiAction\(-1, true\)/)
assert.match(complete, /missingExitSignal\s*\?\s*"Wi-Fi command stopped without an exit signal"/)
assert.match(complete, /if \(next\.kind === "disconnect"\) root\._startWifiDisconnect\(next\.target\)/)
assert.match(complete, /else root\._startWifiConnect\(next\)/)

// Model both signal orders: exit-before-runningChanged must not schedule recovery;
// runningChanged-before-exit must cancel the fallback and complete once.
const finish = state => {
    if (!state.kind) return { ...state, settling: false, fallback: false, completions: state.completions }
    return { ...state, kind: "", id: 0, target: "", settling: false, fallback: false, completions: state.completions + 1 }
}
const runningFalse = state => state.kind ? { ...state, settling: true, fallback: true } : state
let state = { kind: "disconnect", id: 0, target: "Home", settling: false, fallback: false, completions: 0 }
state = finish(state); state = runningFalse(state)
assert.equal(state.fallback, false, "exit-first success must not arm a duplicate timeout")
assert.equal(state.completions, 1)
state = { kind: "connect", id: 7, target: "Home", settling: false, fallback: false, completions: 0 }
state = runningFalse(state); state = finish(state)
assert.equal(state.fallback, false, "exit must cancel a previously armed fallback")
assert.equal(state.completions, 1)

console.log("Network settle lifecycle: success, failure/timeout guard, both signal orders, queue drain checks passed")
