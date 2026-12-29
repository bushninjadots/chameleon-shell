pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "media/EqMath.js" as EQ

// EqualiserService — the equaliser: a curve for each output (speakers, headphones), kept in
// ~/.local/state/chameleon/equaliser.json, and the filter that makes it (tools/equaliser.py, only while it is on and has
// something to do). It changes everything you hear; the output, its volume and its keys stay as they are. The full-screen
// music player draws it (modules/music/EqPane.qml).
Singleton {
    id: root
    property bool on: false
    property var outputs: ({})                    // { output's name: its points }
    property int editors: 0                       // open pictures of it: the filter waits ready, so a first touch makes no gap
    property bool original: false                 // held: hear it as it was
    property string error: ""
    readonly property string output: AudioService.sink ? String(AudioService.sink.name || "") : ""
    readonly property string outputLabel: AudioService.sink ? AudioService.sinkLabel(AudioService.sink) : ""
    readonly property var points: EQ.clean(root.outputs[root.output])
    readonly property bool wanted: root.on && root.output !== "" && (root.points.length > 0 || root.editors > 0)
    readonly property bool working: filter.running && filter.ready

    function setOn(v) { if (root.on === v) return; root.on = v; root.error = ""; save.restart() }
    function setPoints(list) {
        if (!root.output) return
        const all = Object.assign({}, root.outputs), names = Object.keys(all)
        if (!(root.output in all) && names.length >= 40) delete all[names[0]]
        all[root.output] = EQ.clean(list)
        root.outputs = all
        save.restart()
    }

    // ── the filter ──
    readonly property string line: JSON.stringify(EQ.controls(root.original ? [] : root.points))
    onLineChanged: if (!pace.running) pace.start()
    Timer { id: pace; interval: 25; onTriggered: if (filter.running) filter.say() }        // a drag moves faster than it needs to be told
    onWantedChanged: { again.tries = 0; again.stop(); filter.running = root.wanted }
    Process {
        id: filter
        property bool ready: false
        function say() { write(root.line + "\n") }
        command: ["python3", "-I", Quickshell.shellDir + "/tools/equaliser.py"]
        stdinEnabled: true
        onStarted: say()
        stdout: SplitParser { onRead: line => { if (line === "on") { filter.ready = true; root.error = "" } } }
        stderr: SplitParser { onRead: line => { if (line.startsWith("[!]")) root.error = line.slice(4) } }
        onExited: {
            filter.ready = false
            if (root.wanted && again.tries < 5) again.start()
        }
    }
    Timer {                                       // PipeWire was restarted, or isn't there yet
        id: again
        property int tries: 0
        interval: 2000 * Math.pow(2, tries)
        onTriggered: { tries++; if (root.wanted) filter.running = true }
    }

    // ── kept ──
    Timer { id: save; interval: 500; onTriggered: root.flushNow() }
    function flushNow() { save.stop(); file.setText(JSON.stringify({ on: root.on, outputs: root.outputs }) + "\n") }
    Component.onDestruction: if (save.running) flushNow()
    FileView {
        id: file
        path: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/chameleon/equaliser.json"
        printErrors: false; atomicWrites: true; blockLoading: true
        onLoaded: {
            try {
                const j = JSON.parse(text()), all = {}
                for (const name of Object.keys(j.outputs || {}).slice(-40)) all[name] = EQ.clean(j.outputs[name])
                root.outputs = all
                root.on = j.on === true
            } catch (e) { }                       // not readable: begin with none
        }
    }
}
