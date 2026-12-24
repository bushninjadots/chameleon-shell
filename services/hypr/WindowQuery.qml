pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Io

Process {
    id: query
    required property bool wanted
    property var workspace: ({ id: 1, name: "1" })
    property var window: null
    property var clients: []
    property var previousSections: []
    property bool pending: false
    property bool fresh: false
    property string payload: ""
    property int generation: 0
    property int runningGeneration: -1
    signal snapshotReady()
    signal retitled()

    function request() {
        if (!wanted) return
        if (running) {
            pending = true
            return
        }
        pending = false
        runningGeneration = generation
        payload = ""
        running = true
    }

    onWantedChanged: {
        generation++
        if (!wanted) { pending = false; fresh = false }
        else request()
    }
    onExited: (code, status) => {
        if (wanted && runningGeneration === generation && code === 0 && status === 0) publish(payload)
        else fresh = false
        if (pending || (wanted && runningGeneration !== generation)) {
            pending = true
            Qt.callLater(flushPending)
        }
    }

    function flushPending() {
        if (pending && !running) request()
    }

    function publish(text) {
        if (!wanted) return
        const parts = text.split(/^---$/m).map(part => part.trim())
        if (parts.length !== 3) { fresh = false; return }
        let ws, win, list
        try {
            ws = JSON.parse(parts[0])
            win = JSON.parse(parts[1])
            list = JSON.parse(parts[2])
        } catch (error) { fresh = false; return }
        if (!ws || ws.id === undefined || !Array.isArray(list) || (win !== null && (typeof win !== "object" || Array.isArray(win)))) { fresh = false; return }
        if (parts[0] !== previousSections[0]) workspace = ws
        if (parts[1] !== previousSections[1]) window = win && win.address ? win : null
        if (parts[2] !== previousSections[2]) clients = list
        previousSections = parts
        fresh = true
        snapshotReady()
    }

    // windowtitlev2 carries "address,title": write it into the snapshot instead of asking Hyprland again. Terminals
    // animate their titles, so changes are gathered and applied at most four times a second.
    property var titles: ({})
    property Timer titleTimer: Timer { interval: 250; onTriggered: query.applyTitles() }
    function retitle(data) {
        const cut = String(data).indexOf(",")
        if (!wanted || cut < 1) return
        titles["0x" + String(data).slice(0, cut).replace(/^0x/, "")] = String(data).slice(cut + 1)
        if (!titleTimer.running) titleTimer.start()
    }
    function applyTitles() {
        const now = titles
        titles = {}
        if (!wanted) return
        const next = c => c && now[c.address] !== undefined && now[c.address] !== c.title ? Object.assign({}, c, { title: now[c.address] }) : c
        const list = clients.map(next), win = next(window)
        if (list.some((c, i) => c !== clients[i])) { clients = list; previousSections[2] = "" }
        if (win !== window) { window = win; previousSections[1] = "" }
        retitled()
    }

    stdout: StdioCollector {
        onStreamFinished: query.payload = text
    }
}
