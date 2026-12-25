#!/usr/bin/env node
// notes-service-check — services/NotesService.qml in an isolated offscreen Quickshell (fake HOME, CHAMELEON_STATE_DIR
// in a temp dir; mock notify-send): old files load unchanged, a corrupt file is never overwritten, edits made before the
// load are merged, the 500 cap never drops a to-do, reminders fire once, plain dated lines go to TimeService.
// Run: node tools/notes-service-check.mjs   (ONLY=<name part> runs one case; DBG=1 prints the shell's log)
import assert from "node:assert/strict"
import { chmodSync, existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, statSync, symlinkSync, writeFileSync } from "node:fs"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { spawn, spawnSync } from "node:child_process"
import { fileURLToPath } from "node:url"

const root = fileURLToPath(new URL("..", import.meta.url))
const qsBin = ["quickshell", "qs"].find(cmd => spawnSync(cmd, ["--version"], { stdio: "ignore" }).status === 0)
if (!qsBin) { console.error("[!] quickshell/qs not found"); process.exit(3) }

// start: QML run once NotesService has loaded; then wait ms and run verify (QML; call root.fail(msg) on a problem)
// ext.setText(s) writes notes.json from outside NotesService (another writer)
// prep(stateDir): runs before the shell starts (make files unreadable)
// readOnly: the state folder refuses writes. Root ignores folder permissions, so as root the shell starts without that privilege
// notify: what the mock notify-send does when it gets -A actions: "dismiss" (default: prints nothing, exit 0), "done" / "snooze"
// (prints that action name), "late-done" / "late-snooze" (the same after 1.2 s), "legacy" (an old notify-send without -A: exits 1 at once), "hang" (waits 30 s, then fails). Every call is logged to notify.log.
function runShell(name, { notesJson, padText, start, verify, wait = 700, early = "", prep, readOnly = false, allow, notify = "dismiss" }) {
    return new Promise((resolve, reject) => {
        const dir = mkdtempSync(join(tmpdir(), "cham-notes-svc-"))
        const homeDir = join(dir, "home"), binDir = join(dir, "bin"), runDir = join(dir, "run")
        const shellDir = join(dir, "shell"), stateDir = join(dir, "state"), notifyLog = join(dir, "notify.log")
        for (const d of [join(homeDir, ".config"), join(homeDir, ".cache"), binDir, runDir, shellDir]) mkdirSync(d, { recursive: true })
        if (notesJson !== undefined) { mkdirSync(stateDir, { recursive: true }); writeFileSync(join(stateDir, "notes.json"), notesJson) }
        if (padText !== undefined) { mkdirSync(stateDir, { recursive: true }); writeFileSync(join(stateDir, "notes-pad.txt"), padText) }
        if (prep) prep(stateDir)
        if (readOnly) chmodSync(stateDir, 0o555)
        mkdirSync(join(shellDir, "services"))
        for (const f of ["NotesService.qml", "TimeService.qml", "notes", "time"]) symlinkSync(join(root, "services", f), join(shellDir, "services", f))
        const act = notify === "done" || notify === "snooze" ? "echo " + notify : notify.startsWith("late-") ? "sleep 1.2; echo " + notify.slice(5) : notify === "legacy" ? "exit 1" : notify === "hang" ? "sleep 30; exit 1" : "true"
        writeFileSync(join(binDir, "notify-send"), "#!/usr/bin/env bash\nprintf '%s|' \"$@\" >> " + JSON.stringify(notifyLog) + "\necho >> " + JSON.stringify(notifyLog)
            + "\nfor a in \"$@\"; do [ \"$a\" = -A ] && { " + act + "; exit 0; }; done\n")
        chmodSync(join(binDir, "notify-send"), 0o755)
        writeFileSync(join(shellDir, "shell.qml"), `import QtQuick
import Quickshell
import Quickshell.Io
import "services"

ShellRoot {
    id: root
    property bool started: false
    function fail(m) { console.log("CHECK_FAIL " + m); Qt.quit() }
    Component.onDestruction: NotesService.flushNow()   // as shell.qml does
    Timer { id: mid; interval: 800; property var fn: null; onTriggered: if (fn) fn() }
    FileView { id: ext; path: Quickshell.env("CHAMELEON_STATE_DIR") + "/notes.json"; blockLoading: true; preload: false; printErrors: false }
    FileView { id: extPad; path: Quickshell.env("CHAMELEON_STATE_DIR") + "/notes-pad.txt"; blockLoading: true; preload: false; printErrors: false }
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
        const cmd = [qsBin, "--no-color", "-p", shellDir]
        if (readOnly && process.getuid?.() === 0) cmd.unshift("setpriv", "--bounding-set", "-dac_override")
        const proc = spawn(cmd[0], cmd.slice(1), { env })
        let out = ""
        proc.stdout.on("data", d => { out += d })
        proc.stderr.on("data", d => { out += d })
        const timer = setTimeout(() => proc.kill("SIGKILL"), 10000)
        proc.on("error", reject)
        proc.on("close", code => {
            clearTimeout(timer)
            const lines = out.split(/\r?\n/); if (process.env.DBG) console.log(out)
            const bad = lines.filter(l => /\b(ERROR|WARN|FATAL)\b|TypeError|ReferenceError|SyntaxError|CHECK_FAIL/.test(l) && !(allow && allow.test(l)))
            const read = f => existsSync(join(stateDir, f)) && statSync(join(stateDir, f)).isFile() ? readFileSync(join(stateDir, f), "utf8") : null
            const res = { notes: read("notes.json"), pad: read("notes-pad.txt"), time: existsSync(join(homeDir, ".local/state/chameleon/time.json")) ? readFileSync(join(homeDir, ".local/state/chameleon/time.json"), "utf8") : null,
                notify: existsSync(notifyLog) ? readFileSync(notifyLog, "utf8") : "" }
            if (existsSync(stateDir)) chmodSync(stateDir, 0o700)   // a read-only case: let rmSync in
            rmSync(dir, { recursive: true, force: true })
            if (code !== 0 || bad.length || !lines.some(l => l.includes("CHECK_PASS"))) reject(new Error(name + ": code=" + code + " " + ([...new Set(bad)].slice(0, 8).join(" ; ") || out.slice(-2000))))
            else resolve(res)
        })
    })
}

let passed = 0
async function check(name, opts, after) {
    if (process.env.ONLY && !name.includes(process.env.ONLY)) return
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

// actionable reminders: the toast carries Done and Snooze 10 min; the chosen action lands in notes.json
const DUE = `NotesService.add("todo", "ring the dentist", "", Date.now() + 300)`
const asked = res => {
    const lines = res.notify.trim().split("\n").filter(Boolean)
    assert.equal(lines.length, 1, "one notification per item: " + res.notify)
    assert.ok(lines[0].startsWith("-u|critical|-a|Chameleon|-A|done=") && lines[0].includes("|-A|snooze="), "Done and Snooze actions: " + lines[0])
    assert.ok(lines[0].includes("|Reminder|ring the dentist|"), "summary, then the item's text: " + lines[0])
    return JSON.parse(res.notes).notes.find(n => n.text === "ring the dentist")
}
await check("reminder-done-ticks-the-todo", { notesJson: OLD, notify: "done", start: DUE, wait: 1600,
    verify: `const n = NotesService.items.find(x => x.text === "ring the dentist"); if (!n || !n.done) root.fail("not ticked: " + JSON.stringify(n))` },
    res => { const n = asked(res); assert.equal(n.done, true); assert.equal(n.fired, true) })
await check("reminder-snooze-rearms-ten-minutes-on", { notesJson: OLD, notify: "snooze", start: DUE, wait: 1600,
    verify: `const n = NotesService.items.find(x => x.text === "ring the dentist")
        const d = n ? n.remindAt - Date.now() : 0
        if (!n || n.fired || n.done || d < 590000 || d > 600000) root.fail("not snoozed: " + JSON.stringify(n))` },
    res => { const n = asked(res); assert.equal(n.fired, false); assert.ok(!n.done) })
await check("reminder-dismiss-changes-nothing", { notesJson: OLD, notify: "dismiss", start: DUE, wait: 1600,
    verify: `const n = NotesService.items.find(x => x.text === "ring the dentist"); if (!n || !n.fired || n.done) root.fail("dismiss changed it: " + JSON.stringify(n))` },
    res => { const n = asked(res); assert.equal(n.fired, true); assert.ok(!n.done); assert.equal(n.remindAt > 0, true) })
await check("reminder-tagged-item-names-its-window", { notesJson: OLD, notify: "dismiss", wait: 1600,
    start: `NotesService.add("todo", "ring the dentist", "", Date.now() + 300, { app: "kitty", title: "build log", addr: "0xa" })`,
    verify: "" }, res => assert.ok(res.notify.includes("|Reminder \xb7 kitty \xb7 build log|ring the dentist|"), res.notify))
await check("reminder-done-marks-a-scratch-line", { notesJson: OLD, notify: "done", wait: 1600,
    start: `NotesService.add("scratch", "scratch ping", "", Date.now() + 300)`,
    verify: `const n = NotesService.items.find(x => x.text === "scratch ping"); if (!n || !n.done) root.fail("scratch line not marked done")` },
    () => {})
// an old notify-send (no -A): the plain toast still goes out, once, and the item is just fired
await check("reminder-degrades-to-a-plain-toast", { notesJson: OLD, notify: "legacy", start: DUE, wait: 1600,
    verify: `const n = NotesService.items.find(x => x.text === "ring the dentist"); if (!n || !n.fired || n.done) root.fail("legacy: " + JSON.stringify(n))` },
    res => {
        const lines = res.notify.trim().split("\n").filter(Boolean)
        assert.equal(lines.length, 2, "the action call, then the plain one: " + res.notify)
        assert.ok(lines[0].includes("|-A|") && !lines[1].includes("|-A|"), res.notify)
        assert.ok(lines[1].startsWith("-u|critical|-a|Chameleon|") && lines[1].includes("ring the dentist"), lines[1])
    })

// a refused change is said so, not silent: the store goes unreadable between the toast and the button
await check("reminder-refused-answer-says-so", { notesJson: OLD, notify: "done", wait: 1600,
    start: `${DUE}
        mid.fn = () => { NotesService._blocked = true }; mid.interval = 100; mid.start()`,
    verify: "" }, res => {
    const lines = res.notify.trim().split("\n").filter(Boolean)
    assert.equal(lines.length, 2, "the toast, then the refusal: " + res.notify)
    assert.ok(lines[1].includes("|[!] ") && lines[1].includes("Reminder"), lines[1])
})
// the watchdog: a toast nobody answers does not keep its process for ever, and the kill does not send the plain toast
await check("reminder-watchdog-ends-the-wait-without-a-second-toast", { notesJson: OLD, notify: "hang", wait: 1500,
    start: `const w = Qt.createQmlObject('import "services/notes"; ReminderToast { itemId: "w"; itemText: "wait"; title: "T"; watchdogMs: 300 }', root, Qt.resolvedUrl("shell.qml"))
        w.answered.connect(() => root.fail("a watchdog kill was answered"))
        mid.fn = w   // read back below: a toast that ended has destroyed itself (null)`,
    verify: `if (mid.fn) root.fail("the watchdog did not end the wait")` }, res => assert.equal(res.notify.trim().split("\n").filter(Boolean).length, 1, "one call, no fallback: " + res.notify))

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

const ABC = JSON.stringify({ version: 1, notes: [
    { id: "A", text: "alpha", kind: "todo", updatedAt: 30 }, { id: "B", text: "bravo", kind: "todo", updatedAt: 20 },
    { id: "C", text: "charlie", kind: "todo", updatedAt: 10 }] })
await check("tick-keeps-order", {
    notesJson: ABC,
    start: `
        if (!NotesService.toggleDone("A") || !NotesService.togglePin("C") || !NotesService.togglePin("C") || !NotesService.setKind("B", "scratch")) root.fail("toggle refused")
        const order = NotesService.items.map(n => n.id).join("")
        if (order !== "ABC") root.fail("order after ticks: " + order)`,
    verify: ""
}, res => {
    const j = JSON.parse(res.notes)
    assert.deepEqual(j.notes.map(n => n.id), ["A", "B", "C"])
    assert.equal(j.notes[0].done, true)
    assert.equal(j.notes[0].updatedAt, 30)
})

await check("over-cap-remove-and-tick-succeed", {
    notesJson: JSON.stringify({ version: 1, notes: many(501, "todo", false) }),
    start: `
        if (NotesService.items.length !== 501) root.fail("loaded " + NotesService.items.length + ", a to-do was dropped")
        if (!NotesService.toggleDone("c_5")) root.fail("tick over the cap refused")
        if (!NotesService.remove("c_0")) root.fail("remove over the cap refused")
        if (NotesService.saveError !== "") root.fail("saveError=" + NotesService.saveError)
        if (NotesService.add("scratch", "one more", "", 0) !== "") root.fail("add at the cap allowed")`,
    verify: ""
}, res => assert.equal(JSON.parse(res.notes).notes.length, 500))

await check("merge-after-load-prunes-done-scratch-only", {
    notesJson: JSON.stringify({ version: 1, notes: many(499, "todo", false).concat([{ id: "s_1", text: "done line", kind: "scratch", done: true, updatedAt: 1 }]) }),
    early: `NotesService.add("todo", "early one", "", 0); NotesService.add("todo", "early two", "", 0);`,
    start: `
        if (NotesService.items.length !== 501) root.fail("items=" + NotesService.items.length)
        if (NotesService.items.some(n => n.id === "s_1")) root.fail("done scratch line not pruned")`,
    verify: ""
}, res => {
    const j = JSON.parse(res.notes)
    assert.equal(j.notes.length, 501)
    assert.ok(j.notes.some(n => n.text === "early one") && j.notes.some(n => n.text === "early two"))
})

await check("id-less-items-get-ids-and-are-written", {
    notesJson: JSON.stringify({ version: 1, notes: [{ text: "no id at all" }, { id: "k", text: "kept" }, { id: "k", text: "same id" }] }),
    start: `if (NotesService.items.length !== 3) root.fail("items=" + NotesService.items.length)`,
    verify: ""
}, res => {
    const j = JSON.parse(res.notes)
    assert.equal(j.notes.length, 3)
    assert.equal(new Set(j.notes.map(n => n.id)).size, 3)
    assert.ok(j.notes.every(n => typeof n.id === "string" && n.id !== ""))
})

await check("teardown-flushes-pending-edit", {
    notesJson: OLD,
    start: `
        NotesService.update("n_2", { text: "edited right before quit" })
        NotesService.add("todo", "added right before quit", "", 0)
        console.log("CHECK_PASS"); Qt.quit(); return`,
    wait: 5000,
    verify: `root.fail("did not quit")`
}, res => {
    const j = JSON.parse(res.notes)
    assert.ok(j.notes.some(n => n.text === "edited right before quit"), res.notes)
    assert.ok(j.notes.some(n => n.text === "added right before quit"))
})

await check("external-change-reloads-when-clean", {
    notesJson: OLD,
    start: `
        const id = NotesService.add("todo", "ring", "", Date.now() + 150)
        // an outside writer with an older copy (ring not fired yet) plus a line of its own
        mid.fn = () => ext.setText(JSON.stringify({ version: 1, notes: NotesService.items.map(n => n.id === id ? Object.assign({}, n, { fired: false }) : n)
            .concat([{ id: "o", text: "from outside" }]) }))
        mid.start()`,
    wait: 2600,
    verify: `
        if (!NotesService.items.some(n => n.text === "from outside")) root.fail("outside edit not loaded: " + JSON.stringify(NotesService.items.map(n => n.text)))
        const r = NotesService.items.find(n => n.text === "ring")
        if (!r || !r.fired) root.fail("fired reminder re-armed")`
}, res => {
    assert.equal(res.notify.trim().split("\n").filter(Boolean).length, 1, "reminder sent once: " + res.notify)
    const disk = JSON.parse(res.notes).notes
    assert.ok(disk.some(n => n.text === "from outside"))
    assert.equal(disk.find(n => n.text === "ring").fired, true, "restored fired:true is written back to disk")
})

await check("external-change-while-dirty-keeps-ours", {
    notesJson: OLD,
    start: `
        NotesService.add("todo", "ours", "", 0)
        ext.setText(JSON.stringify({ version: 1, notes: [{ id: "x", text: "theirs" }] }))`,
    wait: 1500,
    verify: `if (!NotesService.items.some(n => n.text === "ours")) root.fail("our pending edit lost")`
}, res => {
    const j = JSON.parse(res.notes)
    assert.ok(j.notes.some(n => n.text === "ours"), "our save won: " + res.notes)
})

await check("day-notes-full-is-named", {
    notesJson: OLD,
    start: `
        for (let i = 0; i < 200; i++) TimeService.addNote(TimeService.dayKey(new Date()), "n" + i, "")
        const r = NotesService.capture("one more @tomorrow", "line")
        if (r.ok || r.message !== "[!] DAY NOTES FULL") root.fail("capture: " + JSON.stringify(r))
        if (TimeService.notes.length !== 200) root.fail("time notes=" + TimeService.notes.length)`,
    verify: ""
})

// ── scratchpad (notes-pad.txt) ──
await check("pad-loads-existing-file", {
    notesJson: OLD, padText: "line one\nline two\n",
    start: "", wait: 400,
    verify: `if (NotesService.padText !== "line one\\nline two\\n") root.fail("padText=" + JSON.stringify(NotesService.padText))`
}, res => assert.equal(res.pad, "line one\nline two\n"))

await check("pad-missing-file-is-empty-and-saves-debounced", {
    start: `
        if (NotesService.padText !== "") root.fail("padText not empty")
        NotesService.setPad("a")
        NotesService.setPad("abc")
        NotesService.setPad("abc typed\\nsecond line")
        mid.fn = () => { if (extPad.text() !== "") root.fail("pad written before the debounce: " + extPad.text()) }
        mid.interval = 300; mid.start()`,
    wait: 1800,
    verify: `extPad.reload(); if (extPad.text() !== "abc typed\\nsecond line") root.fail("pad not written: " + JSON.stringify(extPad.text()))`
}, res => assert.equal(res.pad, "abc typed\nsecond line"))

await check("pad-flushPad-writes-now", {
    notesJson: OLD, padText: "",
    start: `
        NotesService.setPad("saved by flush")
        NotesService.flushPad()`,
    wait: 350,
    verify: `extPad.reload(); if (extPad.text() !== "saved by flush") root.fail("flushPad did not write: " + JSON.stringify(extPad.text()))`
}, res => assert.equal(res.pad, "saved by flush"))

await check("pad-teardown-flushes-pending-text", {
    notesJson: OLD, padText: "",
    start: `
        NotesService.setPad("typed right before quit")
        console.log("CHECK_PASS"); Qt.quit(); return`,
    wait: 5000,
    verify: `root.fail("did not quit")`
}, res => assert.equal(res.pad, "typed right before quit"))

// typed before notes-pad.txt loaded: the file's text stays, the typed text goes after it on a new line
await check("pad-typed-before-load-is-kept", {
    padText: "from the file",
    early: `NotesService.setPad("typed early");`,
    start: "", wait: 1400,
    verify: `if (NotesService.padText !== "from the file\\ntyped early") root.fail("padText=" + JSON.stringify(NotesService.padText))`
}, res => assert.equal(res.pad, "from the file\ntyped early"))

await check("pad-typed-before-load-joins-file-ending-in-newline", {
    padText: "line one\n",
    early: `NotesService.setPad("typed early");`,
    start: "", wait: 1400,
    verify: ""
}, res => assert.equal(res.pad, "line one\ntyped early"))

await check("pad-works-with-corrupt-notes-json", {
    notesJson: "{ not json", padText: "still here",
    start: `
        NotesService.setPad("pad edit")
        NotesService.flushPad()`,
    wait: 400,
    verify: `if (NotesService.padText !== "pad edit") root.fail("padText=" + NotesService.padText)`
}, res => { assert.equal(res.notes, "{ not json"); assert.equal(res.pad, "pad edit") })

await check("pad-external-change-reloads-when-clean", {
    padText: "before",
    start: `mid.fn = () => extPad.setText("from outside"); mid.start()`,
    wait: 1600,
    verify: `if (NotesService.padText !== "from outside") root.fail("padText=" + NotesService.padText)`
}, res => assert.equal(res.pad, "from outside"))

// first run: the state folder does not exist yet. The service makes it at start, so a teardown write (synchronous,
// no time for a mkdir) still lands.
await check("pad-first-run-teardown-creates-dir", {
    start: `mid.fn = () => { NotesService.setPad("first run text"); console.log("CHECK_PASS"); Qt.quit() }; mid.interval = 400; mid.start()`,
    wait: 5000,
    verify: `root.fail("did not quit")`
}, res => assert.equal(res.pad, "first run text"))

await check("pad-unreadable-sets-padError", {
    prep: d => { mkdirSync(join(d, "notes-pad.txt"), { recursive: true }) },   // a folder where the file should be
    start: `
        if (NotesService.padError !== "SCRATCH NOT SAVING") root.fail("padError=" + JSON.stringify(NotesService.padError))
        NotesService.setPad("typed")
        NotesService.flushPad()`,
    wait: 300,
    verify: `if (NotesService.padText !== "typed" || NotesService.padError === "") root.fail("pad state " + NotesService.padError)`
})

await check("pad-save-failed-sets-padError", {
    notesJson: OLD, padText: "old",
    allow: /Write of .*notes-pad\.txt failed/,   // the expected failure, logged by FileView
    readOnly: true,   // the atomic write fails
    start: `
        if (NotesService.padError !== "") root.fail("padError before a write: " + NotesService.padError)
        NotesService.setPad("cannot land")
        NotesService.flushPad()`,
    wait: 400,
    verify: `if (NotesService.padError !== "SCRATCH NOT SAVING") root.fail("padError after a failed save=" + JSON.stringify(NotesService.padError))`
}, res => assert.equal(res.pad, "old"))

// ── the one-time pad seed: notes-pad.txt missing at load -> the scratch lines' text, oldest first, newest last ──
const SCRATCHES = JSON.stringify({ version: 1, notes: [
    { id: "s_3", kind: "scratch", text: "third thought", createdAt: 300, updatedAt: 300 },
    { id: "t_1", kind: "todo", text: "a to-do", createdAt: 150, updatedAt: 150 },
    { id: "s_1", kind: "scratch", text: "first thought", createdAt: 100, updatedAt: 400 },
    { id: "s_2", kind: "scratch", text: "second thought", done: true, createdAt: 200, updatedAt: 200 }] }, null, 2) + "\n"
const SEED = "first thought\nsecond thought\nthird thought"

await check("pad-seed-from-scratch-notes-once", {
    notesJson: SCRATCHES, wait: 900, start: "",
    verify: `if (NotesService.padText !== ${JSON.stringify(SEED)}) root.fail("padText=" + JSON.stringify(NotesService.padText))
        extPad.reload(); if (extPad.text() !== ${JSON.stringify(SEED)}) root.fail("seed not written: " + JSON.stringify(extPad.text()))`
}, res => {
    assert.equal(res.pad, SEED)
    assert.equal(res.notes, SCRATCHES, "the scratch items in notes.json stay untouched")
})

await check("pad-seed-never-again-when-the-file-exists", {
    notesJson: SCRATCHES, padText: "", wait: 900, start: "",
    verify: `if (NotesService.padText !== "") root.fail("re-seeded: " + JSON.stringify(NotesService.padText))`
}, res => assert.equal(res.pad, ""))

await check("pad-seed-keeps-text-typed-before-the-load", {
    notesJson: SCRATCHES,
    early: `NotesService.setPad("typed early");`,
    start: "", wait: 1400,
    verify: `if (NotesService.padText !== ${JSON.stringify(SEED + "\ntyped early")}) root.fail("padText=" + JSON.stringify(NotesService.padText))`
}, res => assert.equal(res.pad, SEED + "\ntyped early"))

// no scratch lines: nothing to seed, no file written
await check("pad-seed-nothing-writes-nothing", {
    notesJson: JSON.stringify({ version: 1, notes: [{ id: "t_1", kind: "todo", text: "a to-do", createdAt: 1, updatedAt: 1 }] }), start: "", wait: 900,
    verify: `if (NotesService.padText !== "") root.fail("padText=" + JSON.stringify(NotesService.padText))`
}, res => assert.equal(res.pad, null))

// notes.json unreadable: its scratch lines are unknown, so no seed and no marker (a later start, once it is fixed, seeds)
await check("pad-seed-waits-for-a-readable-notes-json", {
    notesJson: "{ not json", start: "", wait: 700,
    verify: `if (NotesService.padText !== "") root.fail("padText=" + JSON.stringify(NotesService.padText))`
}, res => { assert.equal(res.pad, null); assert.equal(res.notes, "{ not json") })

// repeating to-dos: a tick (list or the toast's Done) moves it to the next occurrence instead of completing it
const TOMORROW = `const t = new Date(); const key = Qt.formatDate(new Date(t.getFullYear(), t.getMonth(), t.getDate() + 1), "yyyy-MM-dd")`
await check("repeat-toggle-done-advances", { notesJson: OLD, wait: 400,
    start: `const r = NotesService.capture("water plants @daily", "line"); if (!r.ok) root.fail("capture: " + JSON.stringify(r)); NotesService.toggleDone(r.id)`,
    verify: `${TOMORROW}; const n = NotesService.items.find(x => x.text === "water plants")
        if (!n || n.done || n.repeat !== "daily" || n.kind !== "todo" || n.day !== key) root.fail("not advanced: " + JSON.stringify(n))` },
    res => { const n = JSON.parse(res.notes).notes.find(x => x.text === "water plants"); assert.equal(n.repeat, "daily"); assert.equal(n.done, false) })
await check("repeat-reminder-done-advances", { notesJson: OLD, notify: "done", wait: 1600,
    start: `NotesService.add("todo", "take meds", Qt.formatDate(new Date(), "yyyy-MM-dd"), Date.now() + 300, null, { repeat: "daily" })`,
    verify: `${TOMORROW}; const n = NotesService.items.find(x => x.text === "take meds"); const d = n ? n.remindAt - Date.now() : 0
        if (!n || n.done || n.fired || n.day !== key || d < 82000000 || d > 90000000) root.fail("not advanced: " + JSON.stringify(n))` },
    res => { const n = JSON.parse(res.notes).notes.find(x => x.text === "take meds"); assert.equal(n.done, false); assert.equal(n.fired, false); assert.equal(n.repeat, "daily") })

await check("repeat-second-tick-ignored-and-undo-restores", { notesJson: OLD, wait: 400,
    start: `const r = NotesService.capture("stand up @daily", "line")
        if (!NotesService.toggleDone(r.id)) root.fail("first tick refused")
        if (NotesService.toggleDone(r.id)) root.fail("a second tick within 5 s moved it again")
        mid.fn = r.id`,
    verify: `${TOMORROW}; const today = Qt.formatDate(new Date(), "yyyy-MM-dd"); let n = NotesService.items.find(x => x.id === mid.fn)
        if (!n || n.day !== key) root.fail("not one occurrence on: " + JSON.stringify(n))
        if (!NotesService.undoAdvance(mid.fn)) root.fail("undo refused")
        n = NotesService.items.find(x => x.id === mid.fn)
        if (n.day !== today || n.done) root.fail("undo did not restore: " + JSON.stringify(n))
        if (NotesService.undoAdvance(mid.fn)) root.fail("a second undo")` })
// a toast still open while the item was ticked elsewhere: its late answer must not skip or re-arm a passed occurrence
const STALE = `const id = NotesService.add("todo", "take meds", Qt.formatDate(new Date(), "yyyy-MM-dd"), Date.now() + 300, null, { repeat: "daily" })
    mid.fn = () => { if (!NotesService.toggleDone(id)) root.fail("tick refused") }; mid.interval = 700; mid.start()`
const STALE_OK = `${TOMORROW}; const n = NotesService.items.find(x => x.text === "take meds"); const d = n ? n.remindAt - Date.now() : 0
    if (!n || n.done || n.fired || n.day !== key || d < 82000000 || d > 90000000) root.fail("stale answer acted: " + JSON.stringify(n))`
await check("repeat-stale-toast-done-does-not-skip", { notesJson: OLD, notify: "late-done", wait: 2200, start: STALE, verify: STALE_OK },
    res => assert.equal(res.notify.trim().split("\n").filter(Boolean).length, 1, "no refusal toast: " + res.notify))
await check("repeat-stale-toast-snooze-does-not-rearm", { notesJson: OLD, notify: "late-snooze", wait: 2200, start: STALE, verify: STALE_OK },
    res => assert.equal(res.notify.trim().split("\n").filter(Boolean).length, 1, "no refusal toast: " + res.notify))

// an edit that ends where the file already is (pin, unpin) writes nothing; FileView sends no saved() for an identical
// write, so a write started anyway left _notesWriting stuck and every later edit unsaved (chameleon-5rmp)
await check("identical-write-does-not-stall-saves", {
    notesJson: OLD,
    wait: 2600,
    start: `
        NotesService.add("note", "first", "", 0)
        mid.fn = () => {
            NotesService.togglePin("n_2"); NotesService.togglePin("n_2")   // back to what was written
            mid.fn = () => {
                if (NotesService._notesWriting) root.fail("write stuck after an identical save")
                NotesService.add("note", "second after identical", "", 0)
            }
            mid.interval = 600; mid.start()
        }
        mid.interval = 700; mid.start()`,
    verify: `if (NotesService._notesWriting) root.fail("write still pending")`
}, res => {
    const j = JSON.parse(res.notes)
    assert.ok(j.notes.some(n => n.text === "first"), "first edit saved")
    assert.ok(j.notes.some(n => n.text === "second after identical"), "edit after an identical save was written")
})

console.log("notes-service-check: " + passed + " passed")
