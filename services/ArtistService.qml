pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// ArtistService — artist bio, photo and discography for Inkform Music's Artist tab, through tools/artist-info.py
// (MusicBrainz + Wikipedia, cached on disk for 30 days). Runs only when a view asks; one lookup at a time, the
// latest request wins. Only the artist name leaves the machine.
Singleton {
    id: root

    readonly property bool online: (ShellState.layout || {}).mediaOnline !== false      // Settings › Activity privacy
    property var info: ({})          // name (lower case) → result object ({ none: true } when not found)
    property string loading: ""      // name being fetched
    property string failed: ""       // name whose last fetch failed (network)
    property string _want: ""

    function get(name) { return info[String(name || "").toLowerCase()] || null }
    function request(name) {
        const n = String(name || "").trim()
        if (!online || !n || get(n) || loading === n) return
        _want = n
        if (!proc.running) _start()
    }
    function _start() {
        if (!_want) return
        loading = _want; failed = ""; _want = ""
        proc.command = ["python3", "-I", Quickshell.shellDir + "/tools/artist-info.py", loading]
        proc.running = true
    }
    Process {
        id: proc
        stdout: StdioCollector { id: out }
        onExited: code => {
            const n = root.loading
            if (code === 0) {
                let d = null
                try { d = JSON.parse(out.text) } catch (e) { d = null }
                if (d) { const m = Object.assign({}, root.info); m[n.toLowerCase()] = d; root.info = m }
                else root.failed = n
            } else root.failed = n
            root.loading = ""
            if (root._want) root._start()
        }
    }
}
