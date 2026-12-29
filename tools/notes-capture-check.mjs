#!/usr/bin/env node
// notes-capture-check — the quick note (modules/notes/NotesCapture): static wiring (NotesHost builds its window idle and keeps
// it, input only on the line, grab and keyboard, the bar module and IPC open it) and an isolated offscreen Quickshell (fake
// HOME, CHAMELEON_STATE_DIR in a temp dir, a fake tools/hypr-query.sh fed from a file, real keys) for: the line beside the top
// of the focused window, a day and a time understood as written, Tab for a to-do, Enter keeping it with that window's name,
// "Kept" and closing by itself, a refused line staying with its reason, Up for the last one, a draft that waits, Shift+Enter
// to the notes, and no window at all: the screen's top right corner. The ink needs a GPU: here the words go at once.
// Run: node tools/notes-capture-check.mjs   (DBG=1 prints the shell's log)
import assert from "node:assert/strict"
import { chmodSync, mkdirSync, mkdtempSync, readFileSync, rmSync, symlinkSync, writeFileSync } from "node:fs"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { spawnSync } from "node:child_process"
import { fileURLToPath } from "node:url"

const root = fileURLToPath(new URL("..", import.meta.url))
const read = f => readFileSync(join(root, f), "utf8")

// static wiring
const cap = read("modules/notes/NotesCapture.qml"), capWin = read("modules/notes/NotesCaptureWindow.qml")
assert.match(read("modules/notes/NotesHost.qml"), /LazyLoader \{ active: Ui\.noteCaptureOpen \|\| Ui\.noteCaptureAlive \|\| Ui\.noteCaptureWarm; source: Qt\.resolvedUrl\("NotesCaptureWindow\.qml"\) \}/, "NotesHost builds the quick note idle and keeps it")
assert.match(read("modules/notes/NotesHost.qml"), /Timer \{ interval: host\.warmMs; running: true; onTriggered: Ui\.noteCaptureWarm = true \}/, "one idle timer builds it")
assert.match(capWin, /visible: win\.mapped/, "unmapped while closed")
assert.match(capWin, /onFolded: [^\n]*win\.mapped = false; Ui\.noteCaptureAlive = false/, "unmapped again once its ink has landed")
assert.match(capWin, /WlrLayershell\.namespace: "chameleon-notes-capture"/, "the layer rule's namespace")
assert.match(capWin, /mask: Region \{ item: Ui\.noteCaptureOpen && capture\.ready \? capture\.panel : null \}/, "input only on the line, none while it goes")
assert.match(capWin, /keyboardFocus: Ui\.noteCaptureOpen \? win\.keyFocus : WlrKeyboardFocus\.None/, "the keyboard drops the moment it closes")
assert.match(capWin, /Date\.now\(\) - win\.openedAt > 250/, "the grab's 250 ms open guard")
assert.match(cap, /fly\.pour\(/, "the words run into the bar's pen as ink")
assert.match(read("modules/bar/NotesModule.qml"), /function capture\(\) \{ if \(!Ui\.editMode\) Ui\.toggleNoteCapture\(root, ""\) \}/, "the bar module opens it")
assert.match(read("shell.qml"), /function noteCapture\(\): void \{ Ui\.toggleNoteCapture\(null, /, "IPC opens it")
console.log("PASS static wiring (host, window grab / mask / keyboard, bar module, IPC)")

// offscreen
const qsBin = ["quickshell", "qs"].find(cmd => spawnSync(cmd, ["--version"], { stdio: "ignore" }).status === 0)
if (!qsBin) { console.error("[!] quickshell/qs not found"); process.exit(3) }
const dir = mkdtempSync(join(tmpdir(), "cham-notes-capture-"))
try {
    const homeDir = join(dir, "home"), binDir = join(dir, "bin"), runDir = join(dir, "run"), shellDir = join(dir, "shell"), stateDir = join(dir, "state")
    const fake = join(dir, "hypr-windows.txt")
    for (const d of [join(homeDir, ".config"), join(homeDir, ".cache"), binDir, runDir, join(shellDir, "tools"), stateDir]) mkdirSync(d, { recursive: true, mode: 0o700 })
    for (const d of ["services", "components", "presets", "modules"]) symlinkSync(join(root, d), join(shellDir, d))
    for (const [p, body] of [[join(binDir, "hyprctl"), "exit 0"],
                             [join(shellDir, "tools/hypr-query.sh"), '[ "$1" = windows ] || exit 0\ncat "$CHAM_FAKE_HYPR"\nexit 0']]) { writeFileSync(p, "#!/bin/sh\n" + body + "\n"); chmodSync(p, 0o755) }
    writeFileSync(fake, "{}\n---\n{}\n---\n[]\n")
    writeFileSync(join(stateDir, "notes.json"), JSON.stringify({ version: 1, notes: [] }) + "\n")
    writeFileSync(join(shellDir, "shell.qml"), `import QtQuick
import QtTest
import Quickshell
import Quickshell.Io
import qs.services
import qs.modules.notes

ShellRoot {
    id: root
    settings.watchFiles: false
    property int phase: 0
    property int ticks: 0
    property int mark: 0
    property int snaps: 0
    property int snapMark: 0
    function fail(m) { console.log("CHECK_FAIL " + m); Qt.quit() }
    function client(addr, cls, title, x, y, w, h) { return { address: addr, class: cls, title: title, at: [x, y], size: [w, h], monitor: 0, mapped: true, hidden: false, workspace: { id: 1, name: "1" } } }
    function feed(list) { fakeFile.setText('{"id":1,"monitorID":0}\\n---\\n' + JSON.stringify(list[0] || {}) + "\\n---\\n" + JSON.stringify(list) + "\\n") }
    function at(n) { return root.ticks - root.mark >= n }
    function next() { root.mark = root.ticks; root.phase++ }
    function find(t) { return NotesService.items.find(i => i.text === t) }
    Connections { target: Hypr; function onWindowsUpdated() { root.snaps++ } }
    property bool feedSeen: false   // a freshly built, closed capture must never turn the feed on
    Connections { target: Hypr; function onWindowUsersChanged() { if (!Ui.noteCaptureOpen) root.feedSeen = true } }
    FileView { id: fakeFile; path: "${fake}"; blockWrites: true }
    property int folds: 0
    property bool busy: false
    TestEvent { id: keys }
    function key(k, mods) { keys.keyClick(k, mods || Qt.NoModifier, -1) }
    function type(s) { for (const c of s) keys.keyClickChar(c, Qt.NoModifier, -1) }
    function ok(c, m) { if (!c) throw new Error("CHECK_FAIL " + root.phase + ": " + m) }
    readonly property var scr: ({ x: 8, y: 0, w: 1904, h: 1072, top: 48 })
    FloatingWindow {
        implicitWidth: 1920; implicitHeight: 1080; visible: true
        Loader {
            id: capLoader; anchors.fill: parent; active: true; focus: true
            sourceComponent: NotesCapture { focus: true; screenRect: root.scr; onFolded: root.folds++ }
        }
    }
    Timer {
        interval: 50; repeat: true; running: true
        onTriggered: {
            if (root.busy) return
            root.busy = true
            if (++root.ticks > 400) return root.fail("timed out in phase " + root.phase)
            try { root.step(capLoader.item) } catch (e) { console.log(String(e).indexOf("CHECK_FAIL") >= 0 ? String(e) : "CHECK_FAIL " + root.phase + ": " + e); Qt.quit() } finally { root.busy = false }
        }
    }
    function step(c) {
        switch (root.phase) {
        case 0:
            if (!NotesService._loaded) return
            root.ok(Hypr.windowUsers === 0 && !c.track.feedOn && !c.fly.busy && !c.shown, "closed, it is not idle")
            root.feed([root.client("0xa", "kitty", "notes - kitty", 10, 100, 200, 220)])
            Hypr.refreshWindows()
            root.next(); break
        case 1:
            if (!root.at(4)) return
            root.ok(!root.feedSeen && Hypr.windowUsers === 0, "closed, it turned the feed on")
            Ui.noteCaptureOpen = true
            root.ok(c.field.activeFocus, "ready to type at once")
            root.type("buy milk")
            root.next(); break
        case 2: {
            if (!c.ready || c.e < 1) { root.ok(!root.at(60), "did not open"); return }
            root.ok(c.text === "buy milk", "typed before it was in place: " + c.text)
            root.ok(c.track.trackedAddr === "0xa" && Hypr.windowUsers === 1, "follows " + c.track.trackedAddr)
            root.ok(c.rect.w === 480 && c.rect.h === 64 && c.rect.x === 224 && c.rect.y === 100, "beside the window " + JSON.stringify(c.rect))
            root.key(Qt.Key_Tab)
            root.ok(c.todo && c.parsed.kind === "todo" && c.field.activeFocus, "Tab makes a to-do")
            root.type(" tomorrow 18:00")
            root.ok(c.parsed.day && c.parsed.clock === "18:00", "understood " + JSON.stringify(c.parsed))
            root.key(Qt.Key_Return)
            const it = root.find("buy milk")
            root.ok(c.saved && !c.fault && it && it.kind === "todo" && it.day && it.remindAt > Date.now(), "stored " + JSON.stringify(it))
            root.ok(it.src && it.src.app === "kitty" && it.src.addr === "0xa" && it.src.title === "notes - kitty", "src " + JSON.stringify(it.src))
            root.ok(c.message === "Kept for tomorrow at 18:00", "says " + c.message)
            root.next(); break
        }
        case 3:   // time to read it, then it goes by itself
            if (Ui.noteCaptureOpen) { root.ok(!root.at(40), "did not close by itself"); return }
            root.ok(root.at(12), "closed too soon: " + (root.ticks - root.mark) * 50 + " ms")
            root.next(); break
        case 4:
            if (root.folds < 1) { root.ok(!root.at(40), "never gone"); return }
            root.ok(c.e === 0 && Hypr.windowUsers === 0 && !c.track.feedOn, "gone, it still follows Hyprland")
            root.ok(Ui.noteCaptureDraft === "", "a kept line waits as a draft")
            Ui.noteCaptureOpen = true
            root.ok(c.text === "" && !c.saved && !c.todo, "opens fresh")
            root.next(); break
        case 5:
            if (c.e < 1) { root.ok(!root.at(60), "did not open again"); return }
            root.key(Qt.Key_Up)
            root.ok(c.text === "buy milk tomorrow 18:00", "Up brings back the last one: " + c.text)
            root.key(Qt.Key_Down); root.ok(c.text === "", "Down goes forward again")
            root.type("old time @2020-01-01 10:00"); root.key(Qt.Key_Return)
            root.ok(!c.saved && c.fault && c.message.indexOf("[!] ") === 0 && c.text === "old time @2020-01-01 10:00", "refused, words kept: " + c.message)
            root.type("!"); root.ok(!c.fault, "typing clears the fault")
            c.text = "a thought"
            root.key(Qt.Key_Escape)
            root.ok(!Ui.noteCaptureOpen && Ui.noteCaptureDraft === "a thought", "Esc: the words wait: " + Ui.noteCaptureDraft)
            root.next(); break
        case 6:
            if (root.folds < 2) { root.ok(!root.at(40), "never gone"); return }
            Ui.noteCaptureOpen = true
            root.next(); break
        case 7:
            if (c.e < 1) { root.ok(!root.at(60), "did not open a third time"); return }
            root.ok(c.text === "a thought" && Ui.noteCaptureDraft === "", "the draft is back: " + c.text)
            Ui.noteDraft = ""
            root.key(Qt.Key_Return, Qt.ShiftModifier)
            root.ok(Ui.noteDraft === "a thought" && Ui.notesSideOpen && !Ui.noteCaptureOpen && Ui.noteCaptureDraft === "", "taken to the notes: " + Ui.noteDraft)
            Ui.notesSideOpen = false
            root.next(); break
        case 8:
            if (root.folds < 3) { root.ok(!root.at(40), "never gone"); return }
            root.feed([])
            Hypr.refreshWindows()
            root.next(); break
        case 9:
            if (!root.at(6)) return
            Ui.noteCaptureOpen = true
            root.next(); break
        case 10:  // no window: the screen's top right corner, and no tag
            if (c.e < 1) { root.ok(!root.at(60), "did not open without a window"); return }
            root.ok(c.rect.x + 480 <= 1912 && c.rect.x > 1300 && c.rect.y < 200, "not in the corner " + JSON.stringify(c.rect))
            root.type("no window here #home"); root.ok(c.aimed.place === "home" && c.line === "no window here", "a # names the place"); root.key(Qt.Key_Return)
            root.ok(NotesVault.placeOf(NotesService.items.find(i => i.text === "no window here").id) === "home", "kept in Home")
            root.ok(c.saved && c.message === "Kept" && !root.find("no window here").src, "saved " + JSON.stringify(root.find("no window here")))
            root.next(); break
        case 11:
            if (root.folds < 4) { root.ok(!root.at(60), "never gone at the end"); return }
            console.log("CHECK_PASS"); Qt.quit()
        }
    }
}
`)
    const env = { ...process.env, HOME: homeDir, XDG_CONFIG_HOME: join(homeDir, ".config"), XDG_CACHE_HOME: join(homeDir, ".cache"),
        XDG_STATE_HOME: join(homeDir, ".local/state"), XDG_RUNTIME_DIR: runDir, QT_QPA_PLATFORM: "offscreen",
        CHAMELEON_STATE_DIR: stateDir, CHAM_FAKE_HYPR: fake, PATH: binDir + ":" + (process.env.PATH || "") }
    for (const k of ["WAYLAND_DISPLAY", "DISPLAY", "HYPRLAND_INSTANCE_SIGNATURE", "DBUS_SESSION_BUS_ADDRESS"]) delete env[k]
    const r = spawnSync(qsBin, ["--no-color", "-p", shellDir], { env, encoding: "utf8", timeout: 40000, killSignal: "SIGKILL" })
    const out = (r.stdout || "") + (r.stderr || "")
    if (process.env.DBG) console.log(out)
    const bad = out.split(/\r?\n/).filter(l => /TypeError|ReferenceError|SyntaxError|is not a type|Binding loop|Cannot assign|Unable to assign|CHECK_FAIL|NotesCapture.*(Error|error)/.test(l))
    assert.ok(r.status === 0 && !bad.length && out.includes("CHECK_PASS"), "offscreen: code=" + r.status + " " + ([...new Set(bad)].slice(0, 8).join(" ; ") || out.slice(-2000)))
    console.log("PASS offscreen: beside the focused window, words understood, kept with its name, closes by itself, a refused line stays, Up, drafts, Shift+Enter, no window")

    // the warm window: NotesHost asks for it once, idle (warmMs), and holds no Hypr feed. (The window itself is a PanelWindow:
    // no backend offscreen, so its build / reuse / unmapped-while-closed behaviour is checked statically above and by the
    // compositor QA run noted in the task report.)
    const shell2 = join(dir, "shell2")
    mkdirSync(join(shell2, "tools"), { recursive: true })
    for (const d of ["services", "components", "presets", "modules"]) symlinkSync(join(root, d), join(shell2, d))
    symlinkSync(join(shellDir, "tools/hypr-query.sh"), join(shell2, "tools/hypr-query.sh"))
    writeFileSync(join(shell2, "shell.qml"), `import QtQuick
import Quickshell
import qs.services
import qs.modules.notes

ShellRoot {
    id: root
    settings.watchFiles: false
    property int ticks: 0
    NotesHost { warmMs: 400 }
    Timer {
        interval: 50; repeat: true; running: true
        onTriggered: {
            if (++root.ticks === 4 && Ui.noteCaptureWarm) { console.log("CHECK_FAIL warm before the delay"); Qt.quit() }
            if (root.ticks > 40) { console.log("CHECK_FAIL never warmed"); Qt.quit() }
            if (!Ui.noteCaptureWarm) return
            if (Ui.noteCaptureAlive || Ui.noteCaptureOpen || Hypr.windowUsers !== 0) { console.log("CHECK_FAIL not idle"); Qt.quit(); return }
            console.log("CHECK_PASS")
            Qt.quit()
        }
    }
}
`)
    const r2 = spawnSync(qsBin, ["--no-color", "-p", shell2], { env, encoding: "utf8", timeout: 40000, killSignal: "SIGKILL" })
    const out2 = (r2.stdout || "") + (r2.stderr || "")
    if (process.env.DBG) console.log(out2)
    assert.ok(r2.status === 0 && !/CHECK_FAIL|TypeError|ReferenceError|SyntaxError/.test(out2) && out2.includes("CHECK_PASS"), "warm-up: code=" + r2.status + " " + out2.slice(-1500))
    console.log("PASS offscreen: NotesHost asks for the capture window once, idle, after warmMs, with no panel open and no Hypr feed held")
} finally {
    rmSync(dir, { recursive: true, force: true })
}
