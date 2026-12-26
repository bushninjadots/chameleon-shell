pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// ArtistService — artist story, photo and discography for Inkform Music's Artist tab and the Artist wiki widget, through
// tools/artist-info.py (MusicBrainz + Wikipedia, cached on disk for 30 days). Runs only when a view asks; one lookup at a
// time, the latest request wins. `early` has the words while the pictures are still on their way. Only the artist name
// leaves the machine.
Singleton {
    id: root

    readonly property bool online: (ShellState.layout || {}).mediaOnline !== false      // Settings › Activity privacy
    property var info: ({})          // name (lower case) → result object ({ none: true } when not found)
    property var early: null         // { key: name in lower case, data } of the lookup that runs, once its words are there
    property string loading: ""      // name being fetched
    property string failed: ""       // name whose last fetch failed (network)
    property string _want: ""

    function get(name) { return info[String(name || "").toLowerCase()] || null }
    function words(name) { return get(name) || (early && early.key === String(name || "").toLowerCase() ? early.data : null) }
    function request(name) {
        const n = String(name || "").trim()
        if (!online || !n) return
        if (get(n) || (loading === n && !proc.dropped)) { _want = ""; return }      // back at an artist that is known or on its way: nothing else is waited for
        _want = n
        if (!proc.running) _start()
        else { proc.dropped = true; proc.running = false }      // next artist wins immediately: drop the stale lookup
    }
    function _start() {
        if (!_want) return
        loading = _want; failed = ""; _want = ""; early = null
        proc.result = null; proc.dropped = false
        proc.command = ["python3", "-I", Quickshell.shellDir + "/tools/artist-info.py", "--early", loading]
        proc.running = true
    }
    Process {
        id: proc
        property var result: null
        property bool dropped: false
        stdout: SplitParser {
            onRead: line => {
                if (proc.dropped) return
                let d = null
                try { d = JSON.parse(line) } catch (e) { return }
                if (d && d.early) {
                    root.early = { key: root.loading.toLowerCase(), data: d }
                    if (root._want) { proc.dropped = true; proc.running = false }
                }
                else if (d) proc.result = d
            }
        }
        onExited: code => {
            const n = root.loading
            if (!dropped && code === 0 && result) { const m = Object.assign({}, root.info); m[n.toLowerCase()] = result; root.info = m }
            else if (!dropped) root.failed = n
            root.loading = ""; root.early = null
            if (root._want && !root.get(root._want)) root._start()
            else root._want = ""
        }
    }
}
