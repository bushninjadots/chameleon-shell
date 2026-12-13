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

    const svc = readFileSync(join(root, "services/SessionService.qml"), "utf8")
    ok("SessionService <= 350 lines & zero sh -c", svc.split("\n").length <= 350 && !/["']sh["']\s*,\s*["']-c["']/.test(svc))
} finally {
    rmSync(dir, { recursive: true, force: true })
}

console.log(`session-manager-check: ${pass}/${pass} checks passed`)
