#!/usr/bin/env node
// notes-service-check — services/NotesService.qml in an isolated offscreen Quickshell (fake HOME, CHAMELEON_STATE_DIR
// in a temp dir; mock notify-send): old files load unchanged, a corrupt file is never overwritten, edits made before the
// load are merged, the 500 cap never drops a to-do, reminders fire once, plain dated lines go to TimeService.
// Run: node tools/notes-service-check.mjs
import assert from "node:assert/strict"
import { chmodSync, existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, symlinkSync, writeFileSync } from "node:fs"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { spawn, spawnSync } from "node:child_process"
import { fileURLToPath } from "node:url"

const root = fileURLToPath(new URL("..", import.meta.url))
const qsBin = ["quickshell", "qs"].find(cmd => spawnSync(cmd, ["--version"], { stdio: "ignore" }).status === 0)
if (!qsBin) { console.error("[!] quickshell/qs not found"); process.exit(3) }

// start: QML run once NotesService has loaded; then wait ms and run verify (QML; call root.fail(msg) on a problem)
function runShell(name, { notesJson, start, verify, wait = 700, early = "" }) {
    return new Promise((resolve, reject) => {
        const dir = mkdtempSync(join(tmpdir(), "cham-notes-svc-"))
        const homeDir = join(dir, "home"), binDir = join(dir, "bin"), runDir = join(dir, "run")
        const shellDir = join(dir, "shell"), stateDir = join(dir, "state"), notifyLog = join(dir, "notify.log")
        for (const d of [join(homeDir, ".config"), join(homeDir, ".cache"), binDir, runDir, shellDir]) mkdirSync(d, { recursive: true })
        if (notesJson !== undefined) { mkdirSync(stateDir, { recursive: true }); writeFileSync(join(stateDir, "notes.json"), notesJson) }
        mkdirSync(join(shellDir, "services"))
        for (const f of ["NotesService.qml", "TimeService.qml", "notes", "time"]) symlinkSync(join(root, "services", f), join(shellDir, "services", f))
        writeFileSync(join(binDir, "notify-send"), "#!/usr/bin/env bash\nprintf '%s|' \"$@\" >> " + JSON.stringify(notifyLog) + "\necho >> " + JSON.stringify(notifyLog) + "\n")
        chmodSync(join(binDir, "notify-send"), 0o755)
        writeFileSync(join(shellDir, "shell.qml"), `import QtQuick
import Quickshell
import "services"

ShellRoot {
    id: root
    property bool started: false
    function fail(m) { console.log("CHECK_FAIL " + m); Qt.quit() }
    Component.onCompleted: { ${early} poll.start() }
    Timer {
        id: poll
        interval: 25; repeat: true
        onTriggered: {
            if (!NotesService._loaded) return
            stop()
            ${start}
            later.start()
        }
    }
    Timer {
        id: later
        interval: ${wait}
        onTriggered: { ${verify}; console.log("CHECK_PASS"); Qt.quit() }
    }
}
`)
        const env = { ...process.env, HOME: homeDir, XDG_CONFIG_HOME: join(homeDir, ".config"), XDG_CACHE_HOME: join(homeDir, ".cache"),
            XDG_RUNTIME_DIR: runDir, QT_QPA_PLATFORM: "offscreen", CHAMELEON_STATE_DIR: stateDir, PATH: binDir + ":" + (process.env.PATH || "") }
        delete env.WAYLAND_DISPLAY
        delete env.DBUS_SESSION_BUS_ADDRESS
        const proc = spawn(qsBin, ["--no-color", "-p", shellDir], { env })
        let out = ""
        proc.stdout.on("data", d => { out += d })
        proc.stderr.on("data", d => { out += d })
        const timer = setTimeout(() => proc.kill("SIGKILL"), 10000)
        proc.on("close", code => {
            clearTimeout(timer)
            const lines = out.split(/\r?\n/)
            const bad = lines.filter(l => /\b(ERROR|WARN|FATAL)\b|TypeError|ReferenceError|SyntaxError|CHECK_FAIL/.test(l))
            const read = f => existsSync(join(stateDir, f)) ? readFileSync(join(stateDir, f), "utf8") : null
            const res = { notes: read("notes.json"), time: existsSync(join(homeDir, ".local/state/chameleon/time.json")) ? readFileSync(join(homeDir, ".local/state/chameleon/time.json"), "utf8") : null,
                notify: existsSync(notifyLog) ? readFileSync(notifyLog, "utf8") : "" }
            rmSync(dir, { recursive: true, force: true })
            if (code !== 0 || bad.length || !lines.some(l => l.includes("CHECK_PASS"))) reject(new Error(name + ": code=" + code + " " + ([...new Set(bad)].slice(0, 8).join(" ; ") || out.slice(-2000))))
            else resolve(res)
        })
    })
}

let passed = 0
async function check(name, opts, after) {
    const res = await runShell(name, opts)
    if (after) after(res)
    passed++
    console.log("PASS " + name)
}

const OLD = JSON.stringify({ version: 1, notes: [
    { id: "n_1", text: "old pinned done", pinned: true, done: true, updatedAt: 20 },
    { id: "n_2", text: "old plain", pinned: false, done: false, updatedAt: 10 }] }, null, 2) + "\n"

await check("old-file-loads-and-keeps-items", {
    notesJson: OLD,
    start: `
        const it = NotesService.items
        if (it.length !== 2 || it[0].id !== "n_1" || it[0].kind !== "scratch" || !it[0].done || !it[0].pinned) root.fail("old items: " + JSON.stringify(it))
        const r = NotesService.capture("[] buy milk", "line")
        if (!r.ok || r.message !== "SAVED · TODO") root.fail("capture: " + JSON.stringify(r))
        if (NotesService.openTodos !== 1) root.fail("openTodos=" + NotesService.openTodos)
        const id = NotesService.add("note", "Trip plan", "", 0)
        NotesService.update(id, { body: "pack light" })
        if (NotesService.update("n_2", { text: "   " }) || NotesService.update("n_2", { text: "old plain" })) root.fail("empty or unchanged update applied")
        NotesService.togglePin("n_2")
        NotesService.setKind("n_2", "todo")
        if (NotesService.openTodos !== 2) root.fail("openTodos after setKind=" + NotesService.openTodos)`,
    verify: `if (NotesService.ofKind("note").length !== 1) root.fail("ofKind note")`
}, res => {
    const j = JSON.parse(res.notes)
    assert.equal(j.notes.length, 4)
    const byId = Object.fromEntries(j.notes.map(n => [n.id, n]))
    assert.equal(byId.n_1.done, true)
    assert.equal(byId.n_1.text, "old pinned done")
    assert.equal(byId.n_2.kind, "todo")
    assert.equal(byId.n_2.pinned, true)
    const note = j.notes.find(n => n.kind === "note")
    assert.equal(note.body, "pack light")
    assert.ok(j.notes.some(n => n.kind === "todo" && n.text === "buy milk"))
})

await check("corrupt-file-is-never-overwritten", {
    notesJson: "{ not json",
    start: `
        if (NotesService.items.length !== 0) root.fail("items from a corrupt file")
        if (NotesService.saveError === "") root.fail("no saveError for a corrupt file")
        if (NotesService.add("scratch", "typed after a bad load", "", 0) !== "") root.fail("add reported success on a corrupt file")
        const r = NotesService.capture("[] typed after a bad load", "line")
        if (r.ok || r.message !== "[!] " + NotesService.saveError) root.fail("capture on a corrupt file: " + JSON.stringify(r))
        if (NotesService.items.length !== 0) root.fail("refused edits still listed")`,
    verify: `if (NotesService.saveError === "") root.fail("saveError cleared")`
}, res => assert.equal(res.notes, "{ not json"))

await check("corrupt-file-keeps-early-edit-in-memory-only", {
    notesJson: "{ not json",
    early: `NotesService.add("scratch", "typed before a bad load", "", 0);`,
    start: `if (NotesService.items.length !== 1) root.fail("early edit dropped: " + NotesService.items.length)`,
    verify: ""
}, res => assert.equal(res.notes, "{ not json"))

await check("missing-file-early-edit-is-written", {
    early: `NotesService.add("scratch", "before the load", "", 0);`,
    start: "",
    verify: `if (NotesService.items.length !== 1) root.fail("items=" + NotesService.items.length)`
}, res => {
    const j = JSON.parse(res.notes)
    assert.equal(j.notes.length, 1)
    assert.equal(j.notes[0].text, "before the load")
})

await check("early-edit-merges-with-file", {
    notesJson: OLD,
    early: `if (NotesService._loaded) root.fail("loaded before the early edit"); NotesService.add("todo", "early todo", "", 0);`,
    start: "",
    verify: `if (NotesService.items.length !== 3) root.fail("items=" + NotesService.items.length)`
}, res => {
    const j = JSON.parse(res.notes)
    assert.deepEqual(j.notes.map(n => n.text).sort(), ["early todo", "old pinned done", "old plain"])
})

const many = (n, kind, done) => Array.from({ length: n }, (_, i) => ({ id: "c_" + i, text: "item " + i, kind, done, updatedAt: 1000 + i }))
await check("cap-refuses-instead-of-dropping-todos", {
    notesJson: JSON.stringify({ version: 1, notes: many(500, "todo", false) }),
    start: `
        const id = NotesService.add("scratch", "one too many", "", 0)
        if (id !== "") root.fail("add over the cap returned " + id)
        if (NotesService.items.length !== 500) root.fail("items=" + NotesService.items.length)
        if (NotesService.saveError !== "NOTES FULL") root.fail("saveError=" + NotesService.saveError)
        const r = NotesService.capture("one more", "line")
        if (r.ok || r.message.indexOf("[!]") !== 0) root.fail("capture over the cap: " + JSON.stringify(r))`,
    verify: ""
}, res => assert.equal(JSON.parse(res.notes).notes.length, 500))

await check("cap-prunes-oldest-done-scratch", {
    notesJson: JSON.stringify({ version: 1, notes: many(500, "scratch", true) }),
    start: `
        if (NotesService.add("todo", "fits", "", 0) === "") root.fail("add refused")
        if (NotesService.saveError !== "") root.fail("saveError=" + NotesService.saveError)`,
    verify: ""
}, res => {
    const j = JSON.parse(res.notes)
    assert.equal(j.notes.length, 500)
    assert.ok(!j.notes.some(n => n.id === "c_0"), "oldest done scratch line pruned")
    assert.ok(j.notes.some(n => n.text === "fits"))
})

await check("reminders-fire-once-and-skip-done", {
    notesJson: OLD,
    start: `
        NotesService.add("todo", "ring the dentist", "", Date.now() + 300)
        const quiet = NotesService.add("todo", "already done", "", Date.now() + 300)
        NotesService.toggleDone(quiet)`,
    wait: 1200,
    verify: `
        const n = NotesService.items.find(x => x.text === "ring the dentist")
        if (!n || !n.fired) root.fail("reminder not marked fired")`
}, res => {
    const lines = res.notify.trim().split("\n").filter(Boolean)
    assert.equal(lines.length, 1, "one notification: " + res.notify)
    assert.ok(lines[0].startsWith("-u|critical|-a|Chameleon|"), lines[0])
    assert.ok(lines[0].includes("ring the dentist"))
    assert.equal(JSON.parse(res.notes).notes.find(n => n.text === "ring the dentist").fired, true)
})

await check("capture-routes-plain-dated-lines-to-time", {
    notesJson: OLD,
    start: `
        const r = NotesService.capture("dentist @tomorrow", "line")
        if (!r.ok || r.message.indexOf("SAVED FOR ") !== 0) root.fail("capture: " + JSON.stringify(r))
        if (NotesService.items.length !== 2) root.fail("plain dated line went into notes.json")
        if (TimeService.notes.length !== 1) root.fail("TimeService.notes=" + TimeService.notes.length)
        const d = NotesService.capture("[] pay rent @tomorrow", "line")
        if (!d.ok || NotesService.items.length !== 3) root.fail("dated todo: " + JSON.stringify(d))
        const day = TimeService.notes[0].day
        if (NotesService.days[day] !== true) root.fail("days missing " + day)
        if (NotesService.onDay(day).length !== 1) root.fail("onDay=" + NotesService.onDay(day).length)
        const e = NotesService.capture("   ", "line")
        if (e.ok) root.fail("empty capture ok")`,
    verify: ""
}, res => {
    assert.equal(JSON.parse(res.time).notes[0].text, "dentist")
    assert.equal(JSON.parse(res.notes).notes.length, 3)
})

console.log("notes-service-check: " + passed + " passed")
