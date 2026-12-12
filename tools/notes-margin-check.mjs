#!/usr/bin/env node
// notes-margin-check — the Notes Margin's routing (Task 2 of the margin plan): static wiring (IPC notes() toggles the
// Margin, NotesHost loads NotesMarginWindow by URL, the bar module's right / middle click, the blur rule) and an isolated
// offscreen Quickshell (fake HOME, CHAMELEON_STATE_DIR in a temp dir) for Ui's one-overlay rule (Margin vs stage vs quick
// capture) and Ui.noteOpenId handed to a fresh NotesStage (opened in its editor, then cleared).
// Run: node tools/notes-margin-check.mjs   (DBG=1 prints the shell's log)
import assert from "node:assert/strict"
import { chmodSync, mkdirSync, mkdtempSync, readFileSync, rmSync, symlinkSync, writeFileSync } from "node:fs"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { spawnSync } from "node:child_process"
import { fileURLToPath } from "node:url"

const root = fileURLToPath(new URL("..", import.meta.url))
const read = f => readFileSync(join(root, f), "utf8")

// static wiring
const shell = read("shell.qml")
assert.ok(shell.trimEnd().split("\n").length <= 200, "shell.qml exceeds 200 lines")
assert.match(shell, /function notes\(\): void \{ if \(Ui\.notesOpen\) Ui\.notesOpen = false; else Ui\.notesMarginOpen = !Ui\.notesMarginOpen \}/, "IPC notes() closes the full view, else toggles the Margin")
assert.match(read("modules/notes/NotesHost.qml"), /LazyLoader \{ active: Ui\.notesMarginOpen; source: Qt\.resolvedUrl\("NotesMarginWindow\.qml"\) \}/, "NotesHost loads the Margin by URL")
const win = read("modules/notes/NotesMarginWindow.qml")
assert.match(win, /WlrLayershell\.namespace: "chameleon-notes-margin"/)
assert.match(win, /HyprlandFocusGrab \{[^}]*Date\.now\(\) - win\.openedAt > 250\)[^}]*Ui\.notesMarginOpen = false/, "focus grab with the 250 ms open guard")
assert.ok(win.split("\n").length <= 350, "NotesMarginWindow over 350 lines")
const mod = read("modules/bar/NotesModule.qml")
assert.match(mod, /Qt\.RightButton\) Ui\.toggleNotesMargin\(\)/, "right click toggles the Margin")
assert.match(mod, /else Ui\.notesOpen = true/, "middle click opens the full view")
const hypr = read("services/Hypr.qml")
assert.equal((hypr.match(/notes\(-capture\|-margin\)\?/g) || []).length, 3, "blur regex names notes-margin in all three places")
assert.ok(!hypr.includes("notes(-capture)?"), "old blur regex left behind")
console.log("PASS static wiring (IPC, host, window, bar module, blur)")

// offscreen: Ui's one-overlay rule and the stage taking Ui.noteOpenId
const qsBin = ["quickshell", "qs"].find(cmd => spawnSync(cmd, ["--version"], { stdio: "ignore" }).status === 0)
if (!qsBin) { console.error("[!] quickshell/qs not found"); process.exit(3) }
const dir = mkdtempSync(join(tmpdir(), "cham-notes-margin-"))
try {
    const homeDir = join(dir, "home"), binDir = join(dir, "bin"), runDir = join(dir, "run"), shellDir = join(dir, "shell"), stateDir = join(dir, "state")
    for (const d of [join(homeDir, ".config"), join(homeDir, ".cache"), binDir, runDir, join(shellDir, "tools"), stateDir]) mkdirSync(d, { recursive: true, mode: 0o700 })
    for (const d of ["services", "components", "presets", "modules"]) symlinkSync(join(root, d), join(shellDir, d))
    for (const [p, body] of [[join(binDir, "hyprctl"), "exit 0"], [join(shellDir, "tools/hypr-query.sh"), "exit 0"]]) { writeFileSync(p, "#!/bin/sh\n" + body + "\n"); chmodSync(p, 0o755) }
    writeFileSync(join(stateDir, "notes.json"), JSON.stringify({ version: 1, notes: [
        { id: "n_note", kind: "note", text: "Trip plan", body: "pack light", pinned: false, done: false, updatedAt: 20 },
        { id: "n_todo", kind: "todo", text: "buy milk", pinned: false, done: false, updatedAt: 10 }] }) + "\n")
    writeFileSync(join(shellDir, "shell.qml"), `import QtQuick
import Quickshell
import qs.services
import qs.modules.notes

ShellRoot {
    id: root
    settings.watchFiles: false
    property int phase: 0
    property int ticks: 0
    function fail(m) { console.log("CHECK_FAIL " + m); Qt.quit() }
    function only(name) {   // exactly this one of the three notes overlays is open
        const open = ["notesOpen", "notesMarginOpen", "noteCaptureOpen"].filter(k => Ui[k])
        return open.length === 1 && open[0] === name
    }
    FloatingWindow {
        implicitWidth: 1280; implicitHeight: 720; visible: true
        Loader { id: stageLoader; anchors.fill: parent; active: false; sourceComponent: NotesStage {} }
    }
    Timer {
        interval: 50; repeat: true; running: true
        onTriggered: {
            if (++root.ticks > 120) return root.fail("timed out in phase " + root.phase)
            switch (root.phase) {
            case 0:
                if (!NotesService._loaded) return
                Ui.notesOpen = true
                Ui.notesMarginOpen = true
                if (!root.only("notesMarginOpen")) return root.fail("margin did not close the stage")
                Ui.noteCaptureOpen = true
                if (!root.only("noteCaptureOpen")) return root.fail("capture did not close the margin")
                Ui.notesMarginOpen = true
                if (!root.only("notesMarginOpen")) return root.fail("margin did not close the capture")
                Ui.notesOpen = true
                if (!root.only("notesOpen")) return root.fail("stage did not close the margin")
                Ui.notesMarginOpen = true
                Ui.launcherOpen = true
                if (Ui.notesMarginOpen) return root.fail("launcher did not close the margin")
                Ui.launcherOpen = false
                Ui.toggleNotesMargin()
                if (!Ui.notesMarginOpen) return root.fail("toggleNotesMargin did not open")
                Ui.toggleNotesMargin()
                if (Ui.notesMarginOpen) return root.fail("toggleNotesMargin did not close")
                Ui.noteOpenId = "n_note"
                stageLoader.active = true
                root.phase = 1
                break
            case 1:
                if (root.ticks < 12) return   // the stage opens up after every child's onCompleted
                if (stageLoader.item.openId !== "n_note") return root.fail("stage openId=" + stageLoader.item.openId)
                if (Ui.noteOpenId !== "") return root.fail("noteOpenId not cleared")
                if (stageLoader.item.list.tab !== "note" || stageLoader.item.list.selectedId !== "n_note") return root.fail("list not on the item: " + stageLoader.item.list.tab)
                stageLoader.active = false
                Ui.noteOpenId = "n_gone"
                stageLoader.active = true
                root.phase = 2
                break
            case 2:
                if (root.ticks < 24) return
                if (stageLoader.item.openId !== "") return root.fail("a missing item opened: " + stageLoader.item.openId)
                if (Ui.noteOpenId !== "") return root.fail("missing noteOpenId not cleared")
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
    const r = spawnSync(qsBin, ["--no-color", "-p", shellDir], { env, encoding: "utf8", timeout: 15000 })
    const out = (r.stdout || "") + (r.stderr || "")
    if (process.env.DBG) console.log(out)
    const bad = out.split(/\r?\n/).filter(l => /TypeError|ReferenceError|SyntaxError|is not a type|Binding loop|Cannot assign|Unable to assign|CHECK_FAIL/.test(l))
    assert.ok(r.status === 0 && !bad.length && out.includes("CHECK_PASS"), "offscreen: code=" + r.status + " " + ([...new Set(bad)].slice(0, 8).join(" ; ") || out.slice(-2000)))
    console.log("PASS offscreen: one notes overlay at a time; noteOpenId opens the stage's editor, then clears")
} finally {
    rmSync(dir, { recursive: true, force: true })
}
