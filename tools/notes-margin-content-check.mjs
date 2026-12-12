#!/usr/bin/env node
// notes-margin-content-check — the Notes Margin's content (Task 3 of the margin plan): an isolated offscreen Quickshell
// (fake HOME, CHAMELEON_STATE_DIR in a temp dir with a fixture notes.json) drives a NotesMargin through its key
// handlers: today view (TO-DO then SCRATCH, marginRows order), Enter in the field always saves (even text that matches a
// row), search, Enter on a list row opens the full view on that item, Space ticks and the row stays struck, a picked day,
// Esc (clear undoable, picked day back to today, then close), Ctrl+E hands the text to the full view, and typed text
// parked across a close. Also: the visible row Ys the ink will aim at.
// Run: node tools/notes-margin-content-check.mjs   (DBG=1 prints the shell's log)
import assert from "node:assert/strict"
import { chmodSync, mkdirSync, mkdtempSync, readFileSync, rmSync, symlinkSync, writeFileSync } from "node:fs"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { spawnSync } from "node:child_process"
import { fileURLToPath } from "node:url"

const root = fileURLToPath(new URL("..", import.meta.url))
const read = f => readFileSync(join(root, f), "utf8")

// static: line caps, the window hosts NotesMargin and left the keys to it
for (const f of ["modules/notes/NotesMargin.qml", "modules/notes/MarginList.qml", "modules/notes/MarginWeek.qml", "modules/notes/NotesMarginWindow.qml"])
    assert.ok(read(f).split("\n").length <= 350, f + " over 350 lines")
const win = read("modules/notes/NotesMarginWindow.qml")
assert.match(win, /NotesMargin \{/, "the window hosts NotesMargin")
assert.ok(!/Keys\.onEscapePressed/.test(win), "the placeholder's Esc handling is gone (NotesMargin owns keys)")
assert.match(win, /Accessible\.role: Accessible\.Dialog/, "the window keeps its Accessible role")
console.log("PASS static (line caps, window hosts NotesMargin)")

const pad = n => String(n).padStart(2, "0")
const key = d => d.getFullYear() + "-" + pad(d.getMonth() + 1) + "-" + pad(d.getDate())
const now = new Date()
const day = off => key(new Date(now.getFullYear(), now.getMonth(), now.getDate() + off))
const today = day(0), yesterday = day(-1), later = day(3)

const qsBin = ["quickshell", "qs"].find(cmd => spawnSync(cmd, ["--version"], { stdio: "ignore" }).status === 0)
if (!qsBin) { console.error("[!] quickshell/qs not found"); process.exit(3) }
const dir = mkdtempSync(join(tmpdir(), "cham-notes-margin-content-"))
try {
    const homeDir = join(dir, "home"), binDir = join(dir, "bin"), runDir = join(dir, "run"), shellDir = join(dir, "shell"), stateDir = join(dir, "state")
    for (const d of [join(homeDir, ".config"), join(homeDir, ".cache"), binDir, runDir, join(shellDir, "tools"), stateDir]) mkdirSync(d, { recursive: true, mode: 0o700 })
    for (const d of ["services", "components", "presets", "modules"]) symlinkSync(join(root, d), join(shellDir, d))
    for (const [p, body] of [[join(binDir, "hyprctl"), "exit 0"], [join(shellDir, "tools/hypr-query.sh"), "exit 0"]]) { writeFileSync(p, "#!/bin/sh\n" + body + "\n"); chmodSync(p, 0o755) }
    const it = (id, kind, text, extra) => ({ id, kind, text, body: "", pinned: false, done: false, day: "", remindAt: 0, updatedAt: 1, ...extra })
    writeFileSync(join(stateDir, "notes.json"), JSON.stringify({ version: 1, notes: [
        it("t_over", "todo", "pay rent", { day: yesterday, updatedAt: 5 }),
        it("t_today", "todo", "call the ink shop", { day: today, updatedAt: 6 }),
        it("t_und", "todo", "buy milk", { updatedAt: 7 }),
        it("t_fut", "todo", "dentist", { day: later, updatedAt: 8 }),
        it("t_done", "todo", "ink refill", { done: true, updatedAt: 9 }),
        it("s_1", "scratch", "first line", { updatedAt: 10 }),
        it("s_2", "scratch", "second line", { updatedAt: 11 }),
        it("s_3", "scratch", "third line", { updatedAt: 12 }),
        it("s_4", "scratch", "fourth line", { updatedAt: 13 }),
        it("s_5", "scratch", "ink blot", { updatedAt: 14 }),
        it("n_note", "note", "Trip plan", { body: "pack ink pens", updatedAt: 15 })] }) + "\n")
    writeFileSync(join(shellDir, "shell.qml"), `import QtQuick
import Quickshell
import qs.services
import qs.modules.notes

ShellRoot {
    id: root
    settings.watchFiles: false
    property int phase: 0
    property int ticks: 0
    property int dismissed: 0
    readonly property var m: loader.item
    function fail(msg) { console.log("CHECK_FAIL " + msg); Qt.quit() }
    function ev(k, mods) { return { key: k, modifiers: mods || Qt.NoModifier, accepted: false } }
    function ids() { return m.list.items.map(n => n.id).join(",") }
    FloatingWindow {
        implicitWidth: 420; implicitHeight: 1000; visible: true
        Loader { id: loader; anchors.fill: parent; active: false; sourceComponent: NotesMargin { onDismissRequested: root.dismissed++ } }
    }
    Timer {
        interval: 50; repeat: true; running: true
        onTriggered: {
            if (++root.ticks > 160) return root.fail("timed out in phase " + root.phase)
            switch (root.phase) {
            case 0:
                if (!NotesService._loaded) return
                Ui.noteMarginDraft = ""
                loader.active = true
                root.phase = 1
                break
            case 1: {
                if (root.ticks < 8) return
                const m = root.m
                // today view: due to-dos by day, undated, future; then the 4 newest open scratch lines; sections
                if (root.ids() !== "t_over,t_today,t_und,t_fut,s_5,s_4,s_3,s_2") return root.fail("today rows: " + root.ids())
                if (m.list.mode !== "today") return root.fail("mode " + m.list.mode)
                const heads = m.list.rows.filter(r => r.head).map(r => r.head).join("|")
                if (heads !== "TO-DO|SCRATCH") return root.fail("sections: " + heads)
                if (m.headerSub.indexOf("04 OPEN") < 0) return root.fail("header: " + m.headerSub)
                if (m.week.keys.length !== 7 || m.week.keys[0] !== "${today}") return root.fail("week: " + m.week.keys)
                if (!m.list.visRowYs.length || m.list.visRowYs.some(y => !isFinite(y))) return root.fail("visRowYs " + m.list.visRowYs)
                if (m.rowYs.length !== m.list.visRowYs.length || m.rowYs[0] <= m.list.visRowYs[0]) return root.fail("rowYs not in column coords: " + m.rowYs)
                // Enter in the field always saves, even text that is an existing row's
                m.field.text = "buy milk"
                if (!m.fieldKey(root.ev(Qt.Key_Return))) return root.fail("Enter not handled")
                if (Ui.notesOpen || Ui.noteOpenId !== "") return root.fail("Enter in the field opened something")
                if (NotesService.items.length !== 12) return root.fail("Enter did not save: " + NotesService.items.length)
                if (m.field.text !== "") return root.fail("field not cleared after save")
                // Tab arms a to-do
                m.field.text = "water plants"
                m.fieldKey(root.ev(Qt.Key_Tab))
                if (!m.todo) return root.fail("Tab did not arm a to-do")
                m.fieldKey(root.ev(Qt.Key_Return))
                if (!NotesService.items.some(n => n.kind === "todo" && n.text === "water plants")) return root.fail("Tab+Enter did not store a to-do")
                // search: matches over text and body, done last
                m.field.text = "ink"
                if (m.list.mode !== "search") return root.fail("search mode " + m.list.mode)
                const found = root.ids().split(",")
                if (found.indexOf("n_note") < 0 || found.indexOf("t_today") < 0 || found.indexOf("s_5") < 0) return root.fail("search rows: " + root.ids())
                if (found[found.length - 1] !== "t_done") return root.fail("done not last: " + root.ids())
                // Down into the list; Enter on a row opens the full view on it
                m.fieldKey(root.ev(Qt.Key_Down))
                if (!m.inList) return root.fail("Down did not enter the list")
                if (m.list.selectedId !== found[0]) return root.fail("Down did not select the first row: " + m.list.selectedId)
                m.list.listKey(root.ev(Qt.Key_Down))
                if (m.list.selectedId !== found[1]) return root.fail("Down in the list did not move")
                m.list.listKey(root.ev(Qt.Key_Return))
                if (Ui.noteOpenId !== found[1] || !Ui.notesOpen) return root.fail("Enter on a row did not open it: " + Ui.noteOpenId)
                Ui.noteOpenId = ""; Ui.notesOpen = false
                // Up on the first row goes back to the field
                m.list.listKey(root.ev(Qt.Key_Up)); m.list.listKey(root.ev(Qt.Key_Up))
                if (m.inList) return root.fail("Up on the first row did not return to the field")
                // Esc with text clears, undoably
                m.fieldKey(root.ev(Qt.Key_Escape))
                if (m.field.text !== "") return root.fail("Esc did not clear")
                m.field.undo()
                if (m.field.text !== "ink") return root.fail("clear not undoable: " + m.field.text)
                m.clearField()
                // Space ticks a to-do in the today view: it stays, struck
                m.list.enter()
                if (m.list.selectedId !== "t_over") return root.fail("enter selected " + m.list.selectedId)
                m.list.listKey(root.ev(Qt.Key_Space))
                if (!NotesService.items.find(n => n.id === "t_over").done) return root.fail("Space did not tick")
                const row = m.list.items.find(n => n.id === "t_over")
                if (!row || !row.struck) return root.fail("ticked row left the today view or is not struck")
                m.list.listKey(root.ev(Qt.Key_P))
                if (!NotesService.items.find(n => n.id === "t_over").pinned) return root.fail("P did not pin")
                // a picked day: that day's items; Esc in an empty field goes back to today, then closes
                m.pickDay("${later}")
                if (m.list.mode !== "day" || root.ids() !== "t_fut") return root.fail("day rows: " + root.ids())
                if (m.week.selected !== "${later}") return root.fail("week selection " + m.week.selected)
                m.pickDay("${later}")
                if (m.pickedDay !== "") return root.fail("second click did not go back to today")
                m.pickDay("${later}")
                m.fieldKey(root.ev(Qt.Key_Escape))
                if (m.pickedDay !== "" || root.dismissed !== 0) return root.fail("Esc did not go back to today first")
                m.fieldKey(root.ev(Qt.Key_Escape))
                if (root.dismissed !== 1) return root.fail("Esc on an empty field did not close")
                // Delete removes and keeps a selection
                m.list.enter()
                const first = m.list.selectedId
                m.list.listKey(root.ev(Qt.Key_Delete))
                if (NotesService.items.some(n => n.id === first) || m.list.selectedId === "" || m.list.selectedId === first) return root.fail("Delete: " + m.list.selectedId)
                // Ctrl+E hands the text to the full view (nothing parked for the Margin)
                Ui.noteDraft = ""
                m.field.text = "draft words"
                m.fieldKey(root.ev(Qt.Key_E, Qt.ControlModifier))
                if (Ui.noteDraft !== "draft words" || !Ui.notesOpen) return root.fail("Ctrl+E: " + Ui.noteDraft)
                Ui.notesOpen = false
                loader.active = false
                if (Ui.noteMarginDraft !== "") return root.fail("handed-off text was also parked")
                Ui.noteDraft = ""
                loader.active = true
                root.m.field.text = "half a thought"
                loader.active = false
                if (Ui.noteMarginDraft !== "half a thought") return root.fail("typed text not parked: " + Ui.noteMarginDraft)
                loader.active = true
                root.phase = 2
                break
            }
            case 2:
                if (root.m.field.text !== "half a thought" || Ui.noteMarginDraft !== "") return root.fail("draft not restored: " + root.m.field.text)
                console.log("CHECK_PASS")
                Qt.quit()
            }
        }
    }
}
`)
    const env = { ...process.env, HOME: homeDir, XDG_CONFIG_HOME: join(homeDir, ".config"), XDG_CACHE_HOME: join(homeDir, ".cache"),
        XDG_STATE_HOME: join(homeDir, ".local/state"), XDG_RUNTIME_DIR: runDir, QT_QPA_PLATFORM: "offscreen",
        CHAMELEON_STATE_DIR: stateDir, PATH: binDir + ":" + (process.env.PATH || "") }
    for (const k of ["WAYLAND_DISPLAY", "DISPLAY", "HYPRLAND_INSTANCE_SIGNATURE", "DBUS_SESSION_BUS_ADDRESS"]) delete env[k]
    const r = spawnSync(qsBin, ["--no-color", "-p", shellDir], { env, encoding: "utf8", timeout: 20000 })
    const out = (r.stdout || "") + (r.stderr || "")
    if (process.env.DBG) console.log(out)
    const bad = out.split(/\r?\n/).filter(l => /TypeError|ReferenceError|SyntaxError|is not a type|Binding loop|Cannot assign|Unable to assign|CHECK_FAIL|NotesMargin.*(Error|error)/.test(l))
    assert.ok(r.status === 0 && !bad.length && out.includes("CHECK_PASS"), "offscreen: code=" + r.status + " " + ([...new Set(bad)].slice(0, 8).join(" ; ") || out.slice(-2000)))
    console.log("PASS offscreen: today/search/day rows, Enter saves in the field and opens on a row, Space/P/Delete, Esc, Ctrl+E, draft parking")
} finally {
    rmSync(dir, { recursive: true, force: true })
}
