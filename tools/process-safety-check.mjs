#!/usr/bin/env node
import assert from "node:assert/strict"
import { readFileSync } from "node:fs"
import { spawn, spawnSync } from "node:child_process"
import vm from "node:vm"
import { once } from "node:events"
const parser = new URL("../services/procs/ProcessParse.js", import.meta.url)
const script = new URL("./proc-list.sh", import.meta.url)
const ctx = vm.createContext({})
vm.runInContext(readFileSync(parser, "utf8").replace(/^\.pragma library\s*$/m, ""), ctx)
for (const pid of [0, 1, -1, 2.5, NaN, Infinity, 2147483648, 42]) {
    assert.equal(ctx.canKill(pid, 42), false, String(pid))
}
assert.equal(ctx.canKill(43, 42), true)
assert.equal(ctx.canKill(43, 0), false)
for (const pid of [true, [43], "043", "43junk", "4e1", " 43"]) assert.equal(ctx.canKill(pid, 42), false)
for (const self of [0, 1, 2.5, Infinity, 2147483648]) assert.equal(ctx.canKill(43, self), false)
for (const pid of ["43junk", "043", "2147483648", "4e1"]) assert.equal(ctx.parseProcesses(`${pid}\t1\t0\t0\t1024\tS\ttest`).length, 0)
assert.equal(ctx.parseProcesses("43\t1\t0\t0\t1024\tS\ttest")[0].pid, 43)
for (const pid of ["43junk", "043", "4e1", " 43", true, [43]]) assert.equal(ctx.canKill(pid, 42), false)
for (const self of [NaN, Infinity, 2.5, 2147483648]) assert.equal(ctx.canKill(43, self), false)
for (const pid of ["43junk", "043", "2147483648"]) assert.equal(ctx.parseProcesses(`${pid}\t1\t0\t0\t1024\tS\ttest`).length, 0)
assert.equal(ctx.parseProcesses("43\t1\t0\t0\t1024\tS\ttest")[0].pid, 43)
assert.equal(spawnSync("bash", ["-n", script.pathname]).status, 0)
for (const pid of ["0", "1", "-1", "2.5", "0002", "2147483648", "abc"]) {
    const result = spawnSync("bash", [script.pathname, "kill", "TERM", pid], {encoding: "utf8"})
    assert.equal(result.status, 2, pid)
    assert.match(result.stderr, /Refusing unsafe PID/)
}

assert.equal(ctx.parseProcesses("43\t1\t0\t0\t1024\tS\ttest\targ\t12345")[0].identity, "12345")
assert.equal(ctx.parseProcesses("43\t1\t0\t0\t1024\tS\ttest\targ\t-")[0].identity, "")
// The only signal target is a child created by this test, never a desktop process.
const child = spawn(process.execPath, ["-e", "setInterval(() => {}, 1000)"], {stdio: "ignore"})
const exited = once(child, "exit")
try {
    await once(child, "spawn")
    const pid = String(child.pid)
    const stat = readFileSync("/proc/" + pid + "/stat", "utf8")
    const ticks = stat.slice(stat.lastIndexOf(")") + 2).trim().split(/\s+/)[19]
    const run = (sig, token) => spawnSync("bash", [script.pathname, "kill", sig, pid, token], {encoding: "utf8", timeout: 5000})
    for (const [sig, token] of [["TERM", ""], ["TERM", String(BigInt(ticks) + 1n)], ["HUP", ticks]]) {
        const r = run(sig, token)
        assert.equal(r.status, 2, sig + ":" + token)
        assert.equal(process.kill(child.pid, 0), true)
    }
    const capability = spawnSync("python3", ["-I", "-c", "import os,signal; assert hasattr(signal,'pidfd_send_signal'); fd=os.pidfd_open(os.getpid()); os.close(fd)"])
    if (capability.status === 0) {
        const r = run("TERM", ticks)
        assert.equal(r.status, 0, r.stderr)
        const timer = setTimeout(() => child.kill("SIGKILL"), 3000)
        try { const [, sig] = await exited; assert.equal(sig, "SIGTERM") }
        finally { clearTimeout(timer) }
    } else {
        const r = run("TERM", ticks)
        assert.equal(r.status, 2, "Unavailable pidfd must fail closed")
        console.log("SKIP live delivery: pidfd unsupported; refusal verified")
    }
} finally {
    if (child.exitCode === null && child.signalCode === null) child.kill()
}

console.log("process-safety-check: passed")
