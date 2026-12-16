#!/usr/bin/env node
import assert from "node:assert/strict"
import { readFileSync } from "node:fs"
import { spawnSync } from "node:child_process"
import vm from "node:vm"
const parser = new URL("../services/procs/ProcessParse.js", import.meta.url)
const script = new URL("./proc-list.sh", import.meta.url)
const ctx = vm.createContext({})
vm.runInContext(readFileSync(parser, "utf8").replace(/^\.pragma library\s*$/m, ""), ctx)
for (const pid of [0, 1, -1, 2.5, NaN, Infinity, 2147483648, 42]) {
    assert.equal(ctx.canKill(pid, 42), false, String(pid))
}
assert.equal(ctx.canKill(43, 42), true)
assert.equal(ctx.canKill(43, 0), false)
assert.equal(spawnSync("bash", ["-n", script.pathname]).status, 0)
for (const pid of ["0", "1", "-1", "2.5", "0002", "2147483648", "abc"]) {
    const result = spawnSync("bash", [script.pathname, "kill", "TERM", pid], {encoding: "utf8"})
    assert.equal(result.status, 2, pid)
    assert.match(result.stderr, /Refusing unsafe PID/)
}
console.log("process-safety-check: passed")
