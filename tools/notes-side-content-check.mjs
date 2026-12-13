#!/usr/bin/env node
// notes-side-content-check — the Notes Side's content (Task 3 of the notes-side plan): NotesSide in a live
// NotesSideFrame, in an isolated offscreen Quickshell (fake HOME, CHAMELEON_STATE_DIR in a temp dir with a fixture
// notes.json + notes-pad.txt, a fake hypr-query that never answers, so the panel shows after the 400 ms fallback).
// Keys go in as real key events (QtTest's TestEvent), so focus routing is part of what is checked: keys typed before the
// panel shows land in the scratch; Tab / Shift+Tab switch scratch ↔ field; Enter adds a to-do (a past "@today 00:01"
// is refused with [!] and the text kept); Down / Up through the list and back to the field; Space ticks (ink strike,
// then into "N done today"), the done row folds open, a done one unticks; Delete; a printable key in the list types into
// the field; Ctrl+E parks and opens the full view; Esc closes and loses nothing (pad on disk, field parked and restored);
// teardown without a close still writes the pad; the [!] SCRATCH NOT SAVING line; reduced motion ticks without a strike.
// Ink (Inkform motion plan, Task 2): a key sheds 1..6 grains off the caret, a paste-speed flood stays under the cap, an
// added to-do flies in (its row's text hidden until the cloud lands), a tick bursts, reduced motion spawns nothing.
// Run: node tools/notes-side-content-check.mjs   (DBG=1 prints the shell's log)
import assert from "node:assert/strict"
import { chmodSync, mkdirSync, mkdtempSync, readFileSync, rmSync, symlinkSync, writeFileSync } from "node:fs"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { spawnSync } from "node:child_process"
import { fileURLToPath } from "node:url"

const root = fileURLToPath(new URL("..", import.meta.url))
const read = f => readFileSync(join(root, f), "utf8")

// static: line caps, the window hosts NotesSide, tokens only, no size animation
const side = read("modules/notes/NotesSide.qml"), list = read("modules/notes/SideTodoList.qml")
for (const [f, s] of [["NotesSide", side], ["SideTodoList", list]]) {
    assert.ok(s.split("\n").length <= 350, f + " over 350 lines")
    assert.ok(!/#[0-9a-fA-F]{3,8}\b/.test(s), f + " has a hex colour")
    assert.ok(!/pixelSize: \d/.test(s), f + " has a literal font size")
    assert.ok(!/property: "(width|height)"|Behavior on (width|height)/.test(s), f + " animates width/height")
}
assert.match(read("modules/notes/NotesSideWindow.qml"), /NotesSide \{[^}]*open: Ui\.notesSideOpen[^}]*onDismissRequested: Ui\.notesSideOpen = false/, "the window hosts NotesSide")
assert.match(read("modules/notes/NotesSideWindow.qml"), /NotesSide \{[^}]*ink: frame\.grains/, "the window hands NotesSide the frame's ink layer")
console.log("PASS static (line caps, tokens, window hosts NotesSide)")

const qsBin = ["quickshell", "qs"].find(cmd => spawnSync(cmd, ["--version"], { stdio: "ignore" }).status === 0)
if (!qsBin) { console.error("[!] quickshell/qs not found"); process.exit(3) }
const dir = mkdtempSync(join(tmpdir(), "cham-notes-side-content-"))
try {
    const homeDir = join(dir, "home"), binDir = join(dir, "bin"), runDir = join(dir, "run"), shellDir = join(dir, "shell"), stateDir = join(dir, "state")
    for (const d of [join(homeDir, ".config"), join(homeDir, ".cache"), binDir, runDir, join(shellDir, "tools"), stateDir]) mkdirSync(d, { recursive: true, mode: 0o700 })
    for (const d of ["services", "components", "presets", "modules"]) symlinkSync(join(root, d), join(shellDir, d))
    // hypr-query answers windows late (after the 400 ms fallback): the panel shows with no window, so keys typed before it count
    for (const [p, body] of [[join(binDir, "hyprctl"), "exit 0"], [join(shellDir, "tools/hypr-query.sh"), '[ "$1" = windows ] && sleep 1\nexit 0']]) { writeFileSync(p, "#!/bin/sh\n" + body + "\n"); chmodSync(p, 0o755) }
    const now = Date.now()
    const it = (id, text, extra) => ({ id, kind: "todo", text, body: "", pinned: false, done: false, day: "", remindAt: 0, createdAt: 1, updatedAt: 1, ...extra })
    writeFileSync(join(stateDir, "notes.json"), JSON.stringify({ version: 1, notes: [
        it("t_ink", "call the ink shop", { createdAt: 10 }),
        it("t_milk", "buy milk", { createdAt: 20 }),
        it("t_done", "refill pens", { done: true, doneAt: now - 1000, createdAt: 5, updatedAt: now - 1000 }),
        { id: "s_1", kind: "scratch", text: "a scratch line", body: "", pinned: false, done: false, day: "", remindAt: 0, createdAt: 3, updatedAt: 3 }] }) + "\n")
    writeFileSync(join(stateDir, "notes-pad.txt"), "first pad line\n")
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
    property bool open: false
    property bool busy: false   // TestEvent's keyClick spins the event loop: the Timer must not re-enter itself
    property int maxInk: 0      // the most grains alive at once since it was reset
    property bool typedA: false
    readonly property var scr: ({ x: 8, y: 0, w: 1904, h: 1072, top: 48 })
    readonly property var f: loader.item
    readonly property var s: loader.item ? loader.item.side : null
    function fail(m) { console.log("CHECK_FAIL " + m); ticker.running = false; Qt.quit() }
    function key(k, mods) { keys.keyClick(k, mods || Qt.NoModifier, -1) }
    function at(n) { return root.ticks - root.mark >= n }
    function next() { root.mark = root.ticks; root.phase++ }
    function todo(text) { return NotesService.items.find(n => n.kind === "todo" && n.text === text) }
    function pickRow(id) { const i = root.s.list.picks.findIndex(r => r.id === id); root.s.list.select(i); return i >= 0 }
    TestEvent { id: keys }
    FileView { id: extPad; path: Quickshell.env("CHAMELEON_STATE_DIR") + "/notes-pad.txt"; blockLoading: true; preload: false; printErrors: false }
    FloatingWindow {
        implicitWidth: 1920; implicitHeight: 1080; visible: true
        Loader {
            id: loader; anchors.fill: parent; active: false; focus: true
            sourceComponent: NotesSideFrame {
                id: fr
                property alias side: notesSide
                screenRect: root.scr; open: root.open; focus: true
                onDismissRequested: root.open = false
                NotesSide { id: notesSide; anchors.fill: parent; focus: true; open: root.open; ink: fr.grains; onDismissRequested: root.open = false }
            }
        }
    }
    Connections {
        target: root.f ? root.f.grains : null
        function on_CountChanged() { root.maxInk = Math.max(root.maxInk, root.f.grains._count) }
    }
    Timer {
        id: ticker
        interval: 50; repeat: true; running: true
        onTriggered: {
            if (root.busy) return
            if (++root.ticks > 400) return root.fail("timed out in phase " + root.phase)
            root.busy = true
            try { root.step() } finally { root.busy = false }
        }
    }
    function step() {
        const f = root.f, s = root.s
        switch (root.phase) {
        case 0:
            if (!NotesService._loaded || !NotesService._padLoaded) return
            Ui.noteSideTodoDraft = ""
            loader.active = true
            root.open = true
            root.next()
            break
        case 1:   // before the panel shows (no Hypr answer yet): keys land in the scratch, at the pad's end
            if (!s) return
            if (f.ready) return root.fail("the frame was ready at once: nothing tests the early keys")
            if (!s.scratch.activeFocus) return root.fail("the scratch has no focus before the panel shows")
            root.key(Qt.Key_H); root.key(Qt.Key_I)
            if (NotesService.padText !== "first pad line\nhi") return root.fail("early keys: " + JSON.stringify(NotesService.padText))
            root.next()
            break
        case 2:   // typing in the scratch sheds a few grains off the caret; a paste-speed flood holds the cap
            if (!f.ready || f.unfoldT < 1 || f.grains.running) { if (root.at(60)) root.fail("the open spray never settled"); return }
            if (!root.typedA) { root.maxInk = 0; root.typedA = true; root.key(Qt.Key_A); return }
            if (root.maxInk < 1 || root.maxInk > 12) return root.fail("caret shed for one key: " + root.maxInk)
            if (NotesService.padText !== "first pad line\\nhia") return root.fail("the key was not typed: " + JSON.stringify(NotesService.padText))
            root.key(Qt.Key_Backspace)
            for (let i = 0; i < 100; i++) root.key(Qt.Key_B)
            for (let i = 0; i < 100; i++) root.key(Qt.Key_Backspace)
            if (NotesService.padText !== "first pad line\\nhi") return root.fail("the flood lost or kept keys: " + JSON.stringify(NotesService.padText))
            if (root.maxInk > 300 || !f.grains.running) return root.fail("flood: " + root.maxInk + " grains at most, running " + f.grains.running)
            root.next()
            break
        case 3: {
            if (!f.ready || f.unfoldT < 1) return
            if (f.grains.running) { if (root.at(60)) root.fail("the typing grains never died"); return }
            const l = s.list
            if (!s.scratch.activeFocus) return root.fail("scratch lost focus when the panel showed")
            if (l.groups.open.map(n => n.id).join(",") !== "t_milk,t_ink") return root.fail("open rows " + l.groups.open.map(n => n.id))
            if (!l.rows.some(r => r.head && r.count === 1)) return root.fail("no '1 done today' row")
            // "done today" follows the frame's day (midnight), not the clock at bind time
            s.today = "2000-01-01"
            if (l.rows.some(r => r.head)) return root.fail("done row kept on another day")
            s.today = TimeService.dayKey(new Date())
            // notes.json faults show as the [!] line
            NotesService.saveError = "NOTES NOT SAVED · EDIT TO RETRY"
            if (s.status !== "[!] NOTES NOT SAVED · EDIT TO RETRY") return root.fail("saveError not shown: " + s.status)
            NotesService.saveError = ""
            // Tab / Shift+Tab switch scratch and field; Tab is not typed into the scratch
            root.key(Qt.Key_Tab)
            if (!s.field.activeFocus || NotesService.padText.indexOf("\t") >= 0) return root.fail("Tab did not move to the field")
            root.key(Qt.Key_Backtab, Qt.ShiftModifier)
            if (!s.scratch.activeFocus) return root.fail("Shift+Tab did not go back to the scratch")
            root.key(Qt.Key_Tab)
            // Enter adds a to-do; it leads the list
            root.key(Qt.Key_W); s.field.insert(s.field.cursorPosition, "ater plants")
            root.key(Qt.Key_Return)
            if (!root.todo("water plants") || s.field.text !== "") return root.fail("Enter did not add: " + s.field.text)
            if (l.groups.open[0].text !== "water plants") return root.fail("new to-do not first")
            // it flew in as an ink cloud: its row's text hidden until the cloud lands
            const wid = root.todo("water plants").id, wd = l.view.itemAtIndex(l.rows.findIndex(r => r.id === wid))
            if (l.arriving !== wid || f.grains._count < 16) return root.fail("no add-flight: " + l.arriving + " / " + f.grains._count)
            if (!wd || wd.textItem.opacity !== 0) return root.fail("the new row's text showed before its cloud landed " + (wd && wd.textItem.opacity) + " " + (wd && wd.modelData.id) + " " + wid)
            // a past time is refused, the text kept
            s.field.text = "late thing @today 00:01"
            root.key(Qt.Key_Return)
            if (root.todo("late thing") || s.field.text === "" || s.status.indexOf("[!]") !== 0) return root.fail("past time: " + s.status)
            s.field.text = "dentist @fri 14:30"
            if (s.status.indexOf("14:30") < 0) return root.fail("date hint: " + s.status)
            root.key(Qt.Key_Return)
            const d = root.todo("dentist")
            if (!d || d.day === "" || !(d.remindAt > 0)) return root.fail("dated to-do: " + JSON.stringify(d))
            // Down enters the list, Up on the first row goes back to the field
            root.key(Qt.Key_Down)
            if (!l.listFocused || l.selectedId !== d.id) return root.fail("Down: " + l.selectedId)
            root.key(Qt.Key_Down)
            if (l.selectedId !== root.todo("water plants").id) return root.fail("Down in the list: " + l.selectedId)
            root.key(Qt.Key_Up); root.key(Qt.Key_Up)
            if (!s.field.activeFocus) return root.fail("Up on the first row did not return to the field")
            // Space ticks: saved at once, struck, still in the open list while the strike runs
            root.key(Qt.Key_Down); root.key(Qt.Key_Down)
            const w = root.todo("water plants")
            root.key(Qt.Key_Space)
            if (!root.todo("water plants").done || !root.todo("water plants").doneAt) return root.fail("Space did not tick")
            if (!l.leaving[w.id] || !l.groups.open.some(n => n.id === w.id)) return root.fail("the ticked row left before its strike")
            if (Theme.settled && !(l.strikeT < 1)) return root.fail("strike not animating: " + l.strikeT)
            root.next()
            break
        }
        case 4: {   // the strike done: the to-do is in the done row
            const l = s.list
            if (Object.keys(l.leaving).length) { if (root.at(40)) root.fail("strike never ended"); return }
            // the ticked row burst into grains as it folded away; the add-flights have landed
            if (f.grains._count < 16) return root.fail("no tick burst: " + f.grains._count)
            if (l.arriving !== "") return root.fail("a new row's text still hidden: " + l.arriving)
            if (l.groups.open.some(n => n.text === "water plants")) return root.fail("ticked row still open")
            if (!l.rows.some(r => r.head && r.count === 2)) return root.fail("done row count")
            if (l.selectedId === "" || !l.listFocused) return root.fail("selection lost after the tick")
            // the done row folds open; Space on a done one unticks it
            if (!root.pickRow("__done")) return root.fail("no done row to pick")
            root.key(Qt.Key_Space)
            if (!l.doneOpen || !l.rows.some(r => r.done && r.text === "water plants")) return root.fail("done row did not open")
            root.key(Qt.Key_Down)
            const back = l.current()
            if (!back || !back.done) return root.fail("Down did not reach a done row")
            root.key(Qt.Key_Space)
            if (NotesService.items.find(n => n.id === back.id).done) return root.fail("Space on a done row did not untick")
            // a click on a row ticks it and moves the keys to the list: Space / Delete act on the to-do, not the pad
            s.focusScratch()
            const pad0 = NotesService.padText
            const mi = l.rows.findIndex(r => r.id === "t_milk")
            const md = l.view.itemAtIndex(mi)
            if (!md) return root.fail("no delegate for buy milk")
            keys.mouseClick(md, 60, md.height / 2, Qt.LeftButton, Qt.NoModifier, -1)
            if (!l.listFocused || l.selectedId !== "t_milk" || !root.todo("buy milk").done) return root.fail("click: focus " + l.listFocused + " sel " + l.selectedId)
            root.key(Qt.Key_Space)
            if (root.todo("buy milk").done || NotesService.padText !== pad0) return root.fail("Space after a click went to the pad or did not untick")
            root.key(Qt.Key_Delete)
            if (NotesService.items.some(n => n.id === "t_milk")) return root.fail("Delete did not remove")
            // a printable key in the list types into the field
            root.key(Qt.Key_X)
            if (s.field.text !== "x" || !s.field.activeFocus) return root.fail("typing in the list: " + s.field.text)
            // Ctrl+E (from the list) parks the field and opens the full view
            s.field.text = "half a thought"
            root.key(Qt.Key_Down)
            Ui.notesSideOpen = true
            root.key(Qt.Key_E, Qt.ControlModifier)
            if (!Ui.notesOpen || Ui.noteSideTodoDraft !== "half a thought") return root.fail("Ctrl+E: " + Ui.notesOpen + " " + Ui.noteSideTodoDraft)
            if (Ui.notesSideOpen) return root.fail("Ctrl+E left the side panel open")
            Ui.notesOpen = false
            Ui.noteSideTodoDraft = ""
            // the [!] line when the pad cannot be saved
            NotesService.padError = "SCRATCH NOT SAVING"
            if (!s.padWarning.visible || s.padWarning.text !== "[!] SCRATCH NOT SAVING") return root.fail("pad warning not shown")
            NotesService.padError = ""
            // Esc from the scratch, mid-typing: closes, the pad is on disk, the field parked
            s.field.text = "keep me"
            s.focusScratch()
            root.key(Qt.Key_Exclam, Qt.ShiftModifier)
            root.key(Qt.Key_Escape)
            if (root.open) return root.fail("Esc did not close")
            if (Ui.noteSideTodoDraft !== "keep me") return root.fail("field not parked: " + Ui.noteSideTodoDraft)
            root.next()
            break
        }
        case 5:
            if (f.unfoldT > 0 || !root.at(6)) return
            extPad.reload()
            if (extPad.text() !== "first pad line\nhi!") return root.fail("pad on disk after Esc: " + JSON.stringify(extPad.text()))
            loader.active = false
            root.open = true
            loader.active = true
            root.next()
            break
        case 6: {   // reopened: the parked field and the pad are back, the scratch has the keys
            if (!f.ready || f.unfoldT < 1) return
            if (s.field.text !== "keep me" || Ui.noteSideTodoDraft !== "") return root.fail("draft not restored: " + s.field.text)
            if (s.scratch.text !== "first pad line\nhi!" || !s.scratch.activeFocus) return root.fail("scratch after reopen: " + s.scratch.text)
            // reduced motion: a tick moves at once, no strike
            ShellState.set("theme", "reducedMotion", true)
            const ink = s.list.groups.open.find(n => n.id === "t_ink")
            s.list.tick(ink)
            if (!root.todo("call the ink shop").done || Object.keys(s.list.leaving).length) return root.fail("reduced-motion tick")
            const keep = s.field.text
            s.field.text = "quiet add"
            s.submit()
            if (!root.todo("quiet add") || s.list.arriving !== "" || f.grains._count !== 0) return root.fail("reduced motion: an add-flight or grains")
            s.field.text = keep
            ShellState.set("theme", "reducedMotion", false)
            // a repeating to-do: Space strikes it and moves it on (still open), a 2nd Space never skips one, Ctrl+Z takes it back
            const today = TimeService.dayKey(new Date()), rc = NotesService.capture("stretch @daily", "todo")
            if (!rc.ok || !s.list.enter() || !root.pickRow(rc.id)) return root.fail("repeat row: " + JSON.stringify(rc))
            root.key(Qt.Key_Space)
            const r1 = NotesService.items.find(n => n.id === rc.id)
            if (!r1 || r1.done || r1.day === today || !s.list.advanced || s.list.advanced.text.indexOf("NEXT \xb7 ") !== 0) return root.fail("repeat tick: " + JSON.stringify(r1) + " " + JSON.stringify(s.list.advanced))
            if (!s.list.leaving[rc.id]) return root.fail("a repeat tick drew no strike")
            root.key(Qt.Key_Space)
            if (NotesService.items.find(n => n.id === rc.id).day !== r1.day) return root.fail("a second Space skipped an occurrence")
            root.key(Qt.Key_Z, Qt.ControlModifier)
            const r2 = NotesService.items.find(n => n.id === rc.id)
            if (r2.day !== today || s.list.advanced !== null || Object.keys(s.list.leaving).length) return root.fail("Ctrl+Z did not undo the advance: " + JSON.stringify(r2))
            s.focusScratch()
            // teardown without a close: the pad still lands, the field is parked
            root.key(Qt.Key_Z)
            if (NotesService.padText !== "first pad line\nhi!z") return root.fail("Z not typed into the scratch: " + JSON.stringify(NotesService.padText) + " focus " + s.scratch.activeFocus)
            loader.active = false
            if (Ui.noteSideTodoDraft !== "keep me") return root.fail("field not parked at teardown: " + Ui.noteSideTodoDraft)
            root.next()
            break
        }
        case 7:
            if (!root.at(6)) return   // the pad on disk is read by node after the shell quits
            console.log("CHECK_PASS")
            Qt.quit()
        }
    }
}
`)
    const env = { ...process.env, HOME: homeDir, XDG_CONFIG_HOME: join(homeDir, ".config"), XDG_CACHE_HOME: join(homeDir, ".cache"),
        XDG_STATE_HOME: join(homeDir, ".local/state"), XDG_RUNTIME_DIR: runDir, QT_QPA_PLATFORM: "offscreen",
        CHAMELEON_STATE_DIR: stateDir, PATH: binDir + ":" + (process.env.PATH || "") }
    for (const k of ["WAYLAND_DISPLAY", "DISPLAY", "HYPRLAND_INSTANCE_SIGNATURE", "DBUS_SESSION_BUS_ADDRESS"]) delete env[k]
    const r = spawnSync(qsBin, ["--no-color", "-p", shellDir], { env, encoding: "utf8", timeout: 40000, killSignal: "SIGKILL" })
    const out = (r.stdout || "") + (r.stderr || "")
    if (process.env.DBG) console.log(out)
    const bad = out.split(/\r?\n/).filter(l => /TypeError|ReferenceError|SyntaxError|is not a type|Binding loop|Cannot assign|Unable to assign|CHECK_FAIL|NotesSide.*(Error|error)|SideTodoList.*(Error|error)/.test(l))
    assert.ok(r.status === 0 && !bad.length && out.includes("CHECK_PASS"), "offscreen: code=" + r.status + " " + ([...new Set(bad)].slice(0, 8).join(" ; ") || out.slice(-2000)))
    const notes = JSON.parse(readFileSync(join(stateDir, "notes.json"), "utf8")).notes
    assert.ok(notes.some(n => n.text === "dentist" && n.kind === "todo") && !notes.some(n => n.id === "t_milk"), "notes.json on disk")
    assert.equal(readFileSync(join(stateDir, "notes-pad.txt"), "utf8"), "first pad line\nhi!z")
    console.log("PASS offscreen (real key events): early keys into the scratch, Tab switching, add / refuse / date a to-do, Up/Down, Space strike → done row, untick, Delete, type-through, Ctrl+E, Esc and teardown keep every text, [!] pad line, reduced motion; ink: caret shed ≤ 12 a key, a 200-key flood under the cap, the add-flight hides the new row's text until it lands, the tick burst, none with reduced motion")
} finally {
    rmSync(dir, { recursive: true, force: true })
}
