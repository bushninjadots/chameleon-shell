#!/usr/bin/env node
// state-recovery-check — the ways back to working settings: tools/state-snapshot.sh on a setup whose files do not all
// exist yet, and services/state/TrialUndo.qml offscreen (a trial change left open by a crash is offered once, then gone).
import { cpSync, existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs"
import { spawnSync } from "node:child_process"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { fileURLToPath } from "node:url"
import { hasProgram, skip } from "./check-env.mjs"

const root = fileURLToPath(new URL("..", import.meta.url)), dir = mkdtempSync(join(tmpdir(), "state-recovery-"))
let fails = 0
const ok = (name, good, got = "") => { console.log((good ? "ok   " : "FAIL ") + name + (good ? "" : "  got: " + JSON.stringify(got))); if (!good) fails++ }
const names = ["theme", "geometry", "layout", "hud", "hypr"]
try {
    const st = join(dir, "state"), good = n => join(st, "snapshots/good-" + n)
    const snap = (...a) => { const r = spawnSync("bash", [join(root, "tools/state-snapshot.sh"), a[0], st, ...a.slice(1)], { encoding: "utf8" }); return { code: r.status, out: r.stdout + r.stderr } }
    const put = (n, o) => writeFileSync(join(st, n + ".json"), typeof o === "string" ? o : JSON.stringify(o))
    let r = snap("save"); ok("no settings folder yet: nothing to save, not a failure", r.code === 1, r)
    mkdirSync(st); r = snap("save"); ok("no settings file yet: nothing to save, not a failure", r.code === 1, r)
    put("layout", { textSize: "large" })
    r = snap("save", "boot"); ok("one settings file is enough for a snapshot", r.code === 0, r)
    ok("every domain is in it, untouched ones as defaults", names.every(n => existsSync(join(good(1), n + ".json"))) && readFileSync(join(good(1), "hud.json"), "utf8").trim() === "{}")
    r = snap("save"); ok("saving again changes nothing", r.code === 1 && !existsSync(good(2)), r)
    put("hud", { a: 1 }); put("layout", { textSize: "larger" })
    r = snap("read"); const doc = r.code === 0 ? JSON.parse(r.out) : {}
    ok("it reads back whole", names.every(n => doc[n]) && doc.layout.textSize === "large" && Object.keys(doc.hud).length === 0, r)
    put("theme", "{ broken"); r = snap("save"); ok("a broken file is still refused", r.code === 3 && !existsSync(good(2)), r)
    rmSync(join(st, "theme.json")); r = snap("restore")
    ok("offline restore puts it back", r.code === 0 && JSON.parse(readFileSync(join(st, "layout.json"), "utf8")).textSize === "large", r)

    if (!hasProgram("quickshell")) { if (!fails) skip("quickshell is not installed (the snapshot cases passed)"); process.exit(1) }
    const app = join(dir, "app"), run = join(dir, "run"), file = join(dir, "pending.json")
    mkdirSync(join(app, "services/state"), { recursive: true }); mkdirSync(run, { mode: 0o700 })
    cpSync(join(root, "services/state/TrialUndo.qml"), join(app, "services/state/TrialUndo.qml"))
    writeFileSync(join(app, "shell.qml"), `import QtQuick
import Quickshell
import "services/state"
ShellRoot {
    id: root
    property bool go: false
    TrialUndo { id: t; path: "${file}"; ready: root.go; onRecovered: json => console.log("RECOVERED " + (root.go ? "ready " : "early ") + (Array.isArray(JSON.parse(json).n) ? json : "no list")) }
    Timer { interval: 300; running: true; onTriggered: root.go = true }
    Timer { interval: 600; running: true; onTriggered: { const m = Quickshell.env("MODE"); if (m) t.hold({ n: [1] }); if (m === "keep") t.release() } }
    Timer { interval: 1000; running: true; onTriggered: Qt.quit() }
}
`)
    const env = { ...process.env, QT_QPA_PLATFORM: "offscreen", XDG_RUNTIME_DIR: run, HOME: dir }
    delete env.WAYLAND_DISPLAY
    const go = mode => { const q = spawnSync("timeout", ["20", "quickshell", "-n", "-p", app], { env: { ...env, MODE: mode }, encoding: "utf8" }); return ((q.stdout || "") + (q.stderr || "")).match(/RECOVERED .*/g) || [] }
    const held = () => existsSync(file) ? readFileSync(file, "utf8").trim() : "none"
    let got = go("hold"); ok("nothing to recover at first; an open trial is on disk", got.length === 0 && held() === '{"n":[1]}', [got, held()])
    got = go(""); ok("the next start gets it once, when settings are ready", got.length === 1 && got[0].startsWith("RECOVERED ready") && got[0].includes('{"n":[1]}'), got)
    ok("and it is gone from disk", held() === "{}", held())
    got = go("keep"); ok("a kept trial leaves nothing", got.length === 0 && held() === "{}", [got, held()])
    got = go(""); ok("so the start after it is quiet", got.length === 0, got)
    writeFileSync(file, "{ broken"); got = go(""); ok("a damaged file is ignored", got.length === 0, got)
} finally { rmSync(dir, { recursive: true, force: true }) }
process.exit(fails ? 1 : 0)
