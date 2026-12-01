#!/usr/bin/env node
// motion-check — pure motion rules in components/MotionText.js (docs/reviews/chameleon-inspiration-brief.md round 2:
// R1 decode labels, R3 snap line, R5 in-place status). Run: node tools/motion-check.mjs  (exit 1 on failure)
import { readFileSync } from "node:fs"
import { fileURLToPath } from "node:url"
import vm from "node:vm"

const root = fileURLToPath(new URL("..", import.meta.url))
const M = {}
vm.runInNewContext(readFileSync(root + "components/MotionText.js", "utf8").replace(/^\.pragma library\s*$/m, "")
    + "\n;Object.assign(M, { decodeFrame, decodeDurationMs, snapEdges, connectResult, wifiStatus })", { M, Math, String, Number })
let fails = 0
const ok = (n, c, got) => { if (!c) { fails++; console.log("FAIL " + n + (got === undefined ? "" : "  got: " + JSON.stringify(got))) } }
const zero = () => 0   // deterministic "random": always the first glyph

// R1 decode: resolves left to right, keeps separators, same length as the target at every frame
const T = "SYS.STATUS // LOAD"
ok("start: nothing resolved, separators kept", M.decodeFrame(T, 0, zero) === "AAA.AAAAAA // AAAA", M.decodeFrame(T, 0, zero))
ok("end: fully resolved", M.decodeFrame(T, M.decodeDurationMs(T), zero) === T)
ok("length never changes", [0, 50, 120, 300].every(t => M.decodeFrame(T, t, Math.random).length === T.length))
const mid = M.decodeFrame(T, M.decodeDurationMs(T) / 2, zero)
ok("midway: a resolved prefix, a scrambled tail", mid.startsWith("SYS") && mid.endsWith("AAAA"), mid)
ok("whole decode stays short (<= 420 ms)", M.decodeDurationMs("[!] SYS.STATUS // LOAD AND A VERY LONG LABEL") <= 420)
ok("empty text is instant", M.decodeDurationMs("") === 0 && M.decodeFrame("", 0, zero) === "")

// R3 snap line: the edge in the direction of travel leads, the other trails
const r = M.snapEdges(0, 20, 48, 68, 200)
ok("moving right: right edge leads", r.rightMs < r.leftMs && r.leftMs === 200, r)
const l = M.snapEdges(48, 68, 0, 20, 200)
ok("moving left: left edge leads", l.leftMs < l.rightMs && l.rightMs === 200, l)
ok("no move: no animation", M.snapEdges(0, 20, 0, 20, 200).leftMs === 0)

// R5 in-place status for the Wi-Fi row
// nmcli's exit code decides (NetworkService sets lastError right after clearing connectingSsid; the row reads it after)
ok("busy -> done, no error = ok", M.connectResult(true, false, "") === "ok")
ok("busy -> error = fail", M.connectResult(true, false, "Failed to connect") === "fail")
ok("still busy = no result", M.connectResult(true, true, "") === "")
ok("not a transition = no result", M.connectResult(false, false, "") === "")
const s = (o) => M.wifiStatus(Object.assign({ busy: false, active: false, signal: 62, result: "" }, o))
ok("busy shows a working mark in signal", s({ busy: true }).role === "signal" && s({ busy: true }).text.length > 0, s({ busy: true }))
ok("ok result shows OK in nominal", s({ result: "ok", active: true }).text === "OK" && s({ result: "ok" }).role === "nominal")
ok("fail result shows [!] FAIL in warning", s({ result: "fail" }).text === "[!] FAIL" && s({ result: "fail" }).role === "warning")
ok("rest: LINKED / signal %", s({ active: true }).text === "LINKED" && s({}).text === "62%", [s({ active: true }), s({})])

console.log(fails ? fails + " failing" : "all cases pass")
process.exit(fails ? 1 : 0)
