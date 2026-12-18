import assert from "node:assert/strict"
import { readFileSync, chmodSync, mkdtempSync, rmSync, statSync, symlinkSync, writeFileSync } from "node:fs"
import { spawn, spawnSync } from "node:child_process"
import { tmpdir } from "node:os"
import { join } from "node:path"
const base = mkdtempSync(join(tmpdir(), "preview-check-"))
const dir = join(base, "chameleon-preview-" + process.getuid())
const stop = () => spawnSync("bash", [new URL("preview.sh", import.meta.url).pathname, "stop"],
    {env:{...process.env, XDG_RUNTIME_DIR:base}, encoding:"utf8"})
const child = spawn("sleep", ["20"])
try {
    assert.equal(stop().status, 0)
    assert.equal(statSync(dir).mode & 0o777, 0o700)
    writeFileSync(join(dir,"shell.pid"), child.pid + " 0\n")
    assert.equal(stop().status, 0)
    await new Promise(resolve => setTimeout(resolve, 100))
    assert.equal(child.signalCode, null)
    const start = readFileSync("/proc/" + child.pid + "/stat","utf8").split(") ")[1].split(" ")[19]
    writeFileSync(join(dir,"shell.pid"), child.pid + " " + start + "\n")
    assert.equal(stop().status, 0)
    await new Promise(resolve => child.once("exit", resolve))
    assert.equal(child.signalCode, "SIGTERM")
    chmodSync(dir, 0o755)
    assert.equal(stop().status, 1)
    rmSync(dir, {recursive:true})
    symlinkSync(base,dir)
    assert.equal(stop().status, 1)
} finally {
    child.kill()
    rmSync(base, {recursive:true,force:true})
}
console.log("preview-safety-check passed")
