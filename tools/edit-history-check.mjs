#!/usr/bin/env node
// edit-history-check — runs the real services/EditHistory.qml offscreen against a stand-in ShellState: one step per burst,
// undo / redo both ways, values changed elsewhere stay, a refused step is kept (needs quickshell; skipped without it).
import { cpSync, mkdirSync, mkdtempSync, rmSync, writeFileSync } from "node:fs"
import { spawnSync } from "node:child_process"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { fileURLToPath } from "node:url"

if (spawnSync("quickshell", ["--version"]).error) { console.log("edit-history-check: skipped (no quickshell)"); process.exit(0) }
const root = fileURLToPath(new URL("..", import.meta.url)), dir = mkdtempSync(join(tmpdir(), "edit-history-"))
try {
    mkdirSync(join(dir, "services/state"), { recursive: true }); mkdirSync(join(dir, "run"), { mode: 0o700 })
    cpSync(join(root, "services/EditHistory.qml"), join(dir, "services/EditHistory.qml"))
    for (const f of ["EditJournal.js", "StateDiff.js", "StateHelpers.js"]) cpSync(join(root, "services/state", f), join(dir, "services/state", f))
    const single = (name, body) => writeFileSync(join(dir, "services", name + ".qml"), "pragma Singleton\nimport QtQuick\nimport Quickshell\nSingleton {\n" + body + "\n}\n")
    single("Ui", "property bool editMode: false")
    single("WidgetLayoutService", "property bool editMode: false")
    single("ShellState", `property var layout: ({ bars: { top: { left: ["a", "b"], right: [] } }, other: 1 })
    property var hud: ({ desktopWidgets: { one: [] }, notes: [] })
    property var geometry: ({ bezel: { width: 4 } })
    property string refuse: ""
    function clone(o) { return JSON.parse(JSON.stringify(o)) }
    function put(file, fn) { const c = clone(this[file]); fn(c); this[file] = c }
    function applyHistoryDomain(file, next) { if (refuse) return refuse; this[file] = next; return "" }`)
    writeFileSync(join(dir, "shell.qml"), `import QtQuick
import Quickshell
import qs.services
ShellRoot {
    id: root
    property int step: 0
    function ok(name, good) { console.log((good ? "PASS " : "FAIL ") + name) }
    readonly property var left: ShellState.layout.bars.top.left
    readonly property var steps: [
        () => { ShellState.put("layout", l => l.bars.top.left = ["z"]); Ui.editMode = true },
        () => { ok("changes made before the editor opened are not steps", !EditHistory.canUndo); ShellState.put("layout", l => l.bars.top.left = ["a", "b"]) },
        () => { ok("a change is a step", EditHistory.undoStack.length === 1)
                ShellState.put("geometry", g => g.bezel.width = 5); ShellState.put("geometry", g => g.bezel.width = 6); ShellState.put("geometry", g => g.bezel.width = 7) },
        () => { ok("a burst is one step", EditHistory.undoStack.length === 2)
                ShellState.put("hud", h => h.notes = ["mine"]) },
        () => { ok("other parts of the files are not recorded", EditHistory.undoStack.length === 2)
                EditHistory.undo(); ok("undo puts the burst back", ShellState.geometry.bezel.width === 4 && ShellState.hud.notes[0] === "mine")
                EditHistory.undo(); ok("second undo", left.join() === "z")
                EditHistory.undo(); ok("empty undo says so", EditHistory.note !== "" && left.join() === "z")
                EditHistory.redo(); EditHistory.redo(); ok("redo brings both back", left.join() === "a,b" && ShellState.geometry.bezel.width === 7 && !EditHistory.canRedo) },
        () => { ok("undo and redo are not steps themselves", EditHistory.undoStack.length === 2)
                ShellState.refuse = "ERR: no"; EditHistory.undo()
                ok("a refused undo is reported and kept", EditHistory.note === "ERR: no" && EditHistory.undoStack.length === 2 && !EditHistory.canRedo && ShellState.geometry.bezel.width === 7)
                ShellState.refuse = ""; EditHistory.undo(); ok("and works when tried again", ShellState.geometry.bezel.width === 4 && EditHistory.note === "")
                ShellState.put("layout", l => l.bars.top.right = ["n"]) },
        () => { ok("a new change drops redo", !EditHistory.canRedo && EditHistory.undoStack.length === 2)
                ShellState.put("layout", l => l.bars.top.left = ["late"]); Ui.editMode = false },
        () => { ok("the last change before closing is kept", EditHistory.undoStack.length === 3)
                ok("closed: undo does nothing", !EditHistory.undo() && left.join() === "late")
                ShellState.put("layout", l => l.bars.top.left = ["elsewhere"]); WidgetLayoutService.editMode = true
                EditHistory.undo(); ok("a value changed elsewhere since is left alone", left.join() === "elsewhere" && EditHistory.note !== "") },
        () => Qt.quit()
    ]
    Timer { interval: 450; running: true; repeat: true; onTriggered: { const f = root.steps[root.step++]; try { f() } catch (e) { console.log("FAIL threw " + e); Qt.quit() } } }
}
`)
    const env = { ...process.env, QT_QPA_PLATFORM: "offscreen", XDG_RUNTIME_DIR: join(dir, "run"), HOME: dir }
    delete env.WAYLAND_DISPLAY
    const r = spawnSync("timeout", ["20", "quickshell", "-n", "-p", dir], { env, encoding: "utf8" })
    const out = (r.stdout || "") + (r.stderr || ""), pass = (out.match(/PASS /g) || []).length, bad = out.match(/FAIL .*/g) || []
    for (const b of bad) console.log(b)
    if (bad.length || pass !== 15) { console.log("FAIL edit-history-check: " + pass + "/15\n" + (bad.length ? "" : out.slice(-1500))); process.exitCode = 1 }
    else console.log("edit-history-check: 15/15 passed")
} finally { rmSync(dir, { recursive: true, force: true }) }
