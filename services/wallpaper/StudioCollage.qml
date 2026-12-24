import QtQuick
import Quickshell
import Quickshell.Io
import "StudioJob.js" as SJ

// StudioCollage — the Studio's collage: its pictures and settings, a small draft redone shortly after a change, and the
// finished wallpaper. tools/make-panels.sh draws both, and says where each panel is and which part of its picture shows.
Scope {
    id: root
    required property var studio
    readonly property int most: 6
    property var queue: []                   // picture paths, in order
    property string mode: "shards"
    property int gap: 12                     // as on a 1080 px high screen; the tool scales it
    property int angle: 10
    property bool line: false
    property string ground: "auto"           // what shows between the pictures
    property var places: ({})                // path → { x, y, zoom } once a picture was moved by hand
    property int picked: -1                  // the picture being worked on
    property bool large: false               // the preview takes the place of the folder's pictures

    property string path: ""
    property int rev: 0
    property var panels: []                  // of the draft shown: { image, points, x, y, zoom, across, down, stretch, small }
    property var shown: []                   // the queue that draft was made from
    property int backdrop: -1
    property string problem: ""
    property alias running: worker.busy
    readonly property bool ready: queue.length >= 2
    readonly property bool hasBackdrop: mode === "portal" || mode === "diamond"      // the first picture lies behind the others
    readonly property bool slants: mode === "shards" || mode === "editorial" || mode === "prism"
    readonly property bool edgeToEdge: gap === 0 && ["mosaic", "feature", "strips", "shards"].includes(mode)
    readonly property real shape: studio.minW / Math.max(1, studio.minH)
    readonly property string cache: (Quickshell.env("XDG_CACHE_HOME") || (studio.home + "/.cache")) + "/chameleon"
    // pictures that have to be enlarged so much that they look soft, as positions in the queue
    readonly property var soft: panels.filter(p => p.stretch > 1.8 && p.image !== backdrop && shown[p.image] === queue[p.image]).map(p => p.image)

    readonly property var settings: ({ mode: mode, gap: gap, angle: angle, line: line, ground: ground })
    function restore(s) {
        if (!s || typeof s !== "object") return
        if (["mosaic", "feature", "strips", "shards", "slice", "portal", "rails", "glitch", "editorial", "diamond", "prism"].includes(s.mode)) mode = s.mode
        if ([0, 6, 12, 24].includes(s.gap)) gap = s.gap
        if ([6, 10, 15].includes(s.angle)) angle = s.angle
        if (typeof s.line === "boolean") line = s.line
        if (["auto", "dark", "light", "blur", "tint"].includes(s.ground)) ground = s.ground
    }

    function indexOf(path) { return queue.indexOf(path) }
    function add(paths) {
        const next = queue.slice()
        let left = 0
        for (const p of paths) if (p && !next.includes(p)) { if (next.length < most) next.push(p); else left++ }
        if (left) studio.report(qsTr("A collage holds %1 pictures. Take one out first.").arg(most), true)
        if (next.length !== queue.length) { queue = next; picked = next.length - 1 }
    }
    function remove(path) {
        const at = queue.indexOf(path)
        if (at < 0) return
        queue = queue.filter(p => p !== path)
        picked = Math.min(at, queue.length - 1)
    }
    function toggle(path) { if (indexOf(path) >= 0) remove(path); else add([path]) }
    function move(from, to) {
        if (from < 0 || from >= queue.length || to < 0 || to >= queue.length || from === to) return
        queue = SJ.moveItem(queue, from, to); picked = to
    }
    function mix() {
        const next = queue.slice()
        for (let i = next.length - 1; i > 0; i--) { const j = Math.floor(Math.random() * (i + 1)); [next[i], next[j]] = [next[j], next[i]] }
        if (next.join("\n") === queue.join("\n")) next.push(next.shift())
        queue = next
    }
    function clear() { queue = []; places = ({}); picked = -1; large = false }
    function place(path, spot) {             // null: chosen by itself again
        const next = Object.assign({}, places)
        if (spot) next[path] = spot; else delete next[path]
        places = next
    }

    function args(out, w, h) {
        const list = [studio.toolDir + "/make-panels.sh", mode, out, "--size", w + "x" + h, "--gap", String(gap), "--angle", String(angle),
            "--border", line ? "auto" : "none", "--bg", ground]
        queue.forEach((p, i) => { const s = places[p]; if (s) list.push("--place", (i + 1) + ":" + [s.x, s.y, s.zoom].map(v => v.toFixed(5)).join(",")) })
        return list.concat(queue)
    }
    function make() {
        const out = studio.outputDir + "/collage-" + mode + "-" + studio.stamp() + ".jpg"
        if (ready) studio.startJob("panels", qsTr("Making the collage…"), out, args(out, studio.minW, studio.minH))
    }

    readonly property string wanted: JSON.stringify([queue, settings, places, large, studio.minW, studio.minH])
    onWantedChanged: {
        problem = ""
        if (ready) settle.restart()
        else { settle.stop(); path = ""; panels = []; shown = []; backdrop = -1; rev++ }
    }
    function render() {
        if (!ready) return
        if (worker.busy) { worker.pending = true; return }
        const long = large ? 1600 : 720, w = Math.round(shape >= 1 ? long : long * shape), h = Math.round(shape >= 1 ? long / shape : long)
        worker.pending = false; worker.busy = true; worker.line = ""; worker.reason = ""
        worker.made = queue.slice(); worker.scale = studio.minW / w
        worker.command = args(cache + "/collage-draft.jpg", w, h).concat(["--draft", "--json"])
        worker.running = true
    }
    Timer { id: settle; interval: 160; onTriggered: root.render() }
    Process {
        id: worker
        property bool pending: false
        property bool busy: false
        property string line: ""
        property string reason: ""
        property var made: []
        property real scale: 1
        stdout: SplitParser { onRead: text => worker.line = text }
        stderr: SplitParser { onRead: text => { if (text.trim()) worker.reason = text.trim() } }
        onExited: code => {
            busy = false
            if (pending) Qt.callLater(root.render)
            if (!root.ready) return
            try {
                if (code !== 0) throw new Error(reason)
                const told = JSON.parse(line)
                root.panels = told.panels.map(p => Object.assign(p, { stretch: p.stretch * scale }))
                root.backdrop = told.backdrop === null ? -1 : told.backdrop
                root.shown = made
                root.path = root.cache + "/collage-draft.jpg"
                root.rev++
            } catch (e) { root.problem = reason || qsTr("The preview could not be made.") }
        }
        onRunningChanged: if (!running && busy) startCheck.restart()
    }
    Timer { id: startCheck; interval: 1500; onTriggered: if (!worker.running && worker.busy) { worker.busy = false; root.problem = qsTr("The preview could not be made.") } }
}
