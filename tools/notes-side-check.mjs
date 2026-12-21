#!/usr/bin/env node
// notes-side-check — the Notes Side's window and routing (Task 2 of the notes-side plan): static wiring (IPC notes()
// toggles the side panel, NotesHost keeps NotesSideWindow while it withdraws, the window's grab / mask / keyboard, the bar
// module's right / middle click, the blur rule, the Margin gone) and an isolated offscreen Quickshell (fake HOME,
// CHAMELEON_STATE_DIR in a temp dir, a fake tools/hypr-query.sh fed from a file) for: Ui's one-overlay rule and the grab
// reopen guard, Ui.noteOpenId handed to a fresh NotesStage, NotesSideFrame's placement wiring through targetRectOverride
// (right, left, no window, open/close with the ink), and the live path (the focused window from Hypr, followed when it
// moves; when it closes, hides on another workspace or is a special-workspace drop-down toggled away, the panel goes to
// the screen's right edge; the window feed held only while the frame exists); and the full view's undo of a repeat
// advance (AdvanceUndo in NotesList: Space, Ctrl+Z in the list or an empty-history field, a click; real key events).
// Run: node tools/notes-side-check.mjs   (DBG=1 prints the shell's log)
import assert from "node:assert/strict"
import { chmodSync, existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, symlinkSync, writeFileSync } from "node:fs"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { spawnSync } from "node:child_process"
import { fileURLToPath } from "node:url"

const root = fileURLToPath(new URL("..", import.meta.url))
const read = f => readFileSync(join(root, f), "utf8")

// static wiring
const shell = read("shell.qml")
assert.ok(shell.trimEnd().split("\n").length <= 200, "shell.qml exceeds 200 lines")
assert.match(shell, /function notes\(\): void \{ if \(Ui\.notesOpen\) Ui\.notesOpen = false; else Ui\.notesSideOpen = !Ui\.notesSideOpen \}/, "IPC notes() closes the full view, else toggles the side panel")
assert.match(read("modules/notes/NotesHost.qml"), /LazyLoader \{ active: Ui\.notesSideOpen \|\| Ui\.notesSideAlive; source: Qt\.resolvedUrl\("NotesSideWindow\.qml"\) \}/, "NotesHost loads the side window by URL, kept while it withdraws")
const win = read("modules/notes/NotesSideWindow.qml"), frameSrc = read("modules/notes/NotesSideFrame.qml")
assert.match(win, /WlrLayershell\.namespace: "chameleon-notes-side"/)
assert.match(win, /HyprlandFocusGrab \{[^}]*active: Ui\.notesSideOpen[^}]*Date\.now\(\) - win\.openedAt > 250\)[^}]*Ui\.notesSideOpen = false/, "focus grab with the 250 ms open guard")
assert.match(win, /mask: Region \{ item: Ui\.notesSideOpen && frame\.ready \? frame\.panel : null \}/, "input only on the panel, none while it withdraws")
assert.match(win, /keyboardFocus: Ui\.notesSideOpen \? win\.keyFocus : WlrKeyboardFocus\.None/, "the keyboard drops the moment it closes")
assert.match(win, /screen: Quickshell\.screens\.find\(s => s\.name === \(win\.screenName \|\| Hyprland\.focusedMonitor\?\.name\)\)/, "the screen is locked once it opens")
assert.match(win, /Component\.onCompleted: \{ win\.screenName = /, "the screen name is taken at creation")
assert.match(win, /NotesSideFrame \{[^]*open: Ui\.notesSideOpen[^]*onClosed:[^\n]*Ui\.notesSideAlive = false/, "the window hosts the frame and goes after the withdraw")
for (const [f, s] of [["NotesSideWindow", win], ["NotesSideFrame", frameSrc]]) assert.ok(s.split("\n").length <= 350, f + " over 350 lines")
assert.ok(!/property: "(width|height)"|Behavior on (width|height)/.test(frameSrc), "the frame never animates width/height")
assert.ok(!/FrameAnimation/.test(frameSrc + win), "no FrameAnimation: nothing runs at rest")
const mod = read("modules/bar/NotesModule.qml")
assert.match(mod, /Qt\.RightButton\) Ui\.toggleNotesSide\(\)/, "right click toggles the side panel")
assert.match(mod, /else Ui\.notesOpen = true/, "middle click opens the full view")
const hypr = read("services/Hypr.qml")
const glassCfg = read("services/hypr/HyprGlassConfig.js")
assert.match(glassCfg, /notes\(-capture\)\?/, "blur regex: notes and notes-capture in HyprGlassConfig.js")
assert.match(hypr, /GlassCfg\.blurLayerLua\(\)/, "Hypr.qml uses GlassCfg.blurLayerLua() for Lua blur rule")
assert.equal((hypr.match(/GlassCfg\.BLUR_NAMESPACE_REGEX/g) || []).length, 2, "Hypr.qml uses GlassCfg.BLUR_NAMESPACE_REGEX in both classic blur rules")
assert.ok(!glassCfg.includes("-side)?") && !hypr.includes("-side)?"), "the opaque side panel is not blurred")
assert.match(win, /active: Ui\.notesSideOpen && win\.keyFocus !== WlrKeyboardFocus\.None && win\.grabOn/, "the grab can be re-armed")
assert.match(win, /else if \(Ui\.notesSideOpen\) \{ win\.grabOn = false; Qt\.callLater\(\(\) => win\.grabOn = true\) \}/, "a grab cleared in the first 250 ms is re-armed")
assert.match(read("modules/notes/NotesSide.qml"), /visible: scratch\.text\.trim\(\)\.length === 0; text: qsTr\("Scratch — always here"\)/, "scratch placeholder also shows when the pad holds only whitespace/newlines")
assert.match(win, /if \(Ui\.notesSideOpen\) \{ win\.openedAt = Date\.now\(\); win\.screenName = Hyprland\.focusedMonitor/, "a reopen takes the focused screen again")
assert.ok(!hypr.includes("-margin)?"), "old blur regex left behind")
for (const f of ["NotesMarginWindow", "NotesMargin", "MarginList", "MarginWeek"]) assert.ok(!existsSync(join(root, "modules/notes", f + ".qml")), f + ".qml still there")
assert.ok(!/notesMargin|noteMargin/.test(read("services/Ui.qml")), "margin members left in Ui")
assert.ok(!read("tools/hypr-query.sh").includes("monitors"), "the shared window query stays as it was: no monitors section")
// the full view's undo of a repeat advance: one shared strip (AdvanceUndo, the side panel's wording), tokens only
const stageSrc = read("modules/notes/NotesStage.qml"), listSrc = read("modules/notes/NotesList.qml"), undoSrc = read("modules/notes/AdvanceUndo.qml")
for (const [f, s] of [["NotesStage", stageSrc], ["NotesList", listSrc], ["AdvanceUndo", undoSrc], ["SideTodoList", read("modules/notes/SideTodoList.qml")]]) {
    assert.ok(s.split("\n").length <= 350, f + " over 350 lines")
    assert.ok(!/pixelSize: \d/.test(s) && !/hudMuted/.test(s), f + ": a literal font size or hudMuted")
}
assert.match(listSrc, /AdvanceUndo \{/, "NotesList shows the shared advance undo strip")
assert.match(read("modules/notes/SideTodoList.qml"), /AdvanceUndo \{/, "SideTodoList uses the same strip")
assert.match(undoSrc, /NEXT · %1 · CTRL\+Z UNDO/, "the wording lives in AdvanceUndo")
assert.match(undoSrc, /color: Theme\.textSecondary/, "the strip is textSecondary")
for (const f of ["NotesList", "SideTodoList", "NotesStage"]) assert.ok(!read("modules/notes/" + f + ".qml").includes("qsTr(\"NEXT"), f + " duplicates the advance wording")
console.log("PASS static wiring (IPC, host, window, bar module, blur, Margin gone)")

// offscreen
const qsBin = ["quickshell", "qs"].find(cmd => spawnSync(cmd, ["--version"], { stdio: "ignore" }).status === 0)
if (!qsBin) { console.error("[!] quickshell/qs not found"); process.exit(3) }
const dir = mkdtempSync(join(tmpdir(), "cham-notes-side-"))
try {
    const homeDir = join(dir, "home"), binDir = join(dir, "bin"), runDir = join(dir, "run"), shellDir = join(dir, "shell"), stateDir = join(dir, "state")
    const fake = join(dir, "hypr-windows.txt")
    for (const d of [join(homeDir, ".config"), join(homeDir, ".cache"), binDir, runDir, join(shellDir, "tools"), stateDir]) mkdirSync(d, { recursive: true, mode: 0o700 })
    for (const d of ["services", "components", "presets", "modules"]) symlinkSync(join(root, d), join(shellDir, d))
    for (const [p, body] of [[join(binDir, "hyprctl"), "exit 0"],
                             [join(shellDir, "tools/hypr-query.sh"), '[ "$1" = windows ] || exit 0\nd=$(cat "$CHAM_FAKE_HYPR.delay" 2>/dev/null)\n[ -n "$d" ] && sleep "$d"\ncat "$CHAM_FAKE_HYPR"\nexit 0']]) { writeFileSync(p, "#!/bin/sh\n" + body + "\n"); chmodSync(p, 0o755) }
    writeFileSync(fake, "{}\n---\n{}\n---\n[]\n")
    writeFileSync(join(stateDir, "notes.json"), JSON.stringify({ version: 1, notes: [
        { id: "n_note", kind: "note", text: "Trip plan", body: "pack light", pinned: false, done: false, updatedAt: 20 }] }) + "\n")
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
    property bool busy: false   // TestEvent's keyClick spins the event loop: the Timer must not re-enter itself
    property string rid: ""
    function key(k, mods) { keys.keyClick(k, mods || Qt.NoModifier, -1) }
    function rep() { return NotesService.items.find(n => n.id === root.rid) }
    TestEvent { id: keys }
    property int ticks: 0
    property int mark: 0
    property bool ovOpen: false
    property var ovRect: ({ x: 100, y: 100, w: 800, h: 600 })
    property bool liveOpen: true
    property int closedCount: 0
    property int snaps: 0
    property int snapMark: 0
    property int special: 0     // the special workspace monitor 0 shows (0 = none)
    readonly property var scr: ({ x: 8, y: 0, w: 1904, h: 1072, top: 48 })
    function fail(m) { console.log("CHECK_FAIL " + m); Qt.quit() }
    function only(name) {   // exactly this one of the three notes overlays is open
        const open = ["notesOpen", "notesSideOpen", "noteCaptureOpen"].filter(k => Ui[k])
        return open.length === 1 && open[0] === name
    }
    function win(addr, x, y, w, h, ws) { return { address: addr, at: [x, y], size: [w, h], monitor: 0, mapped: true, hidden: false, workspace: { id: ws || 1, name: (ws || 1) < 0 ? "special:term" : String(ws || 1) } } }
    function feed(active, clients, ws) { fakeFile.setText('{"id":' + (ws || 1) + ',"monitorID":0}\\n---\\n' + JSON.stringify(active) + "\\n---\\n" + JSON.stringify(clients) + "\\n") }
    // monitor 0 as Hyprland's socket reports it (lastIpcObject): a shown special by name, an empty one without an id
    readonly property var monFeed: [{ id: 0, specialWorkspace: root.special ? { address: "0x1", type: "special", name: "special:term" } : { address: "", type: "", name: "" } }]
    function same(p, x, y, w, h, side) { return p.x === x && p.y === y && p.w === w && p.h === h && p.side === side }
    function at(n) { return root.ticks - root.mark >= n }
    function next() { root.mark = root.ticks; root.phase++ }
    Connections { target: Hypr; function onWindowsUpdated() { root.snaps++ } }
    FileView { id: fakeFile; path: "${fake}"; blockWrites: true }
    FileView { id: delayFile; path: "${fake}.delay"; blockWrites: true }
    FloatingWindow {
        implicitWidth: 1920; implicitHeight: 1080; visible: true
        Loader { id: stageLoader; anchors.fill: parent; active: false; sourceComponent: NotesStage {} }
        Loader {
            id: ovLoader; anchors.fill: parent; active: false
            sourceComponent: NotesSideFrame { screenRect: root.scr; open: root.ovOpen; targetRectOverride: root.ovRect; onClosed: root.closedCount++ }
        }
        Loader {
            id: liveLoader; anchors.fill: parent; active: false
            sourceComponent: NotesSideFrame { screenRect: root.scr; open: root.liveOpen; monitorFeed: root.monFeed }
        }
    }
    Timer {
        interval: 50; repeat: true; running: true
        onTriggered: {
            if (root.busy) return
            root.busy = true
            try { root.step() } finally { root.busy = false }
        }
    }
    function step() {
        {
            if (++root.ticks > 500) return root.fail("timed out in phase " + root.phase)
            const f = ovLoader.item, l = liveLoader.item
            switch (root.phase) {
            case 0:
                if (!NotesService._loaded) return
                Ui.notesOpen = true
                Ui.notesSideOpen = true
                if (!root.only("notesSideOpen")) return root.fail("side did not close the stage")
                Ui.noteCaptureOpen = true
                if (!root.only("noteCaptureOpen")) return root.fail("capture did not close the side")
                Ui.notesSideOpen = true
                if (!root.only("notesSideOpen")) return root.fail("side did not close the capture")
                Ui.notesOpen = true
                if (!root.only("notesOpen")) return root.fail("stage did not close the side")
                Ui.notesSideOpen = true
                Ui.launcherOpen = true
                if (Ui.notesSideOpen) return root.fail("launcher did not close the side")
                Ui.launcherOpen = false
                Ui.toggleNotesSide()
                if (!Ui.notesSideOpen) return root.fail("toggleNotesSide did not open")
                Ui.toggleNotesSide()
                if (Ui.notesSideOpen) return root.fail("toggleNotesSide did not close")
                Ui.notesSideGrabClosedAt = Date.now()   // the grab just closed it: the module's click must not reopen
                Ui.toggleNotesSide()
                if (Ui.notesSideOpen) return root.fail("the grab-close click reopened the side")
                Ui.notesSideGrabClosedAt = 0
                Ui.noteOpenId = "n_note"
                stageLoader.active = true
                root.next()
                break
            case 1:
                if (!root.at(12)) return   // the stage opens up after every child's onCompleted
                if (stageLoader.item.openId !== "n_note") return root.fail("stage openId=" + stageLoader.item.openId)
                if (Ui.noteOpenId !== "") return root.fail("noteOpenId not cleared")
                stageLoader.active = false
                ovLoader.active = true
                root.ovOpen = true
                root.next()
                break
            case 2:   // override: right of the window, the ink crawled, the panel unfolded
                if (f.unfoldT < 1) return
                if (!root.same(f.placed, 908, 100, 340, 600, "right")) return root.fail("right placement " + JSON.stringify(f.placed))
                if (f.panel.x !== 908 || f.panel.y !== 100 || f.panel.width !== 340 || f.panel.height !== 600 || !f.panel.visible) return root.fail("panel rect not wired")
                if (f.crawlT !== 1) return root.fail("ink did not crawl: " + f.crawlT)
                if (f.content.width <= 0 || f.content.height <= 0) return root.fail("no content area")
                if (Hypr.windowUsers !== 0) return root.fail("an override frame held the window feed")
                root.ovRect = { x: 1000, y: 100, w: 700, h: 600 }   // no room on the right: the left
                if (!root.same(f.placed, 652, 100, 340, 600, "left") || f.panel.x !== 652) return root.fail("left placement " + JSON.stringify(f.placed))
                root.ovRect = { x: 8, y: 48, w: 1904, h: 1024 }    // maximised: inside its right edge
                if (!root.same(f.placed, 1572, 48, 340, 1024, "inside")) return root.fail("inside placement " + JSON.stringify(f.placed))
                root.ovRect = null                                 // no window: right edge, centred
                if (f.placed.side !== "right" || f.placed.x !== 1564) return root.fail("no-window placement " + JSON.stringify(f.placed))
                root.ovOpen = false
                root.next()
                break
            case 3:   // closed: folded back into the line, the line withdrawn, closed() once
                if (root.closedCount < 1) return
                if (root.closedCount !== 1) return root.fail("closed() " + root.closedCount + " times")
                if (f.unfoldT !== 0 || f.crawlT !== 0 || f.panel.visible) return root.fail("not withdrawn: " + f.unfoldT + "/" + f.crawlT)
                root.ovOpen = true                                 // reopen on the same frame
                root.next()
                break
            case 4:
                if (f.unfoldT < 1) return
                ovLoader.active = false
                root.feed(root.win("0xa", 1000, 100, 700, 600), [root.win("0xa", 1000, 100, 700, 600)])
                liveLoader.active = true
                root.next()
                break
            case 5:   // live: the focused window from Hypr
                if (!l.ready || l.unfoldT < 1) return
                if (Hypr.windowUsers < 1) return root.fail("live frame did not hold the window feed")
                if (l.trackedAddr !== "0xa" || !root.same(l.placed, 652, 100, 340, 600, "left")) return root.fail("live placement " + l.trackedAddr + " " + JSON.stringify(l.placed))
                root.feed(root.win("0xa", 100, 100, 800, 600), [root.win("0xa", 100, 100, 800, 600)])   // it moves
                Hypr.refreshWindows()
                root.next()
                break
            case 6:
                if (!root.same(l.placed, 908, 100, 340, 600, "right")) { if (root.at(40)) root.fail("did not follow the move " + JSON.stringify(l.placed)); return }
                // another workspace on this monitor: the window is not shown, the panel goes to the screen's right edge
                root.feed(root.win("0xe", 300, 300, 500, 500, 2), [root.win("0xa", 100, 100, 800, 600), root.win("0xe", 300, 300, 500, 500, 2)], 2)
                Hypr.refreshWindows()
                root.next()
                break
            case 7:
                if (l.placed.x !== 1564 || l.placed.side !== "right") { if (root.at(40)) root.fail("hidden by a workspace switch, not at the right edge " + JSON.stringify(l.placed)); return }
                if (l.trackedAddr !== "0xa") return root.fail("lost the tracked address: " + l.trackedAddr)
                root.feed(root.win("0xa", 100, 100, 800, 600), [root.win("0xa", 100, 100, 800, 600), root.win("0xe", 300, 300, 500, 500, 2)])   // back
                Hypr.refreshWindows()
                root.next()
                break
            case 8:
                if (!root.same(l.placed, 908, 100, 340, 600, "right")) { if (root.at(40)) root.fail("did not come back beside the window " + JSON.stringify(l.placed)); return }
                root.feed(root.win("0xb", 1200, 300, 500, 500), [root.win("0xb", 1200, 300, 500, 500)])   // it closes; another takes focus
                root.snapMark = root.snaps
                Hypr.refreshWindows()
                root.next()
                break
            case 9:   // missing from one snapshot only (a gap in the feed): it keeps its place
                if (root.snaps === root.snapMark) { if (root.at(40)) root.fail("no snapshot came"); return }
                if (!root.same(l.placed, 908, 100, 340, 600, "right")) return root.fail("one missing snapshot moved the panel " + JSON.stringify(l.placed))
                root.next()   // no manual refresh: the frame asks again by itself
                break
            case 10:   // closed: never left mid-screen where the window was, the right edge instead (not the newly focused one)
                if (l.placed.x !== 1564) { if (root.at(40)) root.fail("not at the right edge after the close " + JSON.stringify(l.placed)); return }
                if (root.snaps < root.snapMark + 2) return root.fail("moved without a second snapshot")
                if (l.trackedAddr !== "0xa") return root.fail("re-targeted after the close: " + l.trackedAddr)
                liveLoader.active = false
                root.next()
                break
            case 11:
                if (Hypr.windowUsers !== 0) return root.fail("window feed not released: " + Hypr.windowUsers)
                delayFile.setText("1.2\n")   // the first snapshot comes after the 400 ms fallback
                root.feed(root.win("0xc", 1000, 100, 700, 600), [root.win("0xc", 1000, 100, 700, 600)])
                liveLoader.active = true
                root.next()
                break
            case 12:   // fallback first: no window yet, the panel centred on the right
                if (!liveLoader.item.ready) { if (root.at(12)) root.fail("fallback did not fire"); return }
                if (liveLoader.item.trackedAddr !== "" || liveLoader.item.placed.x !== 1564) return root.fail("snapshot arrived too early to test the late path")
                root.next()
                break
            case 13:  // then the late snapshot still picks the window
                if (liveLoader.item.trackedAddr !== "0xc") { if (root.at(60)) root.fail("a late snapshot did not pick the window"); return }
                if (!root.same(liveLoader.item.placed, 652, 100, 340, 600, "left")) return root.fail("late placement " + JSON.stringify(liveLoader.item.placed))
                if (liveLoader.item.unfoldT < 1) return
                delayFile.setText("")
                root.feed(root.win("0xd", 100, 100, 800, 600), [root.win("0xc", 1000, 100, 700, 600), root.win("0xd", 100, 100, 800, 600)])   // focus moves to 0xd
                root.liveOpen = false
                root.next()
                break
            case 14:  // reopened while it withdraws: the window focused now, not the old one
                if (!root.at(2)) return
                if (liveLoader.item.unfoldT <= 0 && liveLoader.item.crawlT <= 0) return root.fail("withdraw ended before the reopen: nothing tested")
                root.liveOpen = true
                root.next()
                break
            case 15:
                if (liveLoader.item.trackedAddr !== "0xd" || liveLoader.item.unfoldT < 1) { if (root.at(60)) root.fail("reopen kept the old window: " + liveLoader.item.trackedAddr); return }
                if (!root.same(liveLoader.item.placed, 908, 100, 340, 600, "right")) return root.fail("reopen placement " + JSON.stringify(liveLoader.item.placed))
                liveLoader.active = false
                root.special = -98   // monitor 0 shows the drop-down
                root.feed(root.win("0xs", 100, 100, 800, 600, -98), [root.win("0xc", 1000, 100, 700, 600), root.win("0xs", 100, 100, 800, 600, -98)])
                liveLoader.active = true
                root.next()
                break
            case 16:  // a special-workspace drop-down focused at open: beside it while it shows
                if (liveLoader.item.trackedAddr !== "0xs" || liveLoader.item.unfoldT < 1) { if (root.at(60)) root.fail("drop-down not picked: " + liveLoader.item.trackedAddr); return }
                if (!root.same(liveLoader.item.placed, 908, 100, 340, 600, "right")) return root.fail("drop-down placement " + JSON.stringify(liveLoader.item.placed))
                // focus moves to a regular window while the drop-down stays shown on the monitor: still beside it
                root.feed(root.win("0xc", 1000, 100, 700, 600), [root.win("0xc", 1000, 100, 700, 600), root.win("0xs", 100, 100, 800, 600, -98)])
                root.snapMark = root.snaps
                Hypr.refreshWindows()
                root.next()
                break
            case 17:
                if (root.snaps === root.snapMark) { if (root.at(40)) root.fail("no snapshot came"); return }
                if (!root.same(liveLoader.item.placed, 908, 100, 340, 600, "right")) return root.fail("drop-down still shown, but the panel left it " + JSON.stringify(liveLoader.item.placed))
                root.special = 0   // toggled away
                root.feed(root.win("0xc", 1000, 100, 700, 600), [root.win("0xc", 1000, 100, 700, 600), root.win("0xs", 100, 100, 800, 600, -98)])
                Hypr.refreshWindows()
                root.next()
                break
            case 18:
                if (liveLoader.item.placed.x !== 1564) { if (root.at(40)) root.fail("drop-down hidden, not at the right edge " + JSON.stringify(liveLoader.item.placed)); return }
                liveLoader.active = false
                Ui.noteOpenId = ""
                stageLoader.active = true
                root.next()
                break
            case 19: {   // the full view: Space on a repeating to-do moves it on and offers "NEXT · … · CTRL+Z UNDO"
                if (!root.at(12)) return
                const st = stageLoader.item, nl = st.list, today = TimeService.dayKey(new Date())
                const rc = NotesService.capture("stretch @daily", "todo")
                if (!rc.ok) return root.fail("capture: " + JSON.stringify(rc))
                root.rid = rc.id
                nl.tab = "todo"
                nl.selectedId = rc.id
                nl.enter()
                root.key(Qt.Key_Space)
                const r1 = root.rep(), u = nl.advanceUndo
                if (!r1 || r1.done || r1.day === today) return root.fail("full view: no advance " + JSON.stringify(r1))
                if (!u.visible || !u.advanced || u.advanced.id !== rc.id || !/^NEXT · .+ · CTRL\\+Z UNDO$/.test(u.text)) return root.fail("full view: no undo strip: " + u.text)
                root.key(Qt.Key_Space)
                if (root.rep().day !== r1.day) return root.fail("full view: a second Space skipped an occurrence")
                root.key(Qt.Key_Z, Qt.ControlModifier)   // Ctrl+Z in the list
                if (root.rep().day !== today || u.advanced !== null || u.visible) return root.fail("full view: Ctrl+Z did not undo: " + JSON.stringify(root.rep()))
                root.key(Qt.Key_Space)
                if (root.rep().day === today || !u.advanced) return root.fail("full view: no advance after the undo")
                root.next()
                break
            }
            case 20: {   // a tick later (the layout has made room for the strip): a click on it undoes
                const st = stageLoader.item, u = st.list.advanceUndo, today = TimeService.dayKey(new Date())
                keys.mouseClick(u, 4, 4, Qt.LeftButton, Qt.NoModifier, -1)
                if (root.rep().day !== today || u.advanced !== null) return root.fail("full view: a click did not undo")
                // the field: its own text undo wins; with nothing to undo there, Ctrl+Z takes the advance back
                root.key(Qt.Key_Space)
                if (root.rep().day === today || !u.advanced) return root.fail("full view: no advance before the field")
                st.focusField()
                root.key(Qt.Key_A)
                if (st.captureField.text !== "a") return root.fail("field: the A key typed " + JSON.stringify(st.captureField.text) + " focus " + st.captureField.activeFocus)
                root.key(Qt.Key_Z, Qt.ControlModifier)   // the field has something to undo: its typing goes, the offer stays
                if (st.captureField.text !== "" || st.captureField.canUndo) return root.fail("field Ctrl+Z did not undo the typing: " + JSON.stringify(st.captureField.text))
                if (root.rep().day === today || !u.advanced) return root.fail("field Ctrl+Z undid the advance instead of the text")
                root.key(Qt.Key_Z, Qt.ControlModifier)
                if (root.rep().day !== today || u.advanced !== null) return root.fail("field Ctrl+Z with nothing to undo did not undo the advance")
                // the offer goes when its row can't be the one Ctrl+Z means: tab / day change, the editor, a Delete
                const nl = st.list, again = () => { nl.tab = "todo"; nl.selectedId = root.rid; nl.enter(); root.key(Qt.Key_Space); return root.rep().day !== today && !!u.advanced }
                if (!again()) return root.fail("no advance (tab)")
                nl.tab = "note"
                if (u.advanced !== null) return root.fail("a tab change kept the offer")
                st.focusField()
                root.key(Qt.Key_Z, Qt.ControlModifier)
                if (root.rep().day === today) return root.fail("a stale offer was undone after a tab change")
                if (!NotesService.undoAdvance(root.rid) || !again()) return root.fail("no advance (day)")
                Ui.noteDay = "2031-01-02"
                const dayKept = u.advanced !== null
                Ui.noteDay = ""
                if (dayKept) return root.fail("a day change kept the offer")
                if (!NotesService.undoAdvance(root.rid) || !again()) return root.fail("no advance (editor)")
                st.openEditor(root.rid)
                if (u.advanced !== null) return root.fail("opening the editor kept the offer")
                root.next()
                break
            }
            case 21: {   // a tick later (the editor has taken focus): back to the list, Delete the offered to-do
                const st = stageLoader.item, nl = st.list, u = nl.advanceUndo, today = TimeService.dayKey(new Date())
                st.editorClosed("")
                if (!NotesService.undoAdvance(root.rid)) return root.fail("no undo after the editor")
                nl.selectedId = root.rid
                nl.enter()
                root.key(Qt.Key_Space)
                if (root.rep().day === today || !u.advanced) return root.fail("no advance (delete)")
                root.key(Qt.Key_Delete)
                if (root.rep() || u.advanced !== null) return root.fail("deleting the offered to-do kept the offer " + !!root.rep() + " " + JSON.stringify(u.advanced) + " sel " + nl.selectedId + " focus " + nl.listFocused)
                // tab-aware capture in full view: todo -> todo, note -> note, days -> dated, scratch -> scratch, Tab on todo -> scratch
                nl.tab = "todo"; st.captureField.text = "buy milk"; st.submit(false)
                if (!nl.rows.some(r => r.text === "buy milk" && r.kind === "todo")) return root.fail("todo tab captured into wrong kind: " + JSON.stringify(nl.rows))
                nl.tab = "todo"; st.captureField.text = "scratch flip"; st.todo = true; st.submit(false)
                if (!NotesService.ofKind("scratch").some(r => r.text === "scratch flip")) return root.fail("todo tab + Tab did not flip to scratch")
                nl.tab = "note"; st.captureField.text = "design doc"; st.submit(false)
                if (!nl.rows.some(r => r.text === "design doc" && r.kind === "note")) return root.fail("note tab captured into wrong kind: " + JSON.stringify(nl.rows))
                nl.tab = "days"; st.captureField.text = "dentist"; st.submit(false)
                if (!nl.rows.some(r => r.text === "dentist" && r.day === nl.day)) return root.fail("days tab did not date capture: " + JSON.stringify(nl.rows))
                nl.tab = "scratch"; st.captureField.text = "quick line"; st.submit(false)
                if (!nl.rows.some(r => r.text === "quick line" && r.kind === "scratch")) return root.fail("scratch tab captured into wrong kind")
                stageLoader.active = false
                console.log("CHECK_PASS")
                Qt.quit()
            }
            }
        }
    }
}
`)
    const env = { ...process.env, HOME: homeDir, XDG_CONFIG_HOME: join(homeDir, ".config"), XDG_CACHE_HOME: join(homeDir, ".cache"),
        XDG_STATE_HOME: join(homeDir, ".local/state"), XDG_RUNTIME_DIR: runDir, QT_QPA_PLATFORM: "offscreen",
        CHAMELEON_STATE_DIR: stateDir, CHAM_FAKE_HYPR: fake, PATH: binDir + ":" + (process.env.PATH || "") }
    for (const k of ["WAYLAND_DISPLAY", "DISPLAY", "HYPRLAND_INSTANCE_SIGNATURE", "DBUS_SESSION_BUS_ADDRESS"]) delete env[k]
    const r = spawnSync(qsBin, ["--no-color", "-p", shellDir], { env, encoding: "utf8", timeout: 30000, killSignal: "SIGKILL" })
    const out = (r.stdout || "") + (r.stderr || "")
    if (process.env.DBG) console.log(out)
    const bad = out.split(/\r?\n/).filter(l => /TypeError|ReferenceError|SyntaxError|is not a type|Binding loop|Cannot assign|Unable to assign|CHECK_FAIL|NotesSide.*(Error|error)/.test(l))
    assert.ok(r.status === 0 && !bad.length && out.includes("CHECK_PASS"), "offscreen: code=" + r.status + " " + ([...new Set(bad)].slice(0, 8).join(" ; ") || out.slice(-2000)))
    console.log("PASS offscreen: one notes overlay at a time + grab guard; noteOpenId opens the stage; side placement wiring (right, left, inside, none), ink open/close; live window followed, right edge when it closes (missing from two snapshots: one gap ignored, the second asked for by the frame) / its workspace is switched away / a drop-down is hidden (the monitor's specialWorkspace from Quickshell.Hyprland, not focus), feed released; a late first snapshot still picks the window; a reopen during the withdraw picks the window focused now; the full view: Space on a repeating to-do offers 'NEXT · … · CTRL+Z UNDO', a 2nd Space never skips, Ctrl+Z in the list / a click / Ctrl+Z in a field with nothing to undo takes it back, the field's own text undo still wins; the offer drops on a tab / day change, the editor, a Delete of that row")
} finally {
    rmSync(dir, { recursive: true, force: true })
}
