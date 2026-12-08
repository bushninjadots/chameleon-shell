pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// CoverService — album covers for Inkform Music when the music files carry none: tools/cover-fetch.py looks the
// album up on MusicBrainz / Cover Art Archive once and caches the JPEG for good. url() is safe in bindings: it
// returns "" at first, queues the look-up, and the binding updates when the file lands. One fetch at a time.
Singleton {
    id: root

    property var paths: ({})          // key → cached path, "" for a known miss
    property var _queue: []
    property var _pending: ({})

    function _key(artist, album) { return (String(artist) + "\n" + String(album)).toLowerCase() }
    function url(artist, album) {
        if (!artist || !album) return ""
        const k = _key(artist, album)
        if (k in paths) return paths[k] ? "file://" + paths[k] : ""
        Qt.callLater(root.request, String(artist), String(album))
        return ""
    }
    function request(artist, album) {
        const k = _key(artist, album)
        if (k in paths || _pending[k]) return
        _pending[k] = true
        _queue = _queue.concat([{ k: k, artist: artist, album: album }])
        _pump()
    }
    function _pump() {
        if (proc.running || !_queue.length) return
        const job = _queue[0]
        _queue = _queue.slice(1)
        proc.k = job.k
        proc.command = ["python3", "-I", Quickshell.shellDir + "/tools/cover-fetch.py", job.artist, job.album]
        proc.running = true
    }
    Process {
        id: proc
        property string k: ""
        stdout: StdioCollector { id: out }
        onExited: code => {
            const m = Object.assign({}, root.paths)
            m[proc.k] = code === 0 ? out.text.trim() : ""
            root.paths = m
            delete root._pending[proc.k]
            Qt.callLater(root._pump)
        }
    }
}
