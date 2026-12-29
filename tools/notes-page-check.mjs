#!/usr/bin/env node
// notes-page-check — the page of notes and the quick note (modules/notes): static wiring (the host keeps each window until its ink
// has settled, mask, keyboard and grab, the bar module and IPC) and three isolated offscreen Quickshells (fake HOME,
// CHAMELEON_STATE_DIR in a temp dir, a fake tools/hypr-query.sh fed from a file, real key events) that run at once:
//   track   the window it lies beside: picked at open, followed, lost, a late first snapshot, reopen, a drop-down; the one-overlay rule
//   page    writing, ticking, deleting and undoing, opening a note and its saving, wide and narrow, days, scratch, search, drafts
//   graph   the Vault and the graph with a real pointer: opening, joining, cutting, moving, a new note, [[ ]] in the text, projects, undo
// The ink itself needs a GPU: here every change is immediate, as with Reduced motion.
// Run: node tools/notes-page-check.mjs   (DBG=1 prints the shells' logs)
import assert from "node:assert/strict"
import { chmodSync, mkdirSync, mkdtempSync, readFileSync, readdirSync, rmSync, symlinkSync, writeFileSync } from "node:fs"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { spawn, spawnSync } from "node:child_process"
import { fileURLToPath } from "node:url"

const root = fileURLToPath(new URL("..", import.meta.url))
const read = f => readFileSync(join(root, f), "utf8")

const host = read("modules/notes/NotesHost.qml"), win = read("modules/notes/NotesWindow.qml"), glass = read("services/hypr/HyprGlassConfig.js"), mod = read("modules/bar/NotesModule.qml")
assert.match(host, /active: Ui\.notesOpen \|\| Ui\.notesSideOpen \|\| Ui\.notesAlive; source: Qt\.resolvedUrl\("NotesWindow\.qml"\)/, "the page's window is kept while its ink settles")
assert.match(win, /WlrLayershell\.namespace: "chameleon-notes-side"/)
assert.ok(!glass.includes("-side)?"), "the smoke is not blurred: its loose edge would show a box")
assert.match(win, /mask: Region \{ item: win\.open \? page\.panel : null \}/, "input only on the page, none while it goes")
assert.match(win, /keyboardFocus: win\.open \? win\.keyFocus : WlrKeyboardFocus\.None/, "the keyboard drops the moment it closes")
assert.match(win, /Date\.now\(\) - win\.openedAt > 250/, "the grab's 250 ms open guard")
assert.match(win, /win\.grabOn = false; Qt\.callLater\(\(\) => win\.grabOn = true\)/, "a grab cleared by the opening click is armed again")
assert.match(read("shell.qml"), /function notes\(\): void \{ if \(Ui\.notesOpen\) Ui\.notesOpen = false; else Ui\.notesSideOpen = !Ui\.notesSideOpen \}/, "IPC notes() toggles")
assert.match(mod, /Qt\.RightButton\) Ui\.toggleNotesSide\(\)/); assert.match(mod, /else Ui\.notesOpen = true/)
for (const f of readdirSync(join(root, "modules/notes"))) {
    const s = read("modules/notes/" + f)
    assert.ok(!/hudMuted/.test(s), f + ": hudMuted blacks out under hudContrast dark")
    if (/^Notes/.test(f)) assert.ok(!/repeat: true[^\n]*running: true/.test(s), f + ": a timer that never rests")
}
for (const f of ["NotesTurn", "NotesFly"]) assert.match(read(`modules/notes/${f}.qml`), /FrameAnimation \{\s*running: \w+\.busy/, f + " runs only while something moves")
console.log("PASS static wiring")

const qsBin = ["quickshell", "qs"].find(cmd => spawnSync(cmd, ["--version"], { stdio: "ignore" }).status === 0)
if (!qsBin) { console.error("[!] quickshell/qs not found"); process.exit(3) }
const top = mkdtempSync(join(tmpdir(), "cham-notes-page-"))

const HEAD = (fake) => `import QtQuick
import QtTest
import Quickshell
import Quickshell.Io
import qs.services
import qs.modules.notes

ShellRoot {
    id: root
    settings.watchFiles: false
    property int phase: 0
    property bool busy: false
    property int ticks: 0
    property int mark: 0
    property int snaps: 0
    property int snapMark: 0
    property int gone: 0
    property int special: 0
    property string keep: ""
    readonly property var scr: ({ x: 8, y: 0, w: 1904, h: 1072, top: 48 })
    readonly property var monFeed: [{ id: 0, specialWorkspace: root.special ? { address: "0x1", type: "special", name: "special:term" } : { address: "", type: "", name: "" } }]
    function fail(m) { console.log("CHECK_FAIL " + root.phase + ": " + m); Qt.quit() }
    function ok(c, m) { if (!c) throw new Error("CHECK_FAIL " + root.phase + ": " + m) }
    function key(k, mods) { keys.keyClick(k, mods || Qt.NoModifier, -1) }
    function type(s) { for (const c of s) keys.keyClickChar(c, Qt.NoModifier, -1) }
    function find(t) { return NotesService.items.find(i => i.text === t) }
    function at(n) { return root.ticks - root.mark >= n }
    function next() { root.mark = root.ticks; root.phase++ }
    function win(addr, x, y, w, h, ws) { return { address: addr, class: "firefox", title: "Monitors", at: [x, y], size: [w, h], monitor: 0, mapped: true, hidden: false, workspace: { id: ws || 1, name: (ws || 1) < 0 ? "special:term" : String(ws || 1) } } }
    function feed(active, clients, ws) { fakeFile.setText('{"id":' + (ws || 1) + ',"monitorID":0}\\n---\\n' + JSON.stringify(active) + "\\n---\\n" + JSON.stringify(clients) + "\\n") }
    TestEvent { id: keys }
    Connections { target: Hypr; function onWindowsUpdated() { root.snaps++ } }
    FileView { id: fakeFile; path: "${fake}"; blockWrites: true }
    FileView { id: delayFile; path: "${fake}.delay"; blockWrites: true }
    FloatingWindow {
        implicitWidth: 1920; implicitHeight: 1080; visible: true
        Loader { id: loader; anchors.fill: parent; focus: true; active: false; sourceComponent: NotesPage { focus: true; screenRect: root.scr; track.monitorFeed: root.monFeed; onGone: root.gone++ } }
    }
    Timer {
        interval: 50; repeat: true; running: true
        onTriggered: {
            if (root.busy) return
            root.busy = true
            if (++root.ticks > 500) return root.fail("timed out")
            try { root.step(loader.item) } catch (e) { console.log(String(e).indexOf("CHECK_FAIL") >= 0 ? String(e) : "CHECK_FAIL " + root.phase + ": " + e); Qt.quit() } finally { root.busy = false }
        }
    }
`
const notes = [
    { id: "n_note", kind: "note", text: "Trip plan", body: "pack light", createdAt: 5, updatedAt: 50 },
    { id: "n_two", kind: "note", text: "Paint", body: "two coats", createdAt: 4, updatedAt: 40 },
    { id: "n_do", kind: "todo", text: "ring the bank", createdAt: 3, updatedAt: 30 },
    { id: "n_done", kind: "todo", text: "return the drill", done: true, doneAt: 2, createdAt: 2, updatedAt: 20 }]

const TRACK = `
    // beside: the page's outer box, its loose edge reaching 16 px over the window's side
    function beside(p, x, side) { return Math.abs(p.outer.x - x) < 1 && p.outer.side === side }
    function step(p) {
        switch (root.phase) {
        case 0:
            if (!NotesService._loaded) return
            for (const k of ["notesOpen", "notesSideOpen", "noteCaptureOpen", "notesOpen", "launcherOpen"]) {
                Ui[k] = true
                root.ok(["notesOpen", "notesSideOpen", "noteCaptureOpen", "launcherOpen"].filter(o => Ui[o]).join() === k, "one overlay at a time: " + k)
            }
            Ui.launcherOpen = false
            Ui.toggleNotesSide(); root.ok(Ui.notesSideOpen, "toggle opens")
            Ui.toggleNotesSide(); root.ok(!Ui.notesSideOpen, "toggle closes")
            Ui.notesSideGrabClosedAt = Date.now(); Ui.toggleNotesSide()
            root.ok(!Ui.notesSideOpen, "the click that closed it opened it again")
            Ui.notesSideGrabClosedAt = 0
            loader.active = true
            root.next(); break
        case 1:
            if (!root.at(4)) return
            root.ok(Hypr.windowUsers === 0 && !p.shown, "closed, it follows nothing")
            root.feed(root.win("0xa", 1000, 100, 700, 600), [root.win("0xa", 1000, 100, 700, 600)])
            Ui.notesSideOpen = true
            root.ok(p.pane.field.activeFocus, "ready to type at once")
            root.next(); break
        case 2:
            if (!p.shown) return
            root.ok(Hypr.windowUsers === 1, "holds the window feed")
            root.ok(p.track.trackedAddr === "0xa" && root.beside(p, 1000 + 16 - 522, "left"), "left of the window: " + JSON.stringify(p.outer))
            root.ok(p.book.win && p.book.win.app === "firefox", "tagged with it")
            root.feed(root.win("0xa", 100, 100, 800, 600), [root.win("0xa", 100, 100, 800, 600)]); Hypr.refreshWindows()
            root.next(); break
        case 3:
            if (!root.beside(p, 884, "right")) { root.ok(!root.at(40), "did not follow the move " + JSON.stringify(p.outer)); return }
            root.ok(p.outer.y === 100 && p.outer.h === 600, "as high as the window")
            root.feed(root.win("0xe", 300, 300, 500, 500, 2), [root.win("0xa", 100, 100, 800, 600), root.win("0xe", 300, 300, 500, 500, 2)], 2); Hypr.refreshWindows()
            root.next(); break
        case 4:   // another workspace: the screen's right edge
            if (!root.beside(p, 1390, "right")) { root.ok(!root.at(40), "hidden window, not at the edge " + JSON.stringify(p.outer)); return }
            root.feed(root.win("0xa", 100, 100, 800, 600), [root.win("0xa", 100, 100, 800, 600)]); Hypr.refreshWindows()
            root.next(); break
        case 5:
            if (!root.beside(p, 884, "right")) { root.ok(!root.at(40), "did not come back"); return }
            root.feed(root.win("0xb", 1200, 300, 500, 500), [root.win("0xb", 1200, 300, 500, 500)])
            root.snapMark = root.snaps; Hypr.refreshWindows()
            root.next(); break
        case 6:   // gone from one snapshot is a gap, from two it is closed; not the newly focused one
            if (root.snaps === root.snapMark) return
            if (root.snaps === root.snapMark + 1) { root.ok(root.beside(p, 884, "right"), "one missing snapshot moved it"); return }
            root.ok(root.beside(p, 1390, "right") && p.track.trackedAddr === "0xa" && p.book.win.addr === "0xa", "closed window: " + JSON.stringify(p.outer))
            Ui.notesSideOpen = false
            root.ok(root.gone === 1 && !p.shown, "gone once: " + root.gone)
            root.next(); break
        case 7:
            root.ok(Hypr.windowUsers === 0, "feed not released")
            delayFile.setText("1.2\\n")
            root.feed(root.win("0xc", 1000, 100, 700, 600), [root.win("0xc", 1000, 100, 700, 600)])
            Ui.notesSideOpen = true
            root.next(); break
        case 8:   // no snapshot within 400 ms: it shows anyway, and a late one still picks the window
            if (!p.shown) { root.ok(!root.at(14), "waited too long"); return }
            root.ok(p.track.trackedAddr === "" || root.at(10), "the snapshot came too early to test")
            if (p.track.trackedAddr !== "0xc") { root.ok(!root.at(60), "the late snapshot was not used"); return }
            delayFile.setText("")
            Ui.notesSideOpen = false
            root.special = -98
            root.feed(root.win("0xs", 100, 100, 800, 600, -98), [root.win("0xs", 100, 100, 800, 600, -98)])
            Ui.notesSideOpen = true
            root.next(); break
        case 9:   // reopened: the window focused now, here a drop-down
            if (p.track.trackedAddr !== "0xs" || !p.shown) { root.ok(!root.at(60), "kept the old window " + p.track.trackedAddr); return }
            if (!root.beside(p, 884, "right")) { root.ok(!root.at(20), "drop-down " + JSON.stringify(p.outer)); return }
            root.special = 0
            root.feed(root.win("0xc", 1000, 100, 700, 600), [root.win("0xc", 1000, 100, 700, 600), root.win("0xs", 100, 100, 800, 600, -98)]); Hypr.refreshWindows()
            root.next(); break
        case 10:
            if (!root.beside(p, 1390, "right")) { root.ok(!root.at(40), "drop-down hidden, page still there"); return }
            console.log("CHECK_PASS"); Qt.quit()
        }
    }
}
`
const PAGE = `
    function step(p) {
        const b = p ? p.book : null, l = p ? p.pane : null, s = p ? p.sheet : null
        switch (root.phase) {
        case 0:
            if (!NotesService._loaded) return
            root.feed(root.win("0xa", 100, 100, 800, 600), [root.win("0xa", 100, 100, 800, 600)])
            loader.active = true
            Ui.noteDraft = "left over"
            Ui.notesSideOpen = true
            root.next(); break
        case 1: {
            if (!p.shown || !p.track.tag) return
            root.ok(l.field.text === "left over" && Ui.noteDraft === "", "the draft came back")
            l.setLine("")
            root.ok(b.keys.join() === "h:Any time,n_do,h:Notes,n_note,n_two", "rows " + b.keys.join())
            root.type("pay rent friday 14:30")
            root.ok(b.hint(l.field.text).indexOf("To-do, ") === 0, "hint " + b.hint(l.field.text))
            root.key(Qt.Key_Return)
            const n = root.find("pay rent")
            root.ok(n && n.kind === "todo" && n.day && n.remindAt > Date.now() && n.src.addr === "0xa", "kept " + JSON.stringify(n))
            root.ok(l.field.text === "" && l.field.activeFocus && l.awayKey === "", "ready for the next")
            root.type("book the ferry @2020-01-01 10:00"); root.key(Qt.Key_Return)
            root.ok(b.fault.indexOf("[!] ") === 0 && l.field.text !== "" && !root.find("book the ferry"), "refused, words kept: " + b.fault)
            l.setLine("")
            root.ok(b.fault === "", "typing clears it")
            // into the rows: tick, undo, delete, undo
            root.key(Qt.Key_Down)
            const first = l.cur
            root.ok(first !== "" && l.list.activeFocus && b.byKey[first].n, "Down goes into the rows")
            while (l.cur !== "n_do") root.key(Qt.Key_Down)
            root.key(Qt.Key_Space)
            root.ok(b.item("n_do").done && b.keys.indexOf("n_do") < 0 && l.cur === "n_note" && b.undoStep, "ticked, the next row has the keyboard: " + l.cur)
            root.key(Qt.Key_Z, Qt.ControlModifier)
            root.ok(!b.item("n_do").done && !b.undoStep, "undone")
            root.key(Qt.Key_Delete)
            root.ok(!b.item("n_note") && l.cur === "n_two", "deleted " + l.cur)
            root.key(Qt.Key_Z, Qt.ControlModifier)
            root.ok(b.item("n_note") && b.item("n_note").body === "pack light" && b.item("n_note").updatedAt === 50, "back whole")
            root.key(Qt.Key_Right); root.ok(b.menuKey === "n_two", "the row's own menu")
            root.key(Qt.Key_Escape); root.ok(b.menuKey === "" && Ui.notesSideOpen, "Esc closes the menu first")
            b.swapKind("n_two"); root.ok(b.item("n_two").kind === "todo" && b.undo() && b.item("n_two").kind === "note", "kind and back")
            root.type("x"); root.ok(l.field.activeFocus && l.field.text === "x", "typing in the rows goes to the line")
            root.key(Qt.Key_Backspace)
            // a repeating to-do moves on; undo brings the day back
            const id = NotesService.capture("water plants every day", "jot", null).id, day = b.item(id).day
            root.ok(b.tick(id) && !b.item(id).done && b.item(id).day !== day && b.undo() && b.item(id).day === day, "a repeating one")
            root.next(); break
        }
        case 2:
            l.select("n_note"); root.key(Qt.Key_Return)
            root.ok(p.openId === "n_note" && s.visible && !l.visible && s.bodyField.activeFocus, "a note open")
            root.type("!")
            root.ok(s.dirty && s.bodyText === "pack light!", "typed at the end, nothing lost: " + s.bodyText)
            root.next(); break
        case 3:
            if (s.dirty) { root.ok(!root.at(30), "never saved by itself"); return }
            root.ok(b.item("n_note").body === "pack light!", "saved")
            s.titleField.forceActiveFocus(); root.key(Qt.Key_A, Qt.ControlModifier); root.type("New"); root.key(Qt.Key_Return)
            root.ok(s.bodyField.activeFocus, "Enter in the title goes to the page")
            root.key(Qt.Key_Escape)
            root.ok(p.openId === "" && b.item("n_note").text === "New" && l.cur === "n_note" && l.list.activeFocus, "Esc: back at its row, saved")
            // refused: the words stay, a second Esc drops them; at a close they wait
            p.openNote("n_two"); root.type("?")
            NotesService._blocked = true; NotesService.saveError = "NOTES FULL"
            root.key(Qt.Key_Escape)
            root.ok(p.openId === "n_two" && s.fault === "[!] Notes full", "a refused save keeps it open: " + s.fault)
            p.close()
            root.ok(Ui.noteSideEditorDraft && Ui.noteSideEditorDraft.body === "two coats?", "parked")
            NotesService._blocked = false; NotesService.saveError = ""
            Ui.notesSideOpen = true
            root.next(); break
        case 4:
            if (!p.shown) return
            root.ok(p.openId === "n_two" && s.bodyText === "two coats?" && !Ui.noteSideEditorDraft, "and is back")
            root.key(Qt.Key_Escape)
            root.ok(b.item("n_two").body === "two coats?" && p.openId === "", "saved now")
            // wide and back
            l.focusLine(); root.key(Qt.Key_E, Qt.ControlModifier)
            root.ok(p.wide && Ui.notesOpen && !Ui.notesSideOpen && p.box.width > 1000 && l.visible && s.visible && p.openId !== "", "wide, the first note beside the list")
            p.openNote("n_two"); root.ok(p.openId === "n_two" && l.visible, "another one")
            b.drop("n_two")
            root.next(); break
        case 5:
            if (!root.at(2)) return
            root.ok(p.openId === "n_note", "the open one was deleted: the next is shown, " + p.openId)
            b.undo()
            root.key(Qt.Key_Escape)
            root.ok(!p.wide && Ui.notesSideOpen && p.openId === "" && root.gone === 1, "Esc makes it narrow again")
            // the five words
            l.focusLine()
            root.key(Qt.Key_Tab, Qt.ControlModifier); root.ok(b.tab === "todo" && b.keys.indexOf("n_done") > 0 && b.keys.indexOf("n_note") < 0, "To do")
            root.type("buy milk"); root.key(Qt.Key_Return); root.ok(root.find("buy milk").kind === "todo", "written there: a to-do")
            l.setTab("days"); b.day = b.week7[2]
            root.type("post the parcel"); root.key(Qt.Key_Return)
            root.ok(root.find("post the parcel").day === b.week7[2] && b.keys.length === 2 + b.rows.filter(r => r.n && r.n.text !== "post the parcel").length, "written under a day")
            TimeService.addNote(b.week7[3], "from the calendar", "")
            b.day = b.week7[3]
            const t = b.rows.find(r => r.n && r.n.time)
            root.ok(t && t.n.text === "from the calendar" && !t.open, "the calendar's own lines")
            root.ok(b.drop(t.key) && !b.byKey[t.key] && b.undo() && b.rows.some(r => r.n && r.n.time), "deleted and back")
            l.setTab("scratch"); root.ok(l.pad.visible && l.pad.edit.activeFocus, "Scratch")
            root.type("abc"); root.ok(NotesService.padText === "abc", "kept as typed: " + NotesService.padText)
            root.key(Qt.Key_F, Qt.ControlModifier); root.ok(b.finding && l.field.activeFocus, "search")
            root.type("coats"); root.ok(b.keys.join() === "h:1 found,n_two", "found " + b.keys.join())
            root.key(Qt.Key_Escape); root.ok(!b.finding && l.field.text === "" && Ui.notesSideOpen, "Esc leaves the search")
            l.focusLine(); root.type("half a"); root.key(Qt.Key_Escape)
            root.ok(!Ui.notesSideOpen && Ui.noteDraft === "half a" && root.gone === 2, "closed, the line waits")
            Ui.noteDraft = ""
            Ui.noteOpenId = "n_two"; Ui.notesOpen = true      // the launcher
            root.next(); break
        case 6:
            if (!p.shown) return
            root.ok(p.wide && p.openId === "n_two" && Ui.noteOpenId === "", "the launcher's item")
            root.key(Qt.Key_Escape)
            root.ok(!Ui.notesOpen && !Ui.notesSideOpen && root.gone === 3, "opened wide, Esc closes")
            console.log("CHECK_PASS"); Qt.quit()
        }
    }
}
`
const GRAPH = `
    function spot(p, id) { const m = p.map, o = m.dots[id]; return Qt.point(m.sx(o), m.sy(o)) }
    function pull(p, a, x, y) { const f = root.spot(p, a); keys.mousePress(p.map, f.x, f.y, Qt.LeftButton, Qt.NoModifier, -1); keys.mouseMove(p.map, f.x + 9, f.y + 9, -1, Qt.LeftButton, Qt.NoModifier); keys.mouseMove(p.map, x, y, -1, Qt.LeftButton, Qt.NoModifier) }
    function let_(p, x, y) { keys.mouseRelease(p.map, x, y, Qt.LeftButton, Qt.NoModifier, -1) }
    function tap(p, x, y) { keys.mouseClick(p.map, x, y, Qt.LeftButton, Qt.NoModifier, -1) }
    function joined(b, a, c) { return (b.web.near[a] || []).indexOf(c) >= 0 }
    function step(p) {
        const b = p ? p.book : null, l = p ? p.pane : null, s = p ? p.sheet : null, m = p ? p.map : null
        switch (root.phase) {
        case 0:
            if (!NotesService._loaded) return
            root.feed(root.win("0xa", 100, 100, 800, 600), [root.win("0xa", 100, 100, 800, 600)])
            loader.active = true; Ui.notesOpen = true
            root.next(); break
        case 1: {
            if (!p.shown || !root.at(3) || m.busy && !root.at(80)) return
            root.ok(p.mapped && m.visible && b.web.nodes.length === 3 && Object.keys(m.dots).length === 3 && !m.busy, "a dot for all that is open, at rest: " + [p.mapped, p.box.width, m.visible, m.width, m.height, m.live, b.web.nodes.length, Object.keys(m.dots).length, m.heat, m.busy])
            const at = root.spot(p, "n_two")
            root.tap(p, at.x, at.y)
            root.ok(p.openId === "n_two" && s.visible, "a click opens it: " + p.openId)
            root.next(); break
        }
        case 2: {
            if (!root.at(3) || m.busy && !root.at(120)) return
            const to = root.spot(p, "n_do")
            root.pull(p, "n_two", to.x, to.y)
            root.ok(m.drag && m.drag.over === "n_do", "over the other dot")
            root.let_(p, to.x, to.y)
            root.ok(root.joined(b, "n_two", "n_do") && b.undoStep && NotesVault.vault.ties.length === 1, "joined")
            root.next(); break
        }
        case 3: {   // cut on its line, undo, then to Home by its name
            if (!root.at(4) || m.busy && !root.at(120)) return
            const a = root.spot(p, "n_two"), c = root.spot(p, "n_do")
            root.tap(p, (a.x + c.x) / 2, (a.y + c.y) / 2)
            root.ok(!root.joined(b, "n_two", "n_do"), "a click on the line cuts it")
            root.ok(b.undo() && root.joined(b, "n_two", "n_do"), "and undo joins them")
            root.next(); break
        }
        case 4: {
            if (!root.at(4) || m.busy && !root.at(120)) return
            const h = m.heads.home
            root.pull(p, "n_note", h.x + 4, h.y + 4); root.ok(m.drag.place === "home", "over the name"); root.let_(p, h.x + 4, h.y + 4)
            root.ok(NotesVault.placeOf("n_note") === "home" && JSON.stringify(b.item("n_note")).indexOf("home") < 0, "moved, notes.json as it was")
            root.next(); break
        }
        case 5: {   // an empty spot: a new note, joined, its title ready to write
            if (!root.at(4) || m.busy && !root.at(120)) return
            root.pull(p, "n_note", m.width - 30, m.height - 60); root.ok(!m.drag.over && !m.drag.place, "nothing there"); root.let_(p, m.width - 30, m.height - 60)
            root.next(); break
        }
        case 6: {
            if (!root.at(4) || m.busy && !root.at(120)) return
            root.keep = p.openId
            root.ok(root.keep !== "n_two" && root.joined(b, root.keep, "n_note") && NotesVault.placeOf(root.keep) === "home" && s.titleField.activeFocus, "a new one beside it")
            root.type("Harbour")
            // [[ in the text offers names and joins
            s.focusPage(); root.type("see [[pai"); root.next(); break
        }
        case 7: {
            if (!root.at(3)) return
            root.ok(s.links.asking, "names are offered")
            root.key(Qt.Key_Return)
            root.ok(s.bodyText === "see [[Paint]]", "finished: " + s.bodyText)
            root.ok(b.item(root.keep).text === "Harbour" && root.joined(b, root.keep, "n_two"), "joined by its text")
            root.next(); break
        }
        case 8: {   // another title: the text that names it follows; a cut takes the brackets
            if (!root.at(3)) return
            root.ok(s.links.marks.length === 3, "a line under it, its brackets step back: " + s.links.marks.length)
            p.openNote("n_two"); s.titleField.forceActiveFocus(); root.key(Qt.Key_A, Qt.ControlModifier); root.type("Colour")
            p.openNote(root.keep)
            root.ok(b.item("n_two").text === "Colour" && s.bodyText === "see [[Colour]]", "follows the title: " + s.bodyText)
            p.part(root.keep, "n_two")
            root.ok(b.item(root.keep).body === "see Colour" && !root.joined(b, root.keep, "n_two"), "cut")
            root.next(); break
        }
        case 9: {
            if (!root.at(3)) return
            root.ok(s.bodyText === "see Colour" && b.undo() && root.joined(b, root.keep, "n_two"), "the open page shows it; undo")
            // the Vault: a project, a line written into it, its rows, its end
            l.setTab("vault")
            root.ok(b.keys.join() === "p:home,h:Projects,new,p:misc", "places " + b.keys.join())
            const id = b.addPlace("Radio show"); b.openPlace(id)
            root.ok(b.place === id && m.sel === id && b.byKey["p:" + id].open, "open, and alone in the graph")
            l.focusLine(); root.type("jingles"); root.ok(b.hint(l.field.text) === "Note, in Radio show", b.hint(l.field.text)); root.key(Qt.Key_Return)
            root.ok(NotesVault.placeOf(root.find("jingles").id) === id && b.byKey[root.find("jingles").id], "kept there")
            root.type("lemons #home"); root.key(Qt.Key_Return)
            root.ok(NotesVault.placeOf(root.find("lemons").id) === "home" && b.place === "home", "a # names the place")
            root.ok(b.renamePlace(id, "Late radio") && NotesVault.nameOf(id) === "Late radio" && !b.renamePlace(id, "Home"), "renamed, not to a name that is taken")
            root.ok(b.dropPlace(id) && NotesVault.placeOf(root.find("jingles").id) === "misc" && b.undo() && NotesVault.placeOf(root.find("jingles").id) === id, "deleted: its notes in Misc; undo")
            root.key(Qt.Key_G, Qt.ControlModifier)
            root.ok(p.mapFull && m.width > 1000 && !l.visible && !s.visible, "the graph on the whole page")
            root.next(); break
        }
        case 10: {
            if (!root.at(4) || m.busy && !root.at(120)) return
            root.ok(m.dots.n_two && !m.busy, "drawn and at rest")
            root.key(Qt.Key_Escape); root.ok(!p.mapFull && l.visible && Ui.notesOpen, "Esc goes back to the note")
            root.ok(b.drop(root.keep) && !b.web.near[root.keep] && b.undo() && root.joined(b, root.keep, "n_note"), "deleted and back, still joined")
            const f = NotesVault.vault
            NotesVault._blocked = true
            root.ok(!b.join("n_note", "n_do") && b.fault !== "" && NotesVault.vault === f, "an unreadable file refuses: " + b.fault)
            NotesVault._blocked = false
            console.log("CHECK_PASS"); Qt.quit()
        }
        }
    }
}
`
function run(name, body) {
    const dir = join(top, name), homeDir = join(dir, "home"), binDir = join(dir, "bin"), runDir = join(dir, "run"), shellDir = join(dir, "shell"), stateDir = join(dir, "state"), fake = join(dir, "hypr-windows.txt")
    for (const d of [join(homeDir, ".config"), join(homeDir, ".cache"), binDir, runDir, join(shellDir, "tools"), stateDir]) mkdirSync(d, { recursive: true, mode: 0o700 })
    for (const d of ["services", "components", "presets", "modules"]) symlinkSync(join(root, d), join(shellDir, d))
    for (const [p, s] of [[join(binDir, "hyprctl"), "exit 0"], [join(shellDir, "tools/hypr-query.sh"), '[ "$1" = windows ] || exit 0\nd=$(cat "$CHAM_FAKE_HYPR.delay" 2>/dev/null)\n[ -n "$d" ] && sleep "$d"\ncat "$CHAM_FAKE_HYPR"']]) { writeFileSync(p, "#!/bin/sh\n" + s + "\n"); chmodSync(p, 0o755) }
    writeFileSync(fake, "{}\n---\n{}\n---\n[]\n")
    writeFileSync(join(stateDir, "notes.json"), JSON.stringify({ version: 1, notes }) + "\n")
    writeFileSync(join(stateDir, "notes-pad.txt"), "")
    writeFileSync(join(shellDir, "shell.qml"), HEAD(fake) + body)
    const env = { ...process.env, HOME: homeDir, XDG_CONFIG_HOME: join(homeDir, ".config"), XDG_CACHE_HOME: join(homeDir, ".cache"), XDG_STATE_HOME: join(homeDir, ".local/state"), XDG_RUNTIME_DIR: runDir,
        QT_QPA_PLATFORM: "offscreen", CHAMELEON_STATE_DIR: stateDir, CHAM_FAKE_HYPR: fake, PATH: binDir + ":" + (process.env.PATH || "") }
    for (const k of ["WAYLAND_DISPLAY", "DISPLAY", "HYPRLAND_INSTANCE_SIGNATURE", "DBUS_SESSION_BUS_ADDRESS"]) delete env[k]
    return new Promise(done => {
        const c = spawn(qsBin, ["--no-color", "-p", shellDir], { env }), t = setTimeout(() => c.kill("SIGKILL"), 40000)
        let out = ""
        c.stdout.on("data", d => out += d); c.stderr.on("data", d => out += d)
        c.on("close", code => { clearTimeout(t); done({ name, code, out }) })
    })
}
try {
    let failed = 0
    for (const r of await Promise.all([run("track", TRACK), run("page", PAGE), run("graph", GRAPH)])) {
        if (process.env.DBG) console.log(r.out)
        const bad = [...new Set(r.out.split(/\r?\n/).filter(l => /TypeError|ReferenceError|SyntaxError|is not a type|Binding loop|Cannot assign|Unable to assign|CHECK_FAIL/.test(l)))]
        if (r.code === 0 && !bad.length && r.out.includes("CHECK_PASS")) console.log("PASS offscreen: " + r.name)
        else { failed++; console.error("FAIL offscreen: " + r.name + " code=" + r.code + " " + (bad.slice(0, 8).join("\n") || r.out.slice(-2000))) }
    }
    if (failed) process.exitCode = 1
} finally {
    rmSync(top, { recursive: true, force: true })
}
