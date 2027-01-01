#!/usr/bin/env node
// state-save-check — StateStore must finish every save. FileView emits neither saved() nor saveFailed() when setText() gets
// the text it already holds, which once left a settings file marked "saving" for good: no later edit reached the disk.
// Runs the real StateStore.qml offscreen on a temp dir (needs quickshell; skipped without it).
import { chmodSync, cpSync, mkdirSync, mkdtempSync, readFileSync, readdirSync, rmSync, writeFileSync } from "node:fs"
import { spawnSync } from "node:child_process"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { fileURLToPath } from "node:url"
import { hasProgram, skip } from "./check-env.mjs"

if (!hasProgram("quickshell")) skip("Quickshell is not installed")
const root = fileURLToPath(new URL("..", import.meta.url)), dir = mkdtempSync(join(tmpdir(), "state-save-"))
const files = ["theme", "geometry", "layout", "hud", "hypr"]
let fails = 0
const check = (name, ok, got) => { console.log((ok ? "ok   " : "FAIL ") + name + (ok ? "" : "  got: " + JSON.stringify(got))); if (!ok) fails++ }
try {
    cpSync(join(root, "services/state"), join(dir, "state-src"), { recursive: true })
    mkdirSync(join(dir, "data")); mkdirSync(join(dir, "run"), { mode: 0o700 })
    for (const f of files) writeFileSync(join(dir, "data", f + ".json"), JSON.stringify({ version: 1, v: 0 }, null, 2) + "\n")
    writeFileSync(join(dir, "shell.qml"), `import QtQuick
import Quickshell
import Quickshell.Io
import "state-src"
ShellRoot {
    id: root
    property int step: 0
    property int waited: 0
    QtObject {
        id: host
        property int editGeneration: 0
        property bool safeMode: false
        property int schemaVersion: 1
        property string dir: Quickshell.shellDir + "/data"
        property var theme: ({ v: 0 }); property var geometry: ({ v: 0 }); property var layout: ({ v: 0 })
        property var hud: ({ v: 0 }); property var hypr: ({ v: 0 })
        property bool loaded: false; property bool themeLoaded: false; property bool _hyprReady: false
        property bool _hudReady: false; property bool hudLoaded: false; property bool _geometryReady: false; property bool geometryLoaded: false
        property var defaultTheme: ({}); property var defaultGeometry: ({}); property var defaultLayout: ({})
        property var defaultHud: ({}); property var defaultHypr: ({})
        function parse(view, fallback) { return JSON.parse(view.text()) }
        function publishLoaded(file, next) { host[file] = next }
    }
    StateStore { id: st; host: host }
    Process { id: mode; property string m; command: ["chmod", m, host.dir] }
    function set(v) { host.theme = { v: v }; st.scheduleSave("theme") }
    function note(k) { console.log("STEP " + k + " pending=" + st.pendingWrites) }
    Timer {
        interval: 700; running: true; repeat: true
        onTriggered: {
            // a busy machine finishes a save later than one step: wait for it, up to 4 s; a save that never ends still fails
            if ([1, 2, 9].includes(root.step) && st.pendingWrites && root.waited++ < 6) return
            root.waited = 0
            const s = root.step++
            if (s === 0) root.set(0)                                        // nothing changed: identical to the disk
            else if (s === 1) { root.note("same"); root.set(1) }
            else if (s === 2) { root.note("edit"); mode.m = "555"; mode.running = true }
            else if (s === 3) root.set(2)                                   // this write fails …
            else if (s === 4) { root.note("failed"); mode.m = "755"; mode.running = true }
            else if (s === 8) { root.note("retried"); root.set(3) }         // … and the built-in retry must land
            else if (s === 9) { root.note("after"); Qt.quit() }
        }
    }
}
`)
    const theme = () => JSON.parse(readFileSync(join(dir, "data/theme.json"), "utf8")).v
    const env = { ...process.env, QT_QPA_PLATFORM: "offscreen", XDG_RUNTIME_DIR: join(dir, "run"), HOME: dir }
    delete env.WAYLAND_DISPLAY
    const r = spawnSync("timeout", ["40", "quickshell", "-n", "-p", dir], { env, encoding: "utf8" })
    const out = (r.stdout || "") + (r.stderr || "")
    const pending = k => out.match(new RegExp("STEP " + k + " pending=(\\w+)"))?.[1]
    check("saving an unchanged file finishes", pending("same") === "false", pending("same") ?? out.slice(-800))
    check("the next edit finishes", pending("edit") === "false", pending("edit"))
    if (process.getuid?.() !== 0) check("a failed write stays pending", pending("failed") === "true", pending("failed"))
    else console.log("SKIP a failed write stays pending (root ignores the folder's read-only mode)")
    check("the retry finishes once the folder is writable", pending("retried") === "false", pending("retried"))
    check("edits after a failure reach the disk", pending("after") === "false" && theme() === 3, { pending: pending("after"), disk: theme() })

    // StateParser: the backup of a repaired file must hold the original, however soon the cleaned file is written
    const p = join(dir, "parser"), original = JSON.stringify({ version: 1, clockFormat: "HH:mm", wallBackdrop: "gone-option" })
    cpSync(join(root, "services/state"), join(p, "state-src"), { recursive: true })
    writeFileSync(join(p, "layout.json"), original)
    // a busy machine: any external copy starts late; alerts go nowhere
    mkdirSync(join(p, "bin"))
    writeFileSync(join(p, "bin/cp"), '#!/bin/sh\nsleep 0.3\nexec /bin/cp "$@"\n', { mode: 0o755 })
    writeFileSync(join(p, "bin/notify-send"), "#!/bin/sh\nexit 0\n", { mode: 0o755 })
    writeFileSync(join(p, "shell.qml"), `import QtQuick
import Quickshell
import Quickshell.Io
import "state-src"
import "state-src/StateHelpers.js" as H
ShellRoot {
    QtObject {
        id: host
        property int schemaVersion: 1
        property var layout: ({})
        function clone(o) { return H.clone(o) }
        function merge(a, b) { return H.merge(a, b) }
        function scheduleSave(file) {}
    }
    StateParser { id: parser }
    FileView {
        id: fv
        property string name: "layout"
        property bool done: false
        path: Quickshell.shellDir + "/layout.json"
        blockWrites: true
        onLoaded: {
            if (done) return
            done = true
            const next = parser.parse(fv, { clockFormat: "", wallBackdrop: "backdrop" }, host)
            fv.setText("overwritten")
            console.log("PARSED " + JSON.stringify(next))
            quit.start()
        }
    }
    Timer { id: quit; interval: 600; onTriggered: Qt.quit() }
}
`)
    const r2 = spawnSync("timeout", ["20", "quickshell", "-n", "-p", p], { env: { ...env, PATH: join(p, "bin") + ":" + env.PATH }, encoding: "utf8" })
    const out2 = (r2.stdout || "") + (r2.stderr || ""), copy = readdirSync(p).find(f => f.startsWith("layout.json.bad."))
    check("a bad value resets alone", out2.includes('PARSED {"clockFormat":"HH:mm","wallBackdrop":"backdrop"}'), out2.slice(-800))
    check("the backup holds the original file", copy && readFileSync(join(p, copy), "utf8") === original, copy && readFileSync(join(p, copy), "utf8"))
} finally {
    chmodSync(join(dir, "data"), 0o755)
    rmSync(dir, { recursive: true, force: true })
}
process.exit(fails ? 1 : 0)
