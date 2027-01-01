pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "state/Invariants.js" as Inv

// StateDoctor — checks the merged settings once they have loaded. A fatal finding (a bar you cannot see or reach)
// raises a critical notification with a RESTORE LAST GOOD action; a clean boot that stays up for 10 s saves a
// good-state snapshot (state/snapshots/good-1..5, tools/state-snapshot.sh). IPC: chameleon doctor | restoreGood | snapshot.
// Never restores by itself: the user picks restore, from the notification, IPC or tools/chameleon-doctor.mjs.
Singleton {
    id: root
    readonly property string tool: Quickshell.shellDir + "/tools/state-snapshot.sh"
    readonly property bool ready: ShellState.allDomainsReady
    property var findings: []
    readonly property bool fatal: findings.some(f => f.level === "fatal")
    property bool _booted: false

    function domains() {
        return { theme: ShellState.theme, geometry: ShellState.geometry, layout: ShellState.layout, hud: ShellState.hud, hypr: ShellState.hypr }
    }
    function run() { findings = Inv.check(domains()); return findings }
    function report() {
        const f = run()
        return f.length ? f.map(Inv.line).join("\n") : "settings ok"
    }
    property string recoveryStatus: ""
    function showFailure(message) {
        recoveryStatus = message
        Quickshell.execDetached(["notify-send", "-u", "critical", "-a", "Chameleon", "Settings recovery", message])
    }
    function snapshot(label) {
        if (ShellState.safeMode || !ready || ShellState.pendingWrites || restoreProc.running || snapshotProc.running || Inv.fatal(run()).length) {
            recoveryStatus = "Snapshot deferred: settings not settled or invalid"
            return
        }
        snapshotProc.command = [tool, "save", ShellState.dir, label || "manual"]
        snapshotProc.running = true
    }
    function restoreGood() {
        if (ShellState.safeMode) { showFailure("Restart normally before restoring settings."); return }
        if (!ready || ShellState.pendingWrites || restoreProc.running || snapshotProc.running) {
            showFailure("Wait for pending settings writes, or resolve their errors, before restoring.")
            return
        }
        restoreProc.generation = ShellState.editGeneration
        restoreProc.payload = ""
        restoreProc.errorText = ""
        restoreProc.running = true
    }
    Process {
        id: snapshotProc
        onExited: code => { if (code > 1) root.showFailure("Could not save a complete snapshot"); else root.recoveryStatus = code === 0 ? "Snapshot saved" : "Snapshot unchanged" }
    }
    Process {
        id: restoreProc
        property int generation: 0
        property string payload: ""
        property string errorText: ""
        command: [root.tool, "read", ShellState.dir]
        stdout: StdioCollector { onStreamFinished: restoreProc.payload = text }
        stderr: StdioCollector { onStreamFinished: restoreProc.errorText = text.trim() }
        onExited: code => {
            if (code !== 0) { root.showFailure(errorText || "No usable snapshot"); return }
            let doc
            try { doc = JSON.parse(payload) } catch (e) { root.showFailure("Invalid snapshot"); return }
            const error = ShellState.restoreDomains(doc, generation, true)
            if (error) root.showFailure(error)
            else root.recoveryStatus = "Snapshot restored; saving validated settings"
        }
    }

    function boot() {
        if (ShellState.safeMode || _booted || !ready) return
        _booted = true
        settle.start()
    }
    onReadyChanged: boot()
    Component.onCompleted: { closeFolders(); boot() }
    // What the shell keeps about you (activity, notes, settings, covers of what you heard) is for you alone: its folders are
    // closed to other accounts on this computer, whatever the files in them allow.
    function closeFolders() {
        const home = Quickshell.env("HOME"), at = (name, usual) => (Quickshell.env(name) || home + usual) + "/chameleon"
        if (home) Quickshell.execDetached(["install", "-d", "-m", "700", "--", ShellState.dir, home + "/.local/state/chameleon",
            at("XDG_STATE_HOME", "/.local/state"), at("XDG_CACHE_HOME", "/.cache")])
    }

    // let migrations and the first debounced saves land before judging or copying the files
    Timer {
        id: settle; interval: 1500
        onTriggered: {
            const bad = Inv.fatal(root.run())
            if (bad.length) {
                console.warn("chameleon: settings look broken:", bad.map(Inv.line).join("; "))
                Quickshell.execDetached([root.tool, "alert", ShellState.dir, Quickshell.shellDir, bad.map(f => f.msg).join("; ")])
            } else stable.start()
        }
    }
    Timer {
        id: stable; interval: 10000
        onTriggered: if (Inv.fatal(root.run()).length === 0) root.snapshot("boot")
    }
}
