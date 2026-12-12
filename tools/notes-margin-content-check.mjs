#!/usr/bin/env node
// notes-margin-content-check — the Notes Margin's content (Task 3 of the margin plan): an isolated offscreen Quickshell
// (fake HOME, CHAMELEON_STATE_DIR in a temp dir with a fixture notes.json) drives a NotesMargin through its key
// handlers: today view (TO-DO then SCRATCH, marginRows order), Enter in the field always saves (even text that matches a
// row), search, Enter on a list row opens the full view on that item, Space ticks and the row stays struck, a picked day,
// Esc (clear undoable, picked day back to today, then close), a printable key in the list typed into the field, Ctrl+E (from the list too) hands the text to the full
// view, and typed text parked across a close (not after opening a row). Keys go in as real key events (QtTest's
// TestEvent) so focus routing is checked: field focused on open, Down focuses the list, Tab stays in the field. The ink
// (Task 4): InkformCanvas over the column (ring around the field, word = the field's text, tendril to the margin's rows,
// best match while searching), a faint InkformSilk kicked on save, the done strike drawn in (none under reduced motion).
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
const month = ["JANUARY", "FEBRUARY", "MARCH", "APRIL", "MAY", "JUNE", "JULY", "AUGUST", "SEPTEMBER", "OCTOBER", "NOVEMBER", "DECEMBER"][now.getMonth()]
const headerDay = ["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"][now.getDay()] + " " + now.getDate()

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
import QtTest
import Quickshell
import qs.services
import qs.modules.notes

ShellRoot {
    id: root
    settings.watchFiles: false
    property int phase: 0
    property int ticks: 0
    property int wait: 0
    property int dismissed: 0
    property bool busy: false   // TestEvent's keyClick spins the event loop: this Timer must not re-enter itself
    readonly property var m: loader.item
    function fail(msg) { console.log("CHECK_FAIL " + msg); ticker.running = false; Qt.quit() }
    // real key events through the window: focus routing is part of what is checked
    function key(k, mods) { keys.keyClick(k, mods || Qt.NoModifier, -1) }
    function ids() { return m.list.items.map(n => n.id).join(",") }
    function open(next) { loader.active = true; root.wait = root.ticks + 4; root.phase = next }
    TestEvent { id: keys }
    FloatingWindow {
        implicitWidth: 420; implicitHeight: 1000; visible: true
        Loader { id: loader; anchors.fill: parent; active: false; sourceComponent: NotesMargin { onDismissRequested: root.dismissed++ } }
    }
    Timer {
        id: ticker
        interval: 50; repeat: true; running: true
        onTriggered: {
            if (root.busy) return
            if (++root.ticks > 200) return root.fail("timed out in phase " + root.phase)
            if (root.ticks < root.wait) return
            root.busy = true
            try { root.step() } finally { root.busy = false }
        }
    }
    function step() {
            switch (root.phase) {
            case 0:
                if (!NotesService._loaded) return
                Ui.noteMarginDraft = ""
                loader.active = true
                root.wait = root.ticks + 4
                root.phase = 1
                break
            case 1: {
                const m = root.m
                if (!m.field.activeFocus) return root.fail("the field has no focus on open")
                // today view: due to-dos by day, undated, future; then the 4 newest open scratch lines; sections
                if (root.ids() !== "t_over,t_today,t_und,t_fut,s_5,s_4,s_3,s_2") return root.fail("today rows: " + root.ids())
                if (m.list.mode !== "today") return root.fail("mode " + m.list.mode)
                const heads = m.list.rows.filter(r => r.head).map(r => r.head).join("|")
                if (heads !== "TO-DO|SCRATCH") return root.fail("sections: " + heads)
                if (m.headerSub.indexOf("04 OPEN") < 0 || m.headerSub.indexOf("${month}") !== 0) return root.fail("header: " + m.headerSub)
                if (m.headerDay !== "${headerDay}") return root.fail("header day: " + m.headerDay)
                if (m.week.keys.length !== 7 || m.week.keys[0] !== "${today}") return root.fail("week: " + m.week.keys)
                if (!m.list.visRowYs.length || m.list.visRowYs.some(y => !isFinite(y))) return root.fail("visRowYs " + m.list.visRowYs)
                if (m.rowYs.length !== m.list.visRowYs.length || m.rowYs[0] <= m.list.visRowYs[0]) return root.fail("rowYs not in column coords: " + m.rowYs)
                // the ink: the launcher's InkformCanvas over the column, its ring around the field below the rows, the
                // tendril aimed at the margin's rows; a faint InkformSilk behind
                const ink = m.ink
                if (!ink || ink.activeItem !== null) return root.fail("no InkformCanvas (or an active item) in the margin")
                if (ink.width !== m.width || ink.height !== m.height) return root.fail("ink not sized to the column: " + ink.width + "x" + ink.height)
                if (!(ink.ringR > 30) || ink.ringCx - ink.ringR < 0 || ink.ringCx + ink.ringR > m.width) return root.fail("ring outside the column: " + ink.ringCx + " r" + ink.ringR)
                const fb = m.fieldBlock.mapToItem(m, 0, 0)
                if (ink.ringCy < fb.y || ink.ringCy > fb.y + m.fieldBlock.height) return root.fail("ring not around the field: cy " + ink.ringCy + " block " + fb.y)
                if (ink.ringCy - ink.ringR < m.rowYs[m.rowYs.length - 1] - m.list.rowH) return root.fail("ring over the rows: " + (ink.ringCy - ink.ringR))
                const fp = m.field.mapToItem(m, 0, 0)
                if (Math.abs(ink.wordX - fp.x) > 1 || Math.abs(ink.wordY + ink.wordH / 2 - (fp.y + m.field.height / 2)) > 2) return root.fail("word not at the field: " + ink.wordX + "," + ink.wordY + " vs " + fp.x + "," + fp.y)
                if (ink.wordFontSize !== m.field.font.pixelSize) return root.fail("word font " + ink.wordFontSize)
                if (JSON.stringify(ink.rowYs) !== JSON.stringify(m.rowYs) || ink.selectedRowIndex !== m.selectedRowIndex) return root.fail("tendril rows not the margin's")
                if (!(ink.rowStartX > m.width * 0.8 && ink.rowStartX < m.width)) return root.fail("tendril end x " + ink.rowStartX)
                if (!m.silk || !(m.silk.opacity > 0 && m.silk.opacity <= 0.35) || m.silk.shown !== m.shown) return root.fail("silk: " + (m.silk && m.silk.opacity))
                // Enter in the field always saves, even text that is an existing row's
                m.field.text = "buy milk"
                root.key(Qt.Key_Return)
                if (Ui.notesOpen || Ui.noteOpenId !== "") return root.fail("Enter in the field opened something")
                if (NotesService.items.length !== 12) return root.fail("Enter did not save: " + NotesService.items.length)
                if (Theme.settled && (!m.silk.settling || m.silk.kickDir !== 1)) return root.fail("a save did not kick the silk forward (the clear kicks it back)")
                if (m.field.text !== "") return root.fail("field not cleared after save")
                // Tab arms a to-do and is consumed by the field (focus stays)
                m.field.text = "water plants"
                root.key(Qt.Key_Tab)
                if (!m.todo || !m.field.activeFocus) return root.fail("Tab: todo=" + m.todo + " fieldFocus=" + m.field.activeFocus)
                root.key(Qt.Key_Return)
                if (!NotesService.items.some(n => n.kind === "todo" && n.text === "water plants")) return root.fail("Tab+Enter did not store a to-do")
                // search: matches over text and body, done last
                m.field.text = "ink"
                if (m.list.mode !== "search") return root.fail("search mode " + m.list.mode)
                if (m.ink.query !== "ink" || m.ink.selectedRowIndex !== 0 || !m.ink.rowYs.length) return root.fail("ink does not form the query / aim at the best match")
                const found = root.ids().split(",")
                if (found.indexOf("n_note") < 0 || found.indexOf("t_today") < 0 || found.indexOf("s_5") < 0) return root.fail("search rows: " + root.ids())
                if (found[found.length - 1] !== "t_done") return root.fail("done not last: " + root.ids())
                // Down moves focus into the list; Up on the first row gives it back to the field
                root.key(Qt.Key_Down)
                if (!m.list.listFocused || !m.inList) return root.fail("Down did not focus the list")
                if (m.list.selectedId !== found[0]) return root.fail("Down did not select the first row: " + m.list.selectedId)
                root.key(Qt.Key_Down)
                if (m.list.selectedId !== found[1]) return root.fail("Down in the list did not move")
                root.key(Qt.Key_Up); root.key(Qt.Key_Up)
                if (!m.field.activeFocus || m.inList) return root.fail("Up on the first row did not return to the field")
                // a printable key the list does not use goes back to the field, typed at its cursor
                root.key(Qt.Key_Down)
                if (!m.list.listFocused || !m.list.canOpen) return root.fail("Down did not focus the list (type-through), canOpen=" + m.list.canOpen)
                root.key(Qt.Key_X)
                if (m.field.text !== "inkx" || !m.field.activeFocus || m.inList) return root.fail("typing in the list: " + m.field.text + " fieldFocus=" + m.field.activeFocus)
                root.key(Qt.Key_Backspace)
                // Esc with text clears, undoably (Ctrl+Z)
                root.key(Qt.Key_Escape)
                if (m.field.text !== "") return root.fail("Esc did not clear")
                root.key(Qt.Key_Z, Qt.ControlModifier)
                if (m.field.text !== "ink") return root.fail("clear not undoable: " + m.field.text)
                root.key(Qt.Key_Escape)
                // Space ticks a to-do in the today view: it stays, struck; P pins
                root.key(Qt.Key_Down)
                if (m.list.selectedId !== "t_over") return root.fail("Down selected " + m.list.selectedId)
                root.key(Qt.Key_Space)
                if (!NotesService.items.find(n => n.id === "t_over").done) return root.fail("Space did not tick")
                const row = m.list.items.find(n => n.id === "t_over")
                if (!row || !row.struck) return root.fail("ticked row left the today view or is not struck")
                // the strike is drawn in (scale on X), only for the item that just became done
                if (!m.list.strikeIds.t_over || Object.keys(m.list.strikeIds).length !== 1) return root.fail("strike ids " + JSON.stringify(m.list.strikeIds))
                if (Theme.settled && !(m.list.strikeT < 1)) return root.fail("strike not animating: " + m.list.strikeT)
                root.key(Qt.Key_P)
                if (!NotesService.items.find(n => n.id === "t_over").pinned) return root.fail("P did not pin")
                // Delete removes and keeps a selection
                const first = m.list.selectedId
                root.key(Qt.Key_Delete)
                if (NotesService.items.some(n => n.id === first) || m.list.selectedId === "" || m.list.selectedId === first) return root.fail("Delete: " + m.list.selectedId)
                // Esc in the list goes back to the field; a picked day: Esc goes back to today, then closes
                root.key(Qt.Key_Escape)
                if (!m.field.activeFocus) return root.fail("Esc in the list did not return to the field")
                m.pickDay("${later}")
                if (m.list.mode !== "day" || root.ids() !== "t_fut") return root.fail("day rows: " + root.ids())
                if (m.week.selected !== "${later}") return root.fail("week selection " + m.week.selected)
                m.pickDay("${later}")
                if (m.pickedDay !== "") return root.fail("second click did not go back to today")
                m.pickDay("${later}")
                root.key(Qt.Key_Escape)
                if (m.pickedDay !== "" || root.dismissed !== 0) return root.fail("Esc did not go back to today first")
                root.key(Qt.Key_Escape)
                if (root.dismissed !== 1) return root.fail("Esc on an empty field did not close")
                // Enter on a list row opens the full view on it; the search query is not parked for the Margin
                m.field.text = "ink"
                root.key(Qt.Key_Down); root.key(Qt.Key_Down)
                const pick = m.list.selectedId
                root.key(Qt.Key_Return)
                if (Ui.noteOpenId !== pick || !Ui.notesOpen) return root.fail("Enter on a row did not open it: " + Ui.noteOpenId)
                Ui.noteOpenId = ""; Ui.notesOpen = false
                loader.active = false
                if (Ui.noteMarginDraft !== "") return root.fail("the query was parked after opening a row: " + Ui.noteMarginDraft)
                root.open(2)
                break
            }
            case 2: {
                const m = root.m
                if (m.field.text !== "") return root.fail("a parked query came back: " + m.field.text)
                // Ctrl+E while the list has focus reaches the Margin's own handler: the text goes to the full view
                Ui.noteDraft = ""
                m.field.text = "ink"
                root.key(Qt.Key_Down)
                if (!m.list.listFocused) return root.fail("list not focused before Ctrl+E")
                root.key(Qt.Key_E, Qt.ControlModifier)
                if (Ui.noteDraft !== "ink" || !Ui.notesOpen) return root.fail("Ctrl+E from the list: " + Ui.noteDraft)
                Ui.notesOpen = false
                Ui.noteDraft = ""
                loader.active = false
                if (Ui.noteMarginDraft !== "") return root.fail("handed-off text was also parked")
                root.open(3)
                break
            }
            case 3:   // typed, then closed a turn later (the ink's queued resample runs first, as with real keys)
                root.m.field.text = "half a thought"
                root.wait = root.ticks + 2
                root.phase = 5
                break
            case 5:
                loader.active = false
                if (Ui.noteMarginDraft !== "half a thought") return root.fail("typed text not parked: " + Ui.noteMarginDraft)
                root.open(4)
                break
            case 4:
                if (root.m.list.strikeT !== 1) return root.fail("strike did not finish: " + root.m.list.strikeT)
                if (root.m.field.text !== "half a thought" || Ui.noteMarginDraft !== "") return root.fail("draft not restored: " + root.m.field.text)
                if (!root.m.field.activeFocus) return root.fail("the field has no focus after a reopen")
                // reduced motion: a tick strikes statically (no strike animation)
                ShellState.set("theme", "reducedMotion", true)
                if (!Theme.reducedMotion) return root.fail("reducedMotion not set")
                root.m.clearField()
                root.m.list.selectedId = "t_und"
                root.m.list.tick(root.m.list.current())
                if (!NotesService.items.find(n => n.id === "t_und").done) return root.fail("tick under reduced motion")
                if (root.m.list.strikeT !== 1 || root.m.list.strikeIds.t_und) return root.fail("strike animated under reduced motion: " + root.m.list.strikeT)
                ShellState.set("theme", "reducedMotion", false)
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
    const r = spawnSync(qsBin, ["--no-color", "-p", shellDir], { env, encoding: "utf8", timeout: 20000 })
    const out = (r.stdout || "") + (r.stderr || "")
    if (process.env.DBG) console.log(out)
    const bad = out.split(/\r?\n/).filter(l => /TypeError|ReferenceError|SyntaxError|is not a type|Binding loop|Cannot assign|Unable to assign|CHECK_FAIL|NotesMargin.*(Error|error)/.test(l))
    assert.ok(r.status === 0 && !bad.length && out.includes("CHECK_PASS"), "offscreen: code=" + r.status + " " + ([...new Set(bad)].slice(0, 8).join(" ; ") || out.slice(-2000)))
    console.log("PASS offscreen (real key events): focus routing, today/search/day rows, Enter saves in the field and opens on a row, Space/P/Delete, Esc, Ctrl+E from field and list, draft parking, ink/silk wiring, strike draw-in (static under reduced motion)")
} finally {
    rmSync(dir, { recursive: true, force: true })
}
