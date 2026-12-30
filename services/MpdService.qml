pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// MpdService — MPD queue, playlists, album look-ups and Like stickers for Inkform Music, through tools/mpd.py
// (one JSON line per call; argument arrays, no shell). Work only while users > 0 AND the active MPRIS player is MPD:
// an `mpd.py idle` process blocks on MPD's change events, so nothing polls. Likes are MPD stickers (rating=10).
Singleton {
    id: root

    property int users: 0
    property bool coverWanted: false   // AlbumInk: the song's cover alone, for as long as it draws one
    readonly property bool isMpd: MprisService.mpd
    readonly property bool active: users > 0 && isMpd
    readonly property bool metaActive: (users > 0 || coverWanted || MprisService.users > 0 || MprisService.exact) && isMpd
    property var _meta: null           // lightweight current-track lookup when metaActive && !active

    property bool reachable: false
    property string lastError: ""
    signal actionFailed(string message)
    property var status: ({ state: "stop", song: -1, songid: -1, length: 0, random: false, repeat: false })
    property var window: []          // queue slice: up to 5 played + current + up to 40 next (pos, id, title, …)
    property int windowStart: 0
    property var playlists: []       // [{ name, count, stored, first }]
    readonly property var storedPlaylists: playlists.filter(p => p.stored)
    property var arts: ({})          // file → cached cover path ("" = none)
    property var _artMisses: ({})
    property string _ratedFile: ""
    property bool _ratedLiked: false
    property int likesRev: 0          // bumped when any like changes: lists of favourites reload
    readonly property bool liked: currentFile !== "" && currentFile === _ratedFile && _ratedLiked
    readonly property var current: active ? window.find(t => t.id === status.songid) || null : null
    readonly property string currentFile: current ? current.file : ""
    readonly property var played: window.filter(t => t.pos < status.song)
    readonly property var upNext: window.filter(t => t.pos > status.song)
    readonly property int remaining: Math.max(0, status.length - status.song - 1)

    // ── one-at-a-time runner: [{ args, cb }] ──
    property var _jobs: []
    property var _inFlight: null
    function call(args, cb, mutation) {
        const job = { args: args, cb: cb || null, mutation: !!mutation }
        const firstRead = mutation ? _jobs.findIndex(queued => !queued.mutation) : -1
        _jobs = firstRead < 0 ? _jobs.concat([job]) : _jobs.slice(0, firstRead).concat([job], _jobs.slice(firstRead))
        _pump()
    }
    function _pump() {
        if (_inFlight || runner.running || !_jobs.length) return
        const job = _jobs[0]
        _jobs = _jobs.slice(1)
        if (job.mutation && !active) {
            actionFailed(qsTr("MPD is no longer the active player."))
            Qt.callLater(root._pump)
            return
        }
        _inFlight = job
        runner.command = ["python3", "-I", Quickshell.shellDir + "/tools/mpd.py"].concat(job.args.map(String))
        runner.running = true
    }
    Process {
        id: runner
        stdout: StdioCollector { id: out }
        stderr: StdioCollector { id: err }
        onExited: code => {
            const job = root._inFlight
            try {
                if (!job) return
                if (code === 0) {
                    const data = JSON.parse(out.text)
                    root.reachable = true
                    root.lastError = ""
                    if (job.cb) job.cb(data)
                } else {
                    root.lastError = err.text.trim()
                    if (code === 2) root.reachable = false
                    if (job.mutation) root.actionFailed(root.lastError || qsTr("MPD could not complete the action."))
                }
            } catch (e) {
                root.lastError = qsTr("Could not process the MPD response.")
                console.warn("MPD response failed for " + job.args[0] + ": " + e)
                if (job.mutation) root.actionFailed(root.lastError)
            } finally {
                root._inFlight = null
                Qt.callLater(root._pump)
            }
        }
    }

    // ── refresh ──
    function refreshCurrent() {
        if (!metaActive) return
        if (active) { refresh(); return }
        call(["status"], st => {
            root.status = st
            if (st.song < 0) { root._meta = null; return }
            call(["queue", st.song, 1], q => {
                if (root.active || !root.metaActive) return      // what is shown changed meanwhile
                root.status = q.status
                const t = q.tracks.find(x => x.id === q.status.songid) || q.tracks[0] || null
                root._meta = t
                if (t && t.file) root._fetchArts([t.file])
            })
        })
    }
    function refresh() {
        if (!active) return
        call(["status"], st => {
            root.status = st
            const start = Math.max(0, st.song - 5)
            call(["queue", start, 46], q => {
                root.status = q.status; root.windowStart = q.start; root.window = q.tracks
                root._syncLiked(); root._fetchArts(q.tracks.map(t => t.file))
            })
        })
    }
    function refreshPlaylists() { if (active) call(["playlists"], p => { root.playlists = p; root._fetchArts(p.map(x => x.first).filter(f => f)) }) }
    function _setRating(r) {
        if (r.file !== currentFile) return
        _ratedFile = r.file
        _ratedLiked = r.liked
    }
    function _syncLiked() { if (currentFile) call(["liked", currentFile], _setRating) }
    function _fetchArts(files) {
        const now = Date.now()
        const want = [...new Set(files)].filter(f => f && !root.arts[f] && !(root._artMisses[f] > now)).slice(0, 60)
        if (!want.length) return
        call(["arts"].concat(want), results => {
            const ready = Object.assign({}, root.arts), missed = Object.assign({}, root._artMisses)
            for (const file in results) {
                if (results[file]) { ready[file] = results[file]; delete missed[file] }
                else missed[file] = Date.now() + 3600000
            }
            root.arts = ready; root._artMisses = missed
        })
    }
    // public: Inkwell asks for the covers of what is on its wheel
    function fetchArts(files) { _fetchArts(files || []) }
    function artUrl(file) { const p = arts[file]; return p ? "file://" + p : "" }

    // ── reads with callbacks ──
    function playlist(name, cb) { call(["playlist", name], cb) }
    function artist(name, cb) { call(["artist", name], cb) }
    function album(album, artist, cb) { call(["album", album, artist || ""], r => { root._fetchArts(r.slice(0, 1).map(t => t.file)); cb(r) }) }
    // Inkwell's Songs and Favourites: { total, offset, items:[{file,title,artist,album,duration}] } / [{…}] for favs
    function songs(offset, limit, query, cb) { call(["songs", offset === undefined ? 0 : offset, limit === undefined ? 50 : limit, query || ""], cb) }
    function favs(cb) { call(["favs"], cb) }

    // ── actions ──
    function playId(id) { if (id >= 0) call(["playid", id], null, true) }
    function playFile(file) {
        const inQueue = window.find(t => t.file === file)
        if (inQueue) playId(inQueue.id); else if (file) call(["playfile", file], null, true)
    }
    function queueNext(file) { if (file) call(["addnext", file], null, true) }
    function moveNext(id) { if (id >= 0) call(["movenext", id], null, true) }
    function remove(id) { if (id >= 0) call(["remove", id], null, true) }
    function move(from, target, version, current) {
        if (from !== target && from >= 0 && target >= 0 && version >= 0)
            call(["move", from, target, version, current], null, true)
    }
    function loadPlay(name) { call(["loadplay", name], null, true) }
    function replaceWith(files, start) { if (files.length) call(["replace", start || 0].concat(files), null, true) }
    function addTo(name, file, done) {
        if (name && file) call(["addto", name, file], () => { root.refreshPlaylists(); done() }, true)
    }
    function toggleLike() {
        const file = currentFile
        if (file) call(["like", file, liked ? "off" : "on"], r => { root._setRating(r); root.likesRev++ }, true)
    }

    // ── change events: `mpd.py idle` returns when MPD changes, then the loop re-arms ──
    Process {
        id: idle
        command: ["python3", "-I", Quickshell.shellDir + "/tools/mpd.py", "idle"]
        stdout: StdioCollector { id: idleOut }
        onExited: code => {
            if (!root.metaActive) return
            if (code !== 0) { root.reachable = false; retry.restart(); return }
            let ch = []
            try { ch = JSON.parse(idleOut.text).changed || [] } catch (e) {}
            if (ch.indexOf("player") >= 0 || ch.indexOf("playlist") >= 0 || ch.indexOf("options") >= 0 || ch.indexOf("database") >= 0) {
                if (root.active) root.refresh(); else root.refreshCurrent()
            }
            if (root.active && ch.indexOf("stored_playlist") >= 0) root.refreshPlaylists()
            if (root.active && ch.indexOf("sticker") >= 0) { root._syncLiked(); root.likesRev++ }
            if (root.active && ch.indexOf("database") >= 0) prefetchWait.restart()
            Qt.callLater(() => { if (root.metaActive && !idle.running) idle.running = true })
        }
    }
    // new music gets its cover art on its own (R-5): a minute after MPD's database changes, at most every 10 min, at
    // idle priority, only while something shows the library. Same lookups as tools/art-prefetch.py by hand.
    property double _prefetchAt: 0
    Timer {
        id: prefetchWait; interval: 60000
        onTriggered: {
            if (!root.active || !MprisService.online || prefetch.running || Date.now() - root._prefetchAt < 600000) return
            root._prefetchAt = Date.now(); prefetch.running = true
        }
    }
    Process {
        id: prefetch
        command: ["nice", "-n", "19", "python3", "-I", Quickshell.shellDir + "/tools/art-prefetch.py"]
        onExited: code => { if (code === 0) root._fetchArts(root.window.map(t => t.file)) }
    }
    Timer { interval: 3600000; repeat: true; running: root.active; onTriggered: root._fetchArts(root.window.map(t => t.file)) }
    Timer { id: retry; interval: 5000; onTriggered: if (root.metaActive) { if (root.active) root.refresh(); else root.refreshCurrent(); idle.running = true } }
    readonly property var _liveCurrent: root.active ? root.current : (root.metaActive ? root._meta : null)
    readonly property string _liveFile: root._liveCurrent ? String(root._liveCurrent.file || "") : ""
    readonly property string _currentHint: root.metaActive ? root.artUrl(root._liveFile) : ""
    readonly property bool _currentNoArt: root.metaActive && root._liveFile !== "" && (root._liveFile in root._artMisses) && !root.arts[root._liveFile]
    readonly property var _currentMeta: root.metaActive ? root._liveCurrent : null
    on_CurrentHintChanged: MprisService.localArtHint = root._currentHint
    on_CurrentNoArtChanged: MprisService.localArtMissing = root._currentNoArt
    on_CurrentMetaChanged: MprisService.localMeta = root._currentMeta
    Component.onDestruction: {
        MprisService.localArtHint = ""
        MprisService.localArtMissing = false
        MprisService.localMeta = null
    }
    onMetaActiveChanged: {
        if (metaActive) {
            if (!active) refreshCurrent()
            if (!idle.running) idle.running = true
        } else {
            _meta = null
            idle.running = false
            retry.stop()
        }
    }
    onActiveChanged: {
        if (active) {
            refresh(); refreshPlaylists()
            if (!idle.running) idle.running = true
        } else if (metaActive) {
            // the queue is no longer followed: go on from the song it was at, not from the one before it opened
            _meta = window.find(t => t.id === status.songid) || null
            refreshCurrent()
        }
    }
}
