pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// CoverService — 0 ms disk-indexed + parallel daemon album cover resolver for Chameleon.
// Reads ~/.cache/chameleon/covers/index.json on startup for instant hits and streams
// uncached artist/album/title lookups to a persistent 4-worker cover-fetch.py --daemon.
Singleton {
    id: root

    readonly property string cachePath: (Quickshell.env("XDG_CACHE_HOME") || (Quickshell.env("HOME") + "/.cache")) + "/chameleon/covers/index.json"
    // Settings › Activity privacy: off = nothing about what plays leaves the machine; covers fetched before still show
    readonly property bool online: (ShellState.layout || {}).mediaOnline !== false
    property var paths: ({})          // key → cached file path, "" for a recent miss
    property var _pending: ({})
    property var _outbox: []
    property bool _started: false

    readonly property var _noiseRe: /\s*[\(\[][^\)\]]*(remaster|flac|mp3|explicit|bonus|deluxe|edition|version|disc|cd\s*\d|live|ost|single|ep)[^\)\]]*[\)\]]/ig

    function _norm(s) {
        return String(s || "").replace(_noiseRe, "").toLowerCase().replace(/[^a-z0-9]+/g, "")
    }

    function _key(artist, album, title) {
        return String(artist || "").trim().toLowerCase() + "\n" + (_norm(album) || _norm(title || ""))
    }

    function url(artist, album, title) {
        if (!artist || (!album && !title)) return ""
        const k = _key(artist, album, title)
        if (k in paths) return paths[k] ? "file://" + paths[k] : ""
        if (!online) return ""
        Qt.callLater(root.request, String(artist), String(album || ""), String(title || ""))
        return ""
    }

    function request(artist, album, title) {
        if (!online || !artist || (!album && !title)) return
        const k = _key(artist, album, title)
        if (k in paths || _pending[k]) return
        const p = Object.assign({}, _pending)
        p[k] = true
        _pending = p
        _send(JSON.stringify({ k: k, artist: String(artist), album: String(album || ""), title: String(title || "") }))
    }

    function _send(line) {
        idleTimer.stop()
        if (daemon.running && _started) {
            daemon.write(line + "\n")
            return
        }
        _outbox = _outbox.concat([line])
        if (!daemon.running) daemon.running = true
    }

    function _flushOutbox() {
        if (!daemon.running || !_started || !_outbox.length) return
        const batch = _outbox
        _outbox = []
        for (let i = 0; i < batch.length; i++) daemon.write(batch[i] + "\n")
    }

    function _hasPending() {
        for (const k in _pending) return true
        return false
    }

    FileView {
        id: indexFile
        path: root.cachePath
        preload: true
        printErrors: false
        onLoaded: {
            try {
                const parsed = JSON.parse(text())
                if (parsed && typeof parsed === "object") {      // a miss from before the index was read doesn't hide a cover that is in it
                    const m = Object.assign({}, parsed)
                    for (const k in root.paths) if (root.paths[k] || !m[k]) m[k] = root.paths[k]
                    root.paths = m
                }
            } catch (e) {}
        }
    }

    Timer {
        id: idleTimer
        interval: 30000
        onTriggered: {
            if (daemon.running && root._started && !root._hasPending()) daemon.write("{\"quit\":true}\n")
        }
    }

    Process {
        id: daemon
        stdinEnabled: true
        command: ["python3", "-I", Quickshell.shellDir + "/tools/cover-fetch.py", "--daemon"]
        onStarted: {
            root._started = true
            root._flushOutbox()
        }
        stdout: SplitParser {
            onRead: line => {
                const s = String(line || "").trim()
                if (!s) return
                try {
                    const res = JSON.parse(s)
                    if (!res || typeof res.k !== "string") return
                    const m = Object.assign({}, root.paths)
                    m[res.k] = res.path || m[res.k] || ""
                    root.paths = m
                    const p = Object.assign({}, root._pending)
                    delete p[res.k]
                    root._pending = p
                    if (!root._hasPending()) idleTimer.restart()
                } catch (e) {}
            }
        }
        onExited: {
            root._started = false
            // Clear stalled pending entries if exited unexpectedly
            if (root._hasPending()) root._pending = ({})
            if (root._outbox.length) Qt.callLater(() => { if (!daemon.running) daemon.running = true })
        }
    }
}
