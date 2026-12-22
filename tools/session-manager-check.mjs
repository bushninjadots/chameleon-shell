#!/usr/bin/env node
// session-manager-check — tests tools/session-manager.py (list/delete/bad args) and SessionService.qml hygiene.
import assert from "node:assert/strict"
import { mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs"
import { spawnSync } from "node:child_process"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { fileURLToPath } from "node:url"

const root = fileURLToPath(new URL("..", import.meta.url))
const script = join(root, "tools/session-manager.py")
const dir = mkdtempSync(join(tmpdir(), "session-check-"))
let pass = 0
function ok(name, cond, detail) { assert.ok(cond, name + (detail !== undefined ? " :: " + JSON.stringify(detail) : "")); pass++ }

try {
    const env = { ...process.env, CHAMELEON_STATE_DIR: dir }
    let r = spawnSync("python3", [script, "list"], { env, encoding: "utf8" })
    ok("empty list returns []", r.status === 0 && JSON.parse(r.stdout).length === 0)

    writeFileSync(join(dir, "sessions.json"), JSON.stringify({
        version: 1,
        sessions: [{ id: "work", name: "Work", userSaved: true, groups: [{ workspace: 1, apps: [{ name: "kitty", class: "kitty", cmd: "kitty" }] }] }]
    }))
    r = spawnSync("python3", [script, "list"], { env, encoding: "utf8" })
    ok("list reads saved session", r.status === 0 && JSON.parse(r.stdout)[0].id === "work")

    r = spawnSync("python3", [script, "delete", "work"], { env, encoding: "utf8" })
    ok("delete removes saved session", r.status === 0 && JSON.parse(r.stdout).ok === true)

    r = spawnSync("python3", [script, "list"], { env, encoding: "utf8" })
    ok("list empty after delete", r.status === 0 && JSON.parse(r.stdout).length === 0)

    r = spawnSync("python3", [script, "save", "   "], { env, encoding: "utf8" })
    ok("empty session name rejected", r.status === 2 && JSON.parse(r.stdout).ok === false)

    const log = join(dir, "calls")
    writeFileSync(join(dir, "hyprctl"), '#!/bin/sh\nif [ "$1" = clients ]; then echo "[]"; exit 0; fi\necho "$@" >> "$LOG"\nexit "$RC"\n', { mode: 0o700 })
    writeFileSync(join(dir, "sample"), "#!/bin/sh\nexit 1\n", { mode: 0o700 })
    const app = { class: "sample", cmd: "sample" }
    const restore = (groups, rc="0") => {
        writeFileSync(join(dir, "sessions.json"), JSON.stringify({version:1, sessions:[null,{id:"test",groups}]}))
        const result = spawnSync("python3", [script,"restore","test"],
            {env:{...env, PATH:dir+":"+env.PATH, LOG:log, RC:rc}, encoding:"utf8"})
        return JSON.parse(result.stdout)
    }
    ok("reject malformed session", !restore({}).ok)
    const groups = [null, ...[0,-1,true,1.5,"2"].map(workspace => ({workspace,apps:[app]})),
        {workspace:1,apps:{}}, {workspace:2,apps:[null, {...app,cmd:[]}, {...app,cmd:"sample --bad"},
            {...app,cmd:"sample; exit"}, {class:"wrong",cmd:"sample"}, {class:"chameleon-test-absent-app",cmd:"chameleon-test-absent-app"}, app]}]
    const restored = restore(groups)
    assert.deepEqual(restored.launched, ["sample"])
    assert.equal(restored.skipped.length, 13)
    assert.equal(readFileSync(log,"utf8").trim(), `dispatch hl.dsp.exec_cmd("${join(dir,"sample")}", { workspace = "2 silent" })`)
    ok("failed dispatch is skipped", restore([{workspace:1,apps:[app]}],"1").launched.length === 0)

    const svc = readFileSync(join(root, "services/SessionService.qml"), "utf8")
    ok("SessionService <= 350 lines & zero sh -c", svc.split("\n").length <= 350 && !/["']sh["']\s*,\s*["']-c["']/.test(svc))
} finally {
    rmSync(dir, { recursive: true, force: true })
}

console.log(`session-manager-check: ${pass}/${pass} checks passed`)
