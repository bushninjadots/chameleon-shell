#!/usr/bin/env node
// state-journal-check — a change to several settings files survives a crash whole: the next start finds either the complete old
// settings or the complete new ones, never a mix. services/state/SaveJournal.js on its own, then the real StateStore offscreen:
// cut off after every single file, and killed at random moments while it saves.
//   node tools/state-journal-check.mjs
import { createHash } from "node:crypto"
import { cpSync, existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs"
import { spawn } from "node:child_process"
import { cpus, tmpdir } from "node:os"
import { join } from "node:path"
import { fileURLToPath } from "node:url"
import { runInNewContext } from "node:vm"
import { hasProgram, skip } from "./check-env.mjs"

const root = fileURLToPath(new URL("..", import.meta.url)), dir = mkdtempSync(join(tmpdir(), "state-journal-"))
const names = ["theme", "geometry", "layout", "hud", "hypr"], md5 = s => createHash("md5").update(s).digest("hex")
let fails = 0
const ok = (name, good, got = "") => { console.log((good ? "ok   " : "FAIL ") + name + (good ? "" : "  got: " + JSON.stringify(got))); if (!good) fails++ }
const J = {}
runInNewContext(readFileSync(join(root, "services/state/SaveJournal.js"), "utf8").replace(/^\.pragma.*$/m, "") + "\n;Object.assign(J, { add, recover, retryText })", { J, JSON, Object, Array, String, Number })
const text = v => JSON.stringify({ version: 1, v, note: "señal " + v }, null, 2) + "\n"
const all = v => Object.fromEntries(names.map(n => [n, text(v)]))
try {
    const journal = J.add(null, all(2), all(1), {}, md5), saved = JSON.stringify(journal), plan = disk => J.recover(saved, disk, names, md5)
    ok("cut off before the first file: all five are left", Object.keys(plan(all(1)).left).length === 5)
    ok("cut off after two: the other three are left", Object.keys(plan({ ...all(1), theme: text(2), geometry: text(2) }).left).join() === "layout,hud,hypr")
    ok("all landed: nothing to do", plan(all(2)) === null)
    const journalText = JSON.stringify(journal) + "\n"
    const retry1 = J.retryText("", journalText), retry2 = J.retryText(retry1, journalText), retry3 = J.retryText(retry2, journalText)
    ok("a failed FileView journal write can be retried with a changed value", retry1 === journalText && retry2 !== retry1 && retry3 !== retry2 && JSON.parse(retry2).id === journal.id, [retry1.slice(-4), retry2.slice(-5), retry3.slice(-4)])
    ok("a file changed by someone else since: hands off", plan({ ...all(1), layout: text(7) }) === null)
    ok("an empty, broken or foreign journal is ignored", ["", "{}", "{ bro", "[]", '{"files":{"passwd":{"was":[],"text":"x"}}}', '{"files":{"theme":{}}}'].every(t => J.recover(t, all(1), names, md5) === null))
    const more = J.add(journal, { theme: text(3) }, { ...all(1), theme: text(2), geometry: text(2) }, { layout: 1, hud: 1, hypr: 1 }, md5)
    ok("an edit while files are left joins them", Object.keys(more.files).sort().join() === "hud,hypr,layout,theme" && more.files.theme.text === text(3) && more.id === 2, more)

    if (!hasProgram("quickshell")) { if (!fails) skip("quickshell is not installed (the journal cases passed)"); process.exit(1) }
    const qml = `import QtQuick
import Quickshell
import "state-src"
ShellRoot {
    id: root
    readonly property bool saving: Quickshell.env("SAVE") === "1"
    property int n: 0
    QtObject {
        id: host
        property int editGeneration: 0
        property bool safeMode: false
        property int schemaVersion: 1
        property string dir: Quickshell.shellDir + "/data"
        property var theme: ({}); property var geometry: ({}); property var layout: ({}); property var hud: ({}); property var hypr: ({})
        property bool loaded: false; property bool themeLoaded: false; property bool _hyprReady: false; property bool _geometryReady: false
        property var defaultTheme: ({}); property var defaultGeometry: ({}); property var defaultLayout: ({}); property var defaultHud: ({}); property var defaultHypr: ({})
        readonly property bool ready: loaded && themeLoaded && _hyprReady && _geometryReady && st.hudReady
        onReadyChanged: if (ready) { console.log("READY " + root.files.map(f => host[f].v).join(",")); if (root.saving) { root.n = host.theme.v; again.start() } else quit.start() }
        function parse(view, fallback) { const j = JSON.parse(view.text()); delete j.version; return j }
        function publishLoaded(file, next) { host[file] = next }
    }
    readonly property var files: ["theme", "geometry", "layout", "hud", "hypr"]
    StateStore { id: st; host: host; saveDebounceMs: 5 }
    Timer { id: again; interval: 12; repeat: true; onTriggered: if (!st.pendingWrites) { root.n++; for (const f of root.files) { host[f] = { v: root.n, note: "señal " + root.n + "x".repeat(20000) }; st.scheduleSave(f) } } }
    Timer { id: quit; interval: 250; onTriggered: Qt.quit() }
}
`
    function app(name, files, journalText) {
        const d = join(dir, name); mkdirSync(join(d, "data"), { recursive: true }); mkdirSync(join(d, "run"), { mode: 0o700 })
        cpSync(join(root, "services/state"), join(d, "state-src"), { recursive: true })
        const f = join(d, "state-src/StateStore.qml")
        writeFileSync(f, readFileSync(f, "utf8").replace("readonly property int saveDebounceMs: 200", "property int saveDebounceMs: 200"))   // more saves a second
        writeFileSync(join(d, "shell.qml"), qml)
        for (const n of names) writeFileSync(join(d, "data", n + ".json"), files[n])
        if (journalText) writeFileSync(join(d, "data/pending-save.json"), journalText)
        return d
    }
    const start = (d, save, killAfter) => new Promise(done => {
        const env = { ...process.env, QT_QPA_PLATFORM: "offscreen", QT_QUICK_BACKEND: "software", XDG_RUNTIME_DIR: join(d, "run"), HOME: d, SAVE: save ? "1" : "" }
        delete env.WAYLAND_DISPLAY; delete env.DBUS_SESSION_BUS_ADDRESS
        const p = spawn("quickshell", ["--no-color", "-n", "-p", d], { env }); let out = "", armed = false
        const timer = setTimeout(() => p.kill("SIGKILL"), 20000)
        const hear = c => { out += c; if (killAfter && !armed && out.includes("READY")) { armed = true; setTimeout(() => p.kill("SIGKILL"), killAfter) } }
        p.stdout.on("data", hear); p.stderr.on("data", hear)
        p.on("close", () => { clearTimeout(timer); done(out) })
    })
    const ready = out => out.match(/READY (\S+)/)?.[1], disk = d => names.map(n => JSON.parse(readFileSync(join(d, "data", n + ".json"), "utf8")).v).join()
    const left = d => { const f = join(d, "data/pending-save.json"); return existsSync(f) ? readFileSync(f, "utf8").trim() : "{}" }
    // The journal must be on disk before the first settings file is written, also when the last change was cleared from it a
    // moment ago: saves without a pause, and at every write the journal is read back from the disk.
    async function order() {
        const d = app("order", all(1)), store = join(d, "state-src/StateStore.qml"), shell = join(d, "shell.qml")
        const src = readFileSync(store, "utf8"), probe = src.replace("    function _write(batch) {\n", `    function _write(batch) {
        const v = Qt.createQmlObject('import Quickshell.Io; FileView { blockLoading: true; printErrors: false }', store)
        v.path = store.host.dir + "/pending-save.json"
        let doc = {}; try { doc = JSON.parse(v.text()) } catch (e) {}
        v.destroy()
        const held = Object.keys(batch).every(f => doc.files && doc.files[f] && doc.files[f].text === batch[f])
        console.log(held ? "JOURNAL-HELD" : "JOURNAL-MISSING")
`)
        writeFileSync(store, probe)
        writeFileSync(shell, qml.replace("saveDebounceMs: 5", "saveDebounceMs: 0").replace("interval: 12;", "interval: 1;"))
        const out = await start(d, true, 4000), held = (out.match(/JOURNAL-HELD/g) || []).length, missing = (out.match(/JOURNAL-MISSING/g) || []).length
        ok("the journal is on disk before every write (" + held + " held)", probe !== src && held > 20 && missing === 0, { held, missing, out: out.slice(-400) })
    }
    async function pool(jobs) { const q = jobs.slice(), out = []; await Promise.all(Array.from({ length: Math.min(4, cpus().length) }, async () => { while (q.length) out.push(await q.shift()()) })); return out }

    await pool([0, 1, 2, 3, 4, 5].map(k => async () => {
        const d = app("stage" + k, Object.fromEntries(names.map((n, i) => [n, text(i < k ? 2 : 1)])), saved), out = await start(d)
        ok("cut off after " + k + " of 5 files: the change is complete before anything reads it", ready(out) === "2,2,2,2,2" && disk(d) === "2,2,2,2,2" && left(d) === "{}", [ready(out), disk(d), left(d).slice(0, 200), out.slice(-600)])
    }).concat([
        async () => { const d = app("nojournal", all(1)), out = await start(d); ok("cut off before the journal: the old settings", ready(out) === "1,1,1,1,1" && disk(d) === "1,1,1,1,1", [ready(out), out.slice(-600)]) },
        async () => {
            const d = app("journal-failure", all(1))
            mkdirSync(join(d, "data/pending-save.json"))
            const out = await start(d, true)
            ok("a journal write failure never starts unjournalled settings writes", disk(d) === "1,1,1,1,1" && out.includes("settings journal write failed"), [disk(d), out.slice(-1000)])
        },
        async () => { const d = app("torn", all(1), saved.slice(0, 300)), out = await start(d); ok("a damaged journal: the old settings, and it is emptied", ready(out) === "1,1,1,1,1" && left(d) === "{}", [ready(out), left(d)]) },
        async () => { const mix = { ...all(1), hud: text(7) }, d = app("foreign", mix, saved), out = await start(d); ok("a file someone changed since: nothing is overwritten", ready(out) === "1,1,1,7,1" && disk(d) === "1,1,1,7,1" && left(d) === "{}", [ready(out), left(d)]) }
    ]))
    await order()
    let mixed = 0
    const kills = await pool(Array.from({ length: 12 }, (_, i) => async () => {
        const d = app("kill" + i, all(1)); await start(d, true, 150 + i * 37)
        const cut = disk(d); if (new Set(cut.split(",")).size > 1) mixed++
        return [cut, ready(await start(d)), disk(d), left(d)]
    }))
    const whole = kills.filter(k => k[1] && new Set(k[1].split(",")).size === 1 && k[1] === k[2] && k[3] === "{}")
    ok("killed 12 times while saving (" + mixed + " left a mix on disk): always whole after the next start", whole.length === 12, kills)
    ok("the saves really ran", kills.some(k => Number(k[2].split(",")[0]) > 3), kills)
} finally { rmSync(dir, { recursive: true, force: true }) }
process.exit(fails ? 1 : 0)
