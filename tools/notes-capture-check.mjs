#!/usr/bin/env node
// notes-capture-check — the window-clipped quick capture (Task 3 of the notes-window-tags plan): static wiring (the host
// keeps NotesCapture while it folds, it sits in NotesSideFrame's compact mode, the window's grab / mask / keyboard, the
// bar module and IPC both open it) and an isolated offscreen Quickshell (fake HOME, CHAMELEON_STATE_DIR in a temp dir,
// a fake tools/hypr-query.sh fed from a file) for: the box beside the focused window with the "CAPTURE → app · title"
// header, Enter saving a to-do tagged with that window, the send-off + ~600 ms hold + fold, a refused save keeping its
// text and fault, Esc parking the draft for the next open, Shift+Enter handing the text to the stage, and the no-window
// fallback in the screen's top-right corner.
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
const cap = read("modules/notes/NotesCapture.qml"), capWin = read("modules/notes/NotesCaptureWindow.qml"), frameSrc = read("modules/notes/NotesSideFrame.qml")
assert.match(read("modules/notes/NotesHost.qml"), /LazyLoader \{ active: Ui\.noteCaptureOpen \|\| Ui\.noteCaptureAlive \|\| Ui\.noteCaptureWarm; source: Qt\.resolvedUrl\("NotesCaptureWindow\.qml"\) \}/, "NotesHost builds the capture idle and keeps it")
assert.match(capWin, /visible: win\.mapped/, "unmapped while closed")
assert.match(capWin, /win\.mapped = false; Ui\.noteCaptureAlive = false/, "unmapped again after the fold")
assert.match(read("modules/notes/NotesHost.qml"), /Timer \{ interval: host\.warmMs; running: true; onTriggered: Ui\.noteCaptureWarm = true \}/, "one idle timer builds it")
assert.match(capWin, /WlrLayershell\.namespace: "chameleon-notes-capture"/, "the blur rule's namespace")
assert.match(cap, /NotesSideFrame \{[^]*open: Ui\.noteCaptureOpen[^]*compactH: box\.implicitHeight \+ frame\.chromeH/, "the capture is the frame in compact mode")
assert.match(capWin, /mask: Region \{ item: Ui\.noteCaptureOpen && capture\.frame\.ready \? capture\.frame\.panel : null \}/, "input only on the box, none while it folds")
assert.match(capWin, /onFolded: [^\n]*Ui\.noteCaptureAlive = false/, "the window goes after the fold")
assert.match(capWin, /keyboardFocus: Ui\.noteCaptureOpen \? win\.keyFocus : WlrKeyboardFocus\.None/, "the keyboard drops the moment it closes")
assert.match(capWin, /Date\.now\(\) - win\.openedAt > 250/, "the grab's 250 ms open guard")
assert.match(frameSrc, /Component\.onCompleted: \{[^\n]*if \(open\) run\(\) \}/, "a frame built closed starts no close animation (the warm capture)")
assert.match(cap, /interval: 600/, "the answer holds ~600 ms")
assert.match(cap, /NotesService\.capture\(field\.text, todo \? "todo" : "note", src\)/, "saved with the window tag")
assert.match(cap, /g\.flight\(/, "the typed glyphs fly into the line")
assert.match(frameSrc, /N\.capturePlacement\(winRect, screenRect, \{ w: 340, h: compactH, gap: 8 \}\)/, "compact placement")
for (const [f, s] of [["NotesCapture", cap], ["NotesCaptureWindow", capWin], ["NotesSideFrame", frameSrc]]) assert.ok(s.split("\n").length <= 350, f + " over 350 lines")
assert.ok(!/sh -c|bash -c/.test(cap), "no shell strings")
assert.match(read("modules/bar/NotesModule.qml"), /function capture\(\) \{ if \(!Ui\.editMode\) Ui\.toggleNoteCapture\(root, ""\) \}/, "the bar module opens the capture")
assert.match(read("shell.qml"), /function noteCapture\(\): void \{ Ui\.toggleNoteCapture\(null, /, "IPC opens the capture")
console.log("PASS static wiring (host, frame compact mode, window grab / mask / keyboard, bar module, IPC)")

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
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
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
    property int base: 0    // folds before the first open: a frame that starts closed folds once at creation
    readonly property var scr: ({ x: 8, y: 0, w: 1904, h: 1072, top: 48 })
    FloatingWindow {
        implicitWidth: 1920; implicitHeight: 1080; visible: true
        Loader {
            id: capLoader; anchors.fill: parent; active: true
            sourceComponent: NotesCapture { screenRect: root.scr; onFolded: root.folds++ }
        }
    }
    Timer {
        interval: 50; repeat: true; running: true
        onTriggered: {
            if (++root.ticks > 600) return root.fail("timed out in phase " + root.phase)
            const c = capLoader.item
            switch (root.phase) {
            case 0:
                if (!NotesService._loaded) return
                // built and closed (as the warm window is): idle — no Hypr feed, no ink, nothing animating
                if (Hypr.windowUsers !== 0 || c.frame.feedOn || c.frame._held || c.frame.grains.live || c.frame.inkLive) return root.fail("a closed capture is not idle: " + JSON.stringify([Hypr.windowUsers, c.frame.feedOn, c.frame._held, c.frame.grains.live]))
                root.feed([root.client("0xa", "kitty", "notes - kitty", 10, 100, 200, 220)])
                Hypr.refreshWindows()
                root.next()
                break
            case 1:   // the box opens beside the focused window
                if (!root.at(4)) return
                if (root.feedSeen || Hypr.windowUsers !== 0) return root.fail("a closed warm capture turned the feed on")
                root.base = root.folds
                Ui.noteCaptureOpen = true
                root.next()
                break
            case 2:
                if (!c.frame.ready || c.frame.unfoldT < 1) { if (root.at(60)) root.fail("capture did not unfold"); return }
                if (c.frame.trackedAddr !== "0xa") return root.fail("tracked " + c.frame.trackedAddr)
                if (!(c.frame.compactH > 40 && c.frame.compactH < 200)) return root.fail("compactH " + c.frame.compactH)
                if (c.frame.placed.h !== c.frame.compactH || c.frame.placed.w !== 340) return root.fail("not compact " + JSON.stringify(c.frame.placed))
                if (c.frame.placed.x !== 218 || c.frame.placed.y !== 100 || c.frame.placed.side !== "right") return root.fail("placement " + JSON.stringify(c.frame.placed))
                if (c.frame.crawlT !== 1 || !c.frame.panel.visible) return root.fail("ink did not crawl / panel hidden")
                if (c.frame.headerText !== "CAPTURE → kitty · notes") return root.fail("header " + c.frame.headerText)
                if (!c.frame.grains.canvas) return root.fail("no ink")
                if (Hypr.windowUsers !== 1) return root.fail("the open capture holds the feed once: " + Hypr.windowUsers)
                c.text = "buy milk"
                c.todo = true
                if (c.parsed.kind !== "todo") return root.fail("parsed " + JSON.stringify(c.parsed))
                c.submit()
                if (!c.saved || c.fault) return root.fail("not saved: " + c.message)
                const it = root.find("buy milk")
                if (!it || it.kind !== "todo" || it.text !== "buy milk") return root.fail("stored " + JSON.stringify(it))
                if (!it.src || it.src.app !== "kitty" || it.src.addr !== "0xa" || it.src.title !== "notes - kitty") return root.fail("src " + JSON.stringify(it.src))
                if (c.message.indexOf("SAVED") !== 0) return root.fail("answer " + c.message)
                root.next()
                break
            case 3:   // the answer holds ~600 ms, then the box folds back into the line
                if (!Ui.noteCaptureOpen) { if (root.ticks - root.mark < 10) return root.fail("closed before the hold: " + (root.ticks - root.mark) * 50 + " ms"); root.next() }
                else if (root.at(40)) root.fail("did not close after the answer")
                break
            case 4:
                if (root.folds < root.base + 1) { if (root.at(60)) root.fail("capture never folded away"); return }
                if (c.frame.unfoldT !== 0 || c.frame.crawlT !== 0) return root.fail("not withdrawn")
                root.next()
                break
            case 5:   // a refused save keeps the text; a later Esc parks it for the next open
                if (Hypr.windowUsers !== 0 || c.frame.feedOn || c.frame.grains.live) return root.fail("a folded capture still follows Hyprland: " + JSON.stringify([Hypr.windowUsers, c.frame.feedOn, c.frame.grains.live]))
                if (Ui.noteCaptureDraft !== "") return root.fail("a saved text was parked: " + Ui.noteCaptureDraft)
                Ui.noteCaptureOpen = true
                root.next()
                break
            case 6:
                if (c.frame.unfoldT < 1) { if (root.at(60)) root.fail("reopen did not unfold"); return }
                if (c.text !== "" || c.saved) return root.fail("reopen not fresh: '" + c.text + "' " + c.saved)
                c.text = "@2020-01-01 10:00 old time"
                c.submit()
                if (c.saved || !c.fault || c.message.indexOf("[!]") !== 0) return root.fail("expected a refused save: " + JSON.stringify([c.saved, c.fault, c.message]))
                if (c.text !== "@2020-01-01 10:00 old time") return root.fail("the refused text was lost")
                c.text = "parked thought"
                if (c.fault) return root.fail("typing did not clear the fault")
                Ui.noteCaptureOpen = false
                if (Ui.noteCaptureDraft !== "parked thought") return root.fail("draft not parked: '" + Ui.noteCaptureDraft + "'")
                root.next()
                break
            case 7:
                if (root.folds < root.base + 2) { if (root.at(60)) root.fail("did not fold away"); return }
                Ui.noteCaptureOpen = true
                root.next()
                break
            case 8:   // the draft comes back; Shift+Enter hands it to the stage
                if (c.frame.unfoldT < 1) { if (root.at(60)) root.fail("third open did not unfold"); return }
                if (c.text !== "parked thought" || Ui.noteCaptureDraft !== "") return root.fail("draft not restored: '" + c.text + "' / '" + Ui.noteCaptureDraft + "'")
                Ui.noteDraft = ""
                c.toStage()
                if (Ui.noteDraft !== "parked thought" || !Ui.notesOpen || Ui.noteCaptureOpen) return root.fail("not handed to the stage: " + JSON.stringify([Ui.noteDraft, Ui.notesOpen, Ui.noteCaptureOpen]))
                root.next()
                break
            case 9:
                if (Ui.noteCaptureDraft !== "") return root.fail("a handed-off text was also parked")
                Ui.notesOpen = false
                if (root.folds < root.base + 3) { if (root.at(60)) root.fail("did not fold away after the hand-off"); return }
                root.feed([])   // no window at all
                Hypr.refreshWindows()
                root.next()
                break
            case 10:
                if (!root.at(6)) return
                Ui.noteCaptureOpen = true
                root.next()
                break
            case 11:  // no window: the screen's top-right corner, header without a window
                if (c.frame.unfoldT < 1) { if (root.at(60)) root.fail("fallback did not unfold"); return }
                if (c.frame.placed.side !== "right" || c.frame.headerText !== "CAPTURE") return root.fail("fallback " + JSON.stringify(c.frame.placed) + " " + c.frame.headerText)
                if (c.frame.placed.x + 340 > c.width || c.frame.placed.y > c.height / 2) return root.fail("not in the top-right corner " + JSON.stringify(c.frame.placed))
                c.text = "no window here"
                c.submit()
                if (!c.saved || !root.find("no window here") || root.find("no window here").src) return root.fail("no-window save " + JSON.stringify(root.find("no window here")))
                root.next()
                break
            case 12:
                if (root.folds < root.base + 4) { if (root.at(60)) root.fail("did not fold away at the end"); return }
                console.log("CHECK_PASS")
                Qt.quit()
            }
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
    console.log("PASS offscreen: the box beside the focused window (compact, header CAPTURE → app · title), a to-do saved with the window's src, ~600 ms hold then fold, a refused save keeps its text, Esc parks and the next open restores the draft, Shift+Enter hands it to the stage, no window: the top-right corner")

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
