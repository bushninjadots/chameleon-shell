#!/usr/bin/env node
// notif-target-check — which window or app a clicked notification leads to (services/notify/NotifTarget.js), and what
// tools/record.sh hands the recorder for each choice. Run: node tools/notif-target-check.mjs
import assert from "node:assert/strict"
import { spawnSync } from "node:child_process"
import { chmodSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs"
import { tmpdir } from "node:os"
import { join } from "node:path"
import vm from "node:vm"

const read = p => readFileSync(new URL("../" + p, import.meta.url), "utf8")
const T = vm.createContext({})
vm.runInContext(read("services/notify/NotifTarget.js").replace(/^\.pragma.*$/gm, ""), T)
const addrs = (...a) => Array.from(T.windows(...a), w => w.address)

const clients = [
    { address: "0x1", class: "firefox", pid: 10, focusHistoryID: 3 },
    { address: "0x2", class: "firefox", pid: 10, focusHistoryID: 1 },
    { address: "0x3", class: "org.telegram.desktop", pid: 20, focusHistoryID: 0 },
    { address: "0x4", class: "kitty", pid: 30, focusHistoryID: 2 }
]
const entries = {
    "org.telegram.desktop": { id: "org.telegram.desktop", name: "Telegram", startupClass: "TelegramDesktop" },
    "code": { id: "code", name: "Visual Studio Code", startupClass: "Code" },
    "hidden": { id: "hidden", name: "Hidden", noDisplay: true }
}
assert.deepEqual(addrs(clients, { appName: "Firefox" }, null), ["0x2", "0x1"], "last used window first")
assert.deepEqual(addrs(clients, { appName: "x", desktopEntry: "org.telegram.desktop" }, null), ["0x3"])
assert.deepEqual(addrs(clients, { appName: "Telegram" }, T.entryFor(entries, { appName: "Telegram" })), ["0x3"], "by the app's shown name")
assert.deepEqual(addrs(clients, { appName: "whatever", pid: 30 }, null), ["0x4"], "by process")
assert.deepEqual(addrs(clients, { appName: "notify-send", pid: 999 }, null), [], "a script has no window")
assert.deepEqual(addrs(clients, { appName: "fire" }, null), [], "no guessing from part of a name")
assert.equal(T.entryFor(entries, { appName: "Visual Studio Code" }).id, "code")
assert.equal(T.entryFor(entries, { appName: "notify-send" }), null)
assert.equal(T.entryFor(entries, { appName: "" }), null)
assert.equal(T.entryFor(entries, { appName: "Hidden" }), null)
for (const l of ["Open", "Show message", "View", "Reply", "Abrir"]) assert.ok(T.opens("x", l), l)
for (const l of ["Mark as read", "Snooze", "Next", "Dismiss", "Viewed", "Verify", "Openly"]) assert.ok(!T.opens("x", l), l)
assert.ok(T.opens("default", ""))

// ── record.sh: a stand-in recorder writes down its arguments ──
const dir = mkdtempSync(join(tmpdir(), "rec-check-"))
try {
    const bin = (n, body) => { writeFileSync(join(dir, n), "#!/usr/bin/env bash\n" + body); chmodSync(join(dir, n), 0o755) }
    bin("gpu-screen-recorder", `printf '%s\\n' "$@" > "${dir}/args"\nfor f; do :; done\necho x > "$f"\ntrap 'exit 0' INT\nwhile :; do sleep 0.05; done\n`)
    bin("hyprctl", "echo '[]'\n")
    const env = { ...process.env, PATH: dir + ":" + process.env.PATH, XDG_RUNTIME_DIR: dir, CHAMELEON_RECORD_DIR: dir }
    const sh = (...a) => spawnSync("bash", [new URL("record.sh", import.meta.url).pathname, ...a], { env, encoding: "utf8" })
    const args = (...a) => {
        const r = sh("start", "screen", ...a)
        assert.equal(r.status, 0, r.stderr)
        const got = readFileSync(join(dir, "args"), "utf8").trim().split("\n")
        assert.equal(sh("stop").status, 0)
        return got.slice(2, -2).join(" ")
    }
    assert.equal(args(), "-f 60 -cursor yes -a default_output", "as before when nothing is chosen")
    assert.equal(args("--fps", "30", "--mic"), "-f 30 -cursor yes -a default_output|default_input")
    assert.equal(args("--fps", "120", "--no-sound", "--mic", "--no-cursor"), "-f 120 -cursor no -a default_input")
    assert.equal(args("--no-sound"), "-f 60 -cursor yes")
    assert.equal(sh("start", "screen", "--fps", "1;ls").status, 2)
    assert.equal(sh("start", "screen", "--nope").status, 2)
} finally { rmSync(dir, { recursive: true, force: true }) }
console.log("notif-target-check: ok")
