pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Hyprland
import Quickshell.Io

// The workspace, the focused window and all windows, as Hyprland tells them. Asked over Quickshell's own Hyprland socket: no
// program is started, however often a window opens, moves or takes the focus. Only when that socket cannot be reached does
// `command` (tools/hypr-query.sh windows) ask instead, for the rest of the session.
QtObject {
    id: query
    required property bool wanted
    required property var command
    property string path: Hyprland.requestSocketPath
    property var workspace: ({ id: 1, name: "1" })
    property var window: null
    property var clients: []
    property var previousSections: []
    property bool pending: false
    property bool fresh: false
    property bool running: false
    property bool lineDead: false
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
        running = true
        if (path === "" || lineDead) { script.payload = ""; script.running = true; return }
        patience.restart()
        line.connected = true
    }

    // parts: the three answers, or null when there was none
    function finish(parts) {
        if (!running) return
        running = false
        patience.stop()
        line.connected = false          // the answer is whole. Left to Hyprland, every closed line is a warning in the log
        if (wanted && runningGeneration === generation && parts) publish(parts)
        else fresh = false
        if (pending || (wanted && runningGeneration !== generation)) {
            pending = true
            Qt.callLater(flushPending)
        }
    }

    property Socket line: Socket {
        path: query.path
        parser: StdioCollector {
            waitForEnd: false
            onDataChanged: {
                const parts = text.split("\n\n\n")
                if (query.running && parts.length === 3 && query.whole(parts[2])) query.finish(parts.map(part => part.trim()))
            }
        }
        onConnectedChanged: {
            if (!connected) { query.finish(null); return }
            write("[[BATCH]]j/activeworkspace;j/activewindow;j/clients")      // at once: Hyprland waits for it
            flush()
        }
        onError: {
            if (connected || !query.running || query.lineDead) return
            console.warn("chameleon: Hyprland's socket cannot be reached, asking hyprctl for the windows instead")
            query.lineDead = true
            query.patience.stop()
            query.script.payload = ""
            query.script.running = true
        }
    }
    property Timer patience: Timer { interval: 5000; onTriggered: query.finish(null) }
    function whole(list) {
        if (!/\]\s*$/.test(list)) return false      // cheap, before the real test
        try { JSON.parse(list); return true } catch (error) { return false }
    }

    property Process script: Process {
        property string payload: ""
        command: query.command
        stdout: StdioCollector { onStreamFinished: query.script.payload = text }
        onExited: (code, status) => query.finish(code === 0 && status === 0 ? payload.split(/^---$/m).map(part => part.trim()) : null)
    }

    onWantedChanged: {
        generation++
        if (!wanted) { pending = false; fresh = false }
        else request()
    }
    function flushPending() {
        if (pending && !running) request()
    }

    function publish(parts) {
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
}
