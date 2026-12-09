pragma Singleton
import QtQuick
import Quickshell
import "state/Invariants.js" as Inv

// StateDoctor — checks the merged settings once they have loaded. A fatal finding (a bar you cannot see or reach)
// raises a critical notification with a RESTORE LAST GOOD action; a clean boot that stays up for 10 s saves a
// good-state snapshot (state/snapshots/good-1..5, tools/state-snapshot.sh). IPC: chameleon doctor | restoreGood | snapshot.
// Never restores by itself: the user picks restore, from the notification, IPC or tools/chameleon-doctor.mjs.
Singleton {
    id: root
    readonly property string tool: Quickshell.shellDir + "/tools/state-snapshot.sh"
    readonly property bool ready: ShellState.loaded && ShellState.barGeometryReady && ShellState.themeLoaded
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
    function snapshot(label) { Quickshell.execDetached([tool, "save", ShellState.dir, label || "manual"]) }
    // the files change on disk; ShellState's watchers reload them
    function restoreGood() { Quickshell.execDetached([tool, "restore", ShellState.dir]) }

    function boot() {
        if (_booted || !ready) return
        _booted = true
        settle.start()
    }
    onReadyChanged: boot()
    Component.onCompleted: boot()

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
