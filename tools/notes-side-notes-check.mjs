#!/usr/bin/env node
// notes-side-notes-check — window tags + NOTES mode of the Notes Side (Task 2 of the notes-window-tags plan): NotesSide
// in a live NotesSideFrame (window tag from the targetWinOverride hook), in an isolated offscreen Quickshell (fake HOME,
// CHAMELEON_STATE_DIR in a temp dir with a fixture notes.json; hyprctl is a stub). Real key events and clicks.
// Checks: the TO-DO · n / NOTES · n switch (Ctrl+Tab, clicks); the focused window's to-dos and notes first; tag lines
// ("kitty · vim"); a new to-do and a new note carry the window's src; Enter opens a note in the panel, a 600 ms
// debounced autosave, Esc and "‹ back" return (flushing), an emptied title takes the body's first line, closing with the
// editor open saves; Delete removes a note and Ctrl+Z / a click on the undo line restores the identical item, the offer
// lapses after undoMs, "delete" in the editor returns to the list; teardown keeps the editor's and the field's text.
// Run: node tools/notes-side-notes-check.mjs   (DBG=1 prints the shell's log)
import assert from "node:assert/strict"
import { chmodSync, mkdirSync, mkdtempSync, readFileSync, rmSync, symlinkSync, writeFileSync } from "node:fs"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { spawnSync } from "node:child_process"
import { fileURLToPath } from "node:url"

const root = fileURLToPath(new URL("..", import.meta.url))
const read = f => readFileSync(join(root, f), "utf8")

for (const f of ["NotesSide", "SideNoteList", "SideNoteEditor", "SideTag", "SideTodoList"]) {
    const s = read("modules/notes/" + f + ".qml")
    assert.ok(s.split("\n").length <= 350, f + " over 350 lines")
    assert.ok(!/#[0-9a-fA-F]{3,8}\b/.test(s), f + " has a hex colour")
    assert.ok(!/pixelSize: \d/.test(s), f + " has a literal font size")
    assert.ok(!/property: "(width|height)"|Behavior on (width|height)/.test(s), f + " animates width/height")
    assert.ok(!/Theme\.signal/.test(s.replace(/\/\/[^\n]*/g, "").replace(/border\.color: [^\n]*|selectionColor: [^\n]*|color: Theme\.signal/g, "")), f + " uses Theme.signal beyond focus/selection")
}
assert.match(read("modules/notes/NotesSideWindow.qml"), /NotesSide \{[^}]*targetWin: frame\.targetWin/, "the window hands NotesSide the frame's targetWin")
assert.match(read("modules/notes/NotesSideFrame.qml"), /readonly property var targetWin/, "the frame exposes targetWin")
console.log("PASS static (line caps, tokens, targetWin wired)")

const qsBin = ["quickshell", "qs"].find(cmd => spawnSync(cmd, ["--version"], { stdio: "ignore" }).status === 0)
if (!qsBin) { console.error("[!] quickshell/qs not found"); process.exit(3) }
const dir = mkdtempSync(join(tmpdir(), "cham-notes-side-notes-"))
try {
    const homeDir = join(dir, "home"), binDir = join(dir, "bin"), runDir = join(dir, "run"), shellDir = join(dir, "shell"), stateDir = join(dir, "state")
    for (const d of [join(homeDir, ".config"), join(homeDir, ".cache"), binDir, runDir, join(shellDir, "tools"), stateDir]) mkdirSync(d, { recursive: true, mode: 0o700 })
    for (const d of ["services", "components", "presets", "modules"]) symlinkSync(join(root, d), join(shellDir, d))
    for (const [p, body] of [[join(binDir, "hyprctl"), "exit 0"], [join(shellDir, "tools/hypr-query.sh"), "exit 0"]]) { writeFileSync(p, "#!/bin/sh\n" + body + "\n"); chmodSync(p, 0o755) }
    const base = { body: "", pinned: false, done: false, day: "", remindAt: 0, createdAt: 1, updatedAt: 1 }
    const tag = (app, title, addr) => ({ app, title, addr })
    writeFileSync(join(stateDir, "notes.json"), JSON.stringify({ version: 1, notes: [
        { ...base, id: "t_a", kind: "todo", text: "from the editor", createdAt: 10, src: tag("kitty", "vim — kitty", "0xaaa") },
        { ...base, id: "t_b", kind: "todo", text: "read the docs", createdAt: 20, src: tag("firefox", "docs — Firefox", "0xbbb") },
        { ...base, id: "t_c", kind: "todo", text: "loose to-do", createdAt: 30 },
        { ...base, id: "n_old", kind: "note", text: "old note", body: "first line\nsecond line", createdAt: 100, updatedAt: 100, src: tag("kitty", "vim — kitty", "0xaaa") },
        { ...base, id: "n_new", kind: "note", text: "new note", body: "a body", createdAt: 200, updatedAt: 200 }] }) + "\n")
    writeFileSync(join(stateDir, "notes-pad.txt"), "pad\n")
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
    property bool busy: false
    property var before: null
    readonly property var scr: ({ x: 8, y: 0, w: 1904, h: 1072, top: 48 })
    readonly property var f: loader.item
    readonly property var s: loader.item ? loader.item.side : null
    function fail(m) { console.log("CHECK_FAIL " + m); ticker.running = false; Qt.quit() }
    function key(k, mods) { keys.keyClick(k, mods || Qt.NoModifier, -1) }
    function at(n) { return root.ticks - root.mark >= n }
    function next() { root.mark = root.ticks; root.phase++ }
    function byId(id) { return NotesService.items.find(n => n.id === id) }
    function byText(kind, text) { return NotesService.items.find(n => n.kind === kind && n.text === text) }
    function ids(list) { return list.map(n => n.id).join(",") }
    function pick(id) { const i = root.s.noteList.rows.findIndex(r => r.id === id); root.s.noteList.select(i); return i >= 0 }
    TestEvent { id: keys }
    FloatingWindow {
        implicitWidth: 1920; implicitHeight: 1080; visible: true
        Loader {
            id: loader; anchors.fill: parent; active: false; focus: true
            sourceComponent: NotesSideFrame {
                id: fr
                property alias side: notesSide
                screenRect: root.scr; open: root.open; focus: true
                targetRectOverride: ({ x: 400, y: 100, w: 600, h: 800 })
                targetWinOverride: ({ address: "0xaaa", class: "kitty", title: "vim — kitty" })
                onDismissRequested: root.open = false
                NotesSide { id: notesSide; anchors.fill: parent; focus: true; open: root.open; ink: fr.grains; targetWin: fr.targetWin; undoMs: 700; onDismissRequested: root.open = false }
            }
        }
    }
    Timer {
        id: ticker
        interval: 50; repeat: true; running: true
        onTriggered: {
            if (root.busy) return
            if (++root.ticks > 700) return root.fail("timed out in phase " + root.phase)
            root.busy = true
            try { root.step() } finally { root.busy = false }
        }
    }
    function step() {
        const f = root.f, s = root.s
        switch (root.phase) {
        case 0:
            if (!NotesService._loaded || !NotesService._padLoaded) return
            Ui.noteSideTodoDraft = ""; Ui.noteSideNoteDraft = ""
            loader.active = true
            root.open = true
            root.next()
            break
        case 1: {   // the switch row, window-first order, tags
            if (!f || !f.ready || f.unfoldT < 1 || f.grains.running) return
            if (s.todoTab.text !== "TO-DO · 3" || s.notesTab.text !== "NOTES · 2") return root.fail("tabs: " + s.todoTab.text + " / " + s.notesTab.text)
            if (s.mode !== "todo" || !s.field.visible || s.noteList.visible) return root.fail("starts in TO-DO")
            // the focused window's to-do first (t_a is kitty 0xaaa), then the rest in their order; t_a shares the app with t_k (other title) and stays rank 0
            const open = s.list.groups.open
            if (root.ids(open) !== "t_c,t_b,t_a") return root.fail("raw order " + root.ids(open))
            const order = s.list.rows.filter(r => !r.head && !r.empty).map(r => r.id).join(",")
            if (order !== "t_a,t_c,t_b") return root.fail("window-first order " + order)
            s.list.view.forceLayout()
            const d0 = s.list.view.itemAtIndex(0), d1 = s.list.view.itemAtIndex(1), d2 = s.list.view.itemAtIndex(2)
            if (!d0 || d0.tagItem.text !== "kitty · vim") return root.fail("tag text " + (d0 && d0.tagItem.text))
            if (d1.tagItem.visible || d1.height >= d0.height) return root.fail("an untagged row shows no tag line")
            if (d2.tagItem.text !== "firefox · docs") return root.fail("tag text 2 " + d2.tagItem.text)
            // Enter adds a to-do tagged with the window
            s.focusField()
            s.field.insert(0, "tagged todo")
            root.key(Qt.Key_Return)
            const t = root.byText("todo", "tagged todo")
            if (!t || !t.src || t.src.addr !== "0xaaa" || t.src.app !== "kitty" || t.src.title !== "vim — kitty") return root.fail("new to-do src " + JSON.stringify(t))
            if (s.list.rows[0].id !== t.id) return root.fail("the new tagged to-do is not first")
            root.next()
            break
        }
        case 2: {   // Ctrl+Tab -> NOTES: its field has the keys; window-first notes
            if (s.list.arriving !== "" || f.grains.running) return
            s.focusScratch()
            root.key(Qt.Key_Tab, Qt.ControlModifier)
            if (s.mode !== "notes" || !s.noteList.visible || s.field.visible || !s.noteList.field.activeFocus) return root.fail("Ctrl+Tab: " + s.mode + " focus " + s.noteList.field.activeFocus)
            if (s.padWarning.visible || s.scratch.text.indexOf("\\t") >= 0 || NotesService.padText.indexOf("\\t") >= 0) return root.fail("Ctrl+Tab typed a tab")
            if (root.ids(s.noteList.rows) !== "n_old,n_new") return root.fail("notes order " + root.ids(s.noteList.rows))
            // add a note with Enter: title = the text, src = the window
            s.noteList.field.insert(0, "meeting plan")
            root.key(Qt.Key_Return)
            const n = root.byText("note", "meeting plan")
            if (!n || !n.src || n.src.addr !== "0xaaa" || s.noteList.field.text !== "") return root.fail("new note " + JSON.stringify(n))
            if (s.notesTab.text !== "NOTES · 3") return root.fail("note count " + s.notesTab.text)
            if (root.ids(s.noteList.rows) !== n.id + ",n_old,n_new") return root.fail("window group order " + root.ids(s.noteList.rows))
            // click on the NOTES / TO-DO labels switches too
            keys.mouseClick(s.todoTab, 4, 4, Qt.LeftButton, Qt.NoModifier, -1)
            if (s.mode !== "todo") return root.fail("clicking TO-DO")
            keys.mouseClick(s.notesTab, 4, 4, Qt.LeftButton, Qt.NoModifier, -1)
            if (s.mode !== "notes") return root.fail("clicking NOTES")
            root.next()
            break
        }
        case 3: {   // the first note row (n_old) shows its window tag; Down enters the list; Enter opens the note in the panel; edit; autosave is debounced
            const d = s.noteList.view.itemAtIndex(0)
            if (!d) { if (root.at(20)) root.fail("no note row"); return }
            if (d.tagItem.text !== "kitty · vim") return root.fail("note tag " + d.tagItem.text)
            root.key(Qt.Key_Down)
            if (!s.noteList.listFocused) return root.fail("Down did not enter the note list")
            if (!root.pick("n_old")) return root.fail("no n_old row")
            root.key(Qt.Key_Return)
            if (s.editingId !== "n_old" || !s.editor.visible || s.noteList.visible) return root.fail("Enter did not open the editor " + s.editingId)
            if (s.editor.titleField.text !== "old note" || s.editor.bodyField.text !== "first line\\nsecond line") return root.fail("editor fields " + JSON.stringify([s.editor.titleField.text, s.editor.bodyField.text]))
            if (!s.editor.bodyField.activeFocus) return root.fail("the body has no focus")
            root.key(Qt.Key_X)
            if (!s.editor.dirty || root.byId("n_old").body.indexOf("x") >= 0) return root.fail("the save was not debounced")
            root.next()
            break
        }
        case 4:   // 600 ms later it is written; Esc goes back to the list (the panel stays)
            if (!root.at(16)) return
            if (root.byId("n_old").body !== "first line\\nsecond linex") return root.fail("debounced save " + JSON.stringify(root.byId("n_old").body))
            root.key(Qt.Key_Escape)
            if (s.editingId !== "" || !root.open || !s.noteList.visible || !s.noteList.listFocused) return root.fail("Esc: editing " + s.editingId + " open " + root.open + " list focus " + s.noteList.listFocused)
            // open again; ‹ back flushes at once (no wait)
            root.key(Qt.Key_Return)
            if (s.editingId !== "n_old") return root.fail("reopen")
            s.editor.titleField.text = "old note v2"
            keys.mouseClick(s.editor.backButton, 4, 4, Qt.LeftButton, Qt.NoModifier, -1)
            if (s.editingId !== "" || root.byId("n_old").text !== "old note v2") return root.fail("back did not flush: " + root.byId("n_old").text)
            // an emptied title takes the body's first line; both empty is never written
            root.key(Qt.Key_Return)
            s.editor.titleField.text = ""
            root.key(Qt.Key_Escape)
            if (root.byId("n_old").text !== "first line") return root.fail("empty title: " + root.byId("n_old").text)
            root.next()
            break
      case 5:   // close with the editor open: saved at once, nothing waits for the debounce
            root.key(Qt.Key_Return)
            if (s.editingId === "") { root.pick(root.s.noteList.rows[0].id); root.key(Qt.Key_Return) }
            s.editor.bodyField.insert(s.editor.bodyField.length, " TAIL")
            root.before = s.editingId
            root.open = false
            if (root.byId(root.before).body.indexOf("TAIL") < 0) return root.fail("close with the editor open lost the text")
            root.next()
            break
        case 6:
            if (f.unfoldT > 0 || !root.at(6)) return
            root.open = true
            root.next()
            break
        case 7: {   // reopened: the list, not the editor; Delete removes the selected note, the undo line offers it back
            if (!f.ready || f.unfoldT < 1) return
            if (s.editingId !== "" || s.mode !== "todo") return root.fail("reopen state: " + s.editingId + " " + s.mode)
            s.setMode("notes")
            root.key(Qt.Key_Down)
            if (!root.pick("n_new")) return root.fail("no n_new row")
            root.before = JSON.stringify(root.byId("n_new"))
            root.key(Qt.Key_Delete)
            if (root.byId("n_new") || !s.undoItem || !s.noteList.undoOffer) return root.fail("Delete did not remove with an undo on offer")
            if (s.notesTab.text !== "NOTES · 2") return root.fail("count after delete " + s.notesTab.text)
            root.key(Qt.Key_Z, Qt.ControlModifier)
            if (JSON.stringify(root.byId("n_new")) !== root.before) return root.fail("undo did not restore the same item: " + JSON.stringify(root.byId("n_new")))
            if (s.undoItem || s.noteList.undoOffer) return root.fail("the undo offer stayed after the restore")
            // the offer lapses on its own
            root.key(Qt.Key_Delete)
            if (root.byId("n_new") || !s.undoItem) return root.fail("second delete")
            root.next()
            break
        }
        case 8:
            if (!root.at(20)) return
            if (s.undoItem || s.noteList.undoOffer) return root.fail("the undo offer never lapsed")
            if (root.byId("n_new")) return root.fail("a lapsed undo brought the note back")
            // delete from the editor returns to the list; a click on the undo line restores
            root.pick("n_old"); root.key(Qt.Key_Return)
            if (s.editingId !== "n_old") return root.fail("open n_old")
            s.editor.bodyField.insert(0, "Z")   // an unsaved edit goes with it, but the undo keeps the latest
            keys.mouseClick(s.editor.deleteButton, 4, 4, Qt.LeftButton, Qt.NoModifier, -1)
            if (s.editingId !== "" || root.byId("n_old") || !s.noteList.visible || !s.noteList.undoOffer) return root.fail("delete from the editor: " + s.editingId)
            if (s.undoItem.body.indexOf("Z") !== 0) return root.fail("the undo item lost the last edit: " + JSON.stringify(s.undoItem.body))
            root.next()
            break
        case 9:   // (a tick later: the layout has made room for the undo line) a click on the undo line restores
            keys.mouseClick(s.noteList.undoLine, 4, 4, Qt.LeftButton, Qt.NoModifier, -1)
            if (!root.byId("n_old") || root.byId("n_old").src.addr !== "0xaaa") return root.fail("clicking the undo line did not restore the note with its tag: " + JSON.stringify(root.byId("n_old")))
            root.next()
            break
        case 10:   // a refused save (the store blocked): the text stays in view, also when the same note is opened again
            root.pick("n_old"); s.noteList.enter(); root.key(Qt.Key_Return)
            if (s.editingId !== "n_old") return root.fail("open n_old for the refusal")
            s.editor.bodyField.insert(0, "R")
            NotesService._blocked = true
            if (s.editor.flush() || s.editor.fault === "") return root.fail("the blocked store accepted the save")
            s.setMode("todo"); s.setMode("notes")
            s.openNote("n_old")
            if (s.editingId !== "n_old" || !s.editor.dirty || s.editor.bodyField.text.indexOf("R") !== 0 || s.editor.fault === "") return root.fail("refused text lost on reopen: " + s.editingId + " " + s.editor.dirty + " " + JSON.stringify(s.editor.bodyField.text))
            NotesService._blocked = false
            if (!s.editor.flush() || root.byId("n_old").body.indexOf("R") !== 0) return root.fail("the retried save did not land")
            s.editor.leave()
            root.next()
            break
        case 11:   // a refused save survives the panel closing and going: blocked store, edit, close, destroy
            root.pick("n_old"); s.noteList.enter(); root.key(Qt.Key_Return)
            if (s.editingId !== "n_old") return root.fail("open n_old for the draft")
            s.editor.bodyField.insert(0, "Q")
            NotesService._blocked = true
            root.open = false
            loader.active = false
            if (!Ui.noteSideEditorDraft || Ui.noteSideEditorDraft.id !== "n_old" || Ui.noteSideEditorDraft.body.indexOf("Q") !== 0) return root.fail("no draft parked: " + JSON.stringify(Ui.noteSideEditorDraft))
            root.next()
            break
        case 12:
            if (!root.at(6)) return
            loader.active = true
            root.open = true
            root.next()
            break
        case 13: {   // reopened: the note is back in the editor with the unsaved text and the [!]; unblocked, it saves
            if (!root.f || !root.f.ready || root.f.unfoldT < 1) return
            const s2 = root.s
            if (s2.editingId !== "n_old" || !s2.editor.dirty || s2.editor.bodyField.text.indexOf("Q") !== 0 || s2.editor.fault === "") return root.fail("draft not restored: " + s2.editingId + " " + s2.editor.dirty + " " + JSON.stringify(s2.editor.bodyField.text))
            NotesService._blocked = false
            if (!s2.editor.flush() || root.byId("n_old").body.indexOf("Q") !== 0 || Ui.noteSideEditorDraft) return root.fail("the restored draft did not save")
            s2.editor.leave()
            root.next()
            break
        }
        case 14:   // a parked draft whose note was deleted elsewhere: not dropped, its text lands in the new-note field
            root.before = NotesService.add("note", "vanishing note", "", 0)
            NotesService.update(root.before, { body: "keep this" })
            s.setMode("notes")
            root.pick(root.before); s.noteList.enter(); root.key(Qt.Key_Return)
            if (s.editingId !== root.before) return root.fail("open the vanishing note")
            s.editor.bodyField.insert(0, "V")
            NotesService._blocked = true
            root.open = false
            loader.active = false
            NotesService._blocked = false
            if (!Ui.noteSideEditorDraft || Ui.noteSideEditorDraft.id !== root.before) return root.fail("no draft parked: " + JSON.stringify(Ui.noteSideEditorDraft))
            NotesService.remove(root.before)   // gone while the panel is closed
            root.next()
            break
        case 15:
            if (!root.at(6)) return
            loader.active = true
            root.open = true
            root.next()
            break
        case 16: {
            if (!root.f || !root.f.ready || root.f.unfoldT < 1) return
            const s3 = root.s, t = s3.noteList.field.text
            if (Ui.noteSideEditorDraft) return root.fail("the draft stayed parked: " + JSON.stringify(Ui.noteSideEditorDraft))
            if (s3.editingId !== "" || s3.mode !== "notes") return root.fail("state after the vanished note: " + s3.editingId + " " + s3.mode)
            if (t.indexOf("vanishing note") !== 0 || t.indexOf("Vkeep this") < 0) return root.fail("the draft's text is not in the new-note field: " + JSON.stringify(t))
            s3.noteList.field.text = ""
            // a field with text of its own keeps the draft parked instead (nothing overwritten)
            Ui.noteSideEditorDraft = { id: "gone_again", title: "parked", body: "text" }
            s3.noteList.field.text = "typing"
            s3.restore()
            if (!Ui.noteSideEditorDraft || s3.noteList.field.text !== "typing") return root.fail("a typed field was overwritten or the draft dropped")
            s3.noteList.field.text = ""
            s3.restore()
            if (Ui.noteSideEditorDraft || s3.noteList.field.text !== "parked text") return root.fail("the draft did not move once the field was free: " + JSON.stringify(s3.noteList.field.text))
            s3.noteList.field.text = ""
            root.next()
            break
        }
        case 17: {   // a refused restore keeps the undo on offer while its [!] shows
            const s4 = root.s
            root.before = NotesService.add("note", "undo me", "", 0)
            s4.setMode("notes")
            root.key(Qt.Key_Down)
            root.pick(root.before)
            root.key(Qt.Key_Delete)
            if (NotesService.items.some(n => n.id === root.before) || !s4.undoItem) return root.fail("Delete did not offer an undo")
            NotesService._blocked = true
            s4.undoDelete()
            if (s4.noteList.message.indexOf("[!]") !== 0 || !s4.undoItem) return root.fail("a refused restore: " + JSON.stringify(s4.noteList.message))
            root.next()
            break
        }
        case 18:   // 1 s on (undoMs is 700): the offer is still there
            if (!root.at(20)) return
            if (!root.s.undoItem || !root.s.noteList.undoOffer) return root.fail("the undo offer lapsed under its [!]")
            NotesService._blocked = false
            root.s.undoDelete()
            if (!NotesService.items.some(n => n.id === root.before) || root.s.undoItem) return root.fail("the retried undo did not restore")
            root.s.undoItem = null
            // an unrefused offer still lapses (case 8); and one whose [!] was cleared by typing lapses too
            root.s.deleteNote(root.before)
            NotesService._blocked = true
            root.s.undoDelete()
            root.s.noteList.field.text = "x"   // typing clears the message
            NotesService._blocked = false
            root.next()
            break
        case 19:
            if (!root.at(20)) return
            if (root.s.undoItem || root.s.noteList.undoOffer) return root.fail("the offer never lapsed once the [!] was gone")
            root.s.noteList.field.text = ""
            root.next()
            break
        case 20:   // teardown with text in the new-note field and an open editor: nothing is lost
            s.noteList.field.text = "half a note"
            root.pick("n_old"); s.noteList.enter(); root.key(Qt.Key_Return)
            s.editor.titleField.text = "closing title"
            loader.active = false
            if (root.byId("n_old").text !== "closing title") return root.fail("teardown lost the editor text: " + root.byId("n_old").text)
            if (Ui.noteSideNoteDraft !== "half a note") return root.fail("note field not parked: " + Ui.noteSideNoteDraft)
            root.next()
            break
        case 21:
            if (!root.at(6)) return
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
    assert.ok(notes.some(n => n.text === "meeting plan" && n.kind === "note" && n.src.addr === "0xaaa"), "notes.json: the tagged note")
    assert.ok(notes.some(n => n.text === "tagged todo" && n.src.addr === "0xaaa"), "notes.json: the tagged to-do")
    assert.ok(notes.some(n => n.text === "closing title"), "notes.json: the editor text at teardown")
    assert.ok(!notes.find(n => n.id === "t_c").src, "an untagged item stays untagged")
    console.log("PASS offscreen: switch, window-first order, tags, add note / to-do with src, editor open / autosave / back / close, Delete + undo (Ctrl+Z, click, lapse), delete from the editor, teardown")
} finally {
    rmSync(dir, { recursive: true, force: true })
}
