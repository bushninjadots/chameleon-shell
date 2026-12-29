pragma Singleton
import QtQuick
import QtQml
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import "media"

Singleton {
    id: media
    property int users: 0
    property string selectedPlayer: ""
    property string localArtHint: ""
    property bool localArtMissing: false
    property var localMeta: null
    readonly property var players: Mpris.players.values
    // which player the shell shows: the picked one, else the one that started last (it stays on it while that one is
    // paused, so pausing music doesn't hand the controls to an idle browser tab), else any that plays, else the first
    property string lastStarted: ""
    readonly property var _last: players.find(player => player.dbusName === lastStarted) || null
    readonly property var activePlayer: players.find(player => player.dbusName === selectedPlayer)
        || (_last?.isPlaying ? _last : players.find(player => player.isPlaying)) || _last || players[0] || null
    Instantiator {
        model: Mpris.players
        delegate: QtObject {
            required property var modelData
            readonly property bool on: modelData?.isPlaying ?? false
            onOnChanged: if (on) media._started(modelData.dbusName)
            Component.onCompleted: if (on && !media.lastStarted) media._started(modelData.dbusName)
        }
    }
    // a hand-picked player that is not playing gives way when another one starts
    function _started(name) {
        lastStarted = name
        const picked = players.find(player => player.dbusName === selectedPlayer)
        if (picked && !picked.isPlaying && picked.dbusName !== name) selectedPlayer = ""
    }
    // show the next player in the list
    function cyclePlayer() {
        if (players.length < 2) return
        select(players[(players.indexOf(activePlayer) + 1) % players.length])
    }
    readonly property bool hasPlayer: activePlayer !== null
    readonly property bool playing: Boolean(activePlayer?.isPlaying)
    // An untagged file: mpd-mpris sends its filename as the title and "unknown artist", and keeps the previous song's
    // album, album artist and artwork. When MpdService supplies exact tags for the active MPD track, prefer those.
    readonly property bool _useLocalMeta: hasPlayer && localMeta !== null
    readonly property string _rawTitle: _useLocalMeta ? String(localMeta.title || "") : (activePlayer?.trackTitle || "")
    readonly property bool named: _rawTitle !== ""           // the player says what it plays
    readonly property bool untagged: /\.(flac|mp3|ogg|oga|opus|m4a|aac|wav|wma|ape|wv|alac|aiff?)$/i.test(_rawTitle)
    readonly property string title: untagged ? cleanFileTitle(_rawTitle) : (_rawTitle || (hasPlayer ? "Unknown track" : "Nothing playing"))
    readonly property string artist: {
        if (_useLocalMeta) return String(localMeta.artist || "")
        return /^unknown artist$/i.test(activePlayer?.trackArtist || "") ? "" : (activePlayer?.trackArtist || "")
    }
    // the one artist to look up: the first entry of the player's list (names may hold a comma: "Tyler, The Creator"),
    // without a "feat." tail
    readonly property string primaryArtist: {
        const list = _useLocalMeta ? null : activePlayer?.metadata?.["xesam:artist"]
        const first = list && typeof list !== "string" && list.length ? String(list[0]) : artist
        return artist ? first.split(/\s*;\s*|\s+(?:feat|ft)\.?\s+/i)[0].trim() : ""
    }
    readonly property string album: _useLocalMeta ? String(localMeta.album || "") : (untagged ? "" : (activePlayer?.trackAlbum || ""))
    readonly property string _mprisArt: (untagged || localArtMissing) ? "" : art(activePlayer?.trackArtUrl)
    // SYS.CFG › SYSTEM › LOCK & PRIVACY › Activity privacy: off = nothing about what plays leaves the machine
    readonly property bool online: (ShellState.layout || {}).mediaOnline !== false
    // browsers give their own art; a lookup would send the titles of whatever plays in a tab
    readonly property bool browser: /firefox|chrom|brave|zen|edge|vivaldi|opera|librewolf|floorp|epiphany|qutebrowser/i
        .test([activePlayer?.identity, activePlayer?.desktopEntry, activePlayer?.dbusName].join(" "))
    // never looked up: untagged files (the "title" is a local file name) and browser players
    readonly property string _coverArt: (!hasPlayer || localArtHint || _mprisArt || !artist || untagged || browser || !online)
        ? "" : CoverService.url(artist, album, named ? title : "")
    readonly property url artUrl: localArtHint || _mprisArt || _coverArt
    // "01 - The_Link.flac" → "The Link"; "01-02 Backbone.FLAC.1099 kbps.flac" → "Backbone"
    function cleanFileTitle(name) {
        let s = String(name || "").replace(/\.[a-z0-9]{2,5}$/i, "").replace(/\.(flac|mp3)\.\d+ kbps$/i, "")
        s = s.replace(/^\s*\d{1,3}(?:[-.]\d{1,3})?(?:\s*[-._)]\s*|\s+)(?=\S)/, "").replace(/\s*\[[\w-]{6,}\]$/, "").replace(/_/g, " ").trim()
        return s || String(name || "")
    }
    property bool exact: false               // LyricsService: words need the right time even while nothing shows a clock
    readonly property bool mpd: /mpd/i.test([activePlayer?.dbusName, activePlayer?.identity].join(" "))
    readonly property real position: activePlayer?.positionSupported ? probe.now(activePlayer.position) : 0
    // the position this very moment: the property above only moves when the player says something, or once a second
    function now() { return activePlayer?.positionSupported ? probe.now(activePlayer.position) : 0 }
    PositionProbe { id: probe; player: media.activePlayer; wanted: media.users > 0 || media.exact; mpd: media.mpd }
    readonly property real length: activePlayer?.lengthSupported ? _known(activePlayer.length) : 0
    function _known(seconds) { return seconds > 0 && seconds < 604800 ? seconds : 0 }      // some players give a stream the largest number there is
    readonly property real progress: length > 0 ? Math.min(1, position / length) : 0
    readonly property bool canSeek: Boolean(activePlayer?.canSeek && activePlayer?.positionSupported)
    readonly property bool canNext: Boolean(activePlayer?.canGoNext)
    readonly property bool canPrevious: Boolean(activePlayer?.canGoPrevious)
    readonly property bool canToggle: Boolean(activePlayer?.canTogglePlaying)
    readonly property bool canShuffle: Boolean(activePlayer?.canControl && activePlayer?.shuffleSupported)
    readonly property bool canLoop: Boolean(activePlayer?.canControl && activePlayer?.loopSupported)
    readonly property bool live: hasPlayer && !(length > 0)   // a stream: no length, so no time left
    readonly property bool ownArt: _mprisArt !== ""           // the player itself sent a cover
    readonly property bool shuffle: Boolean(activePlayer?.shuffle)
    readonly property int loopStatus: activePlayer?.loopState ?? MprisLoopState.None

    onPlayersChanged: if (selectedPlayer && !players.some(player => player.dbusName === selectedPlayer)) selectedPlayer = ""

    function artworkUrl(value) {
        const source = String(value || "").trim()
        // local files, or https while online lookups are on (plain http would fetch in the clear for any player)
        if (/^file:\/\/(?:localhost)?\/[^?#]+$/i.test(source)) return source
        return online && /^https:\/\/[^/?#\s]+(?:[/?#].*)?$/i.test(source) ? source : ""
    }

    // Lightweight non-reading file check (`test -s`) replaces loading entire images through FileView.
    // Retries once after 180 ms in case mpd-mpris emits the trackUrl before finishing the file write.
    property var artOk: ({})
    property var _probeQueue: []
    property var _probed: ({})
    property var _retried: ({})
    function forgetArt(raw) {
        const u = artworkUrl(raw)
        if (!u || u.indexOf("file:") !== 0) return
        if (!(u in _probed) && !(u in artOk) && !(u in _retried)) return
        const p = Object.assign({}, _probed); delete p[u]; _probed = p
        const ok = Object.assign({}, artOk); delete ok[u]; artOk = ok
        const r = Object.assign({}, _retried); delete r[u]; _retried = r
    }
    Connections {
        target: media.activePlayer
        ignoreUnknownSignals: true
        function onPostTrackChanged() { media.forgetArt(media.activePlayer?.trackArtUrl) }
    }
    function setArt(u, ok) { const m = Object.assign({}, artOk); m[u] = ok; artOk = m }
    function art(raw) {
        const u = artworkUrl(raw)
        if (u.indexOf("file:") !== 0) return u
        if (artOk[u] === true) return u
        if (!_probed[u]) Qt.callLater(_queueProbe, u)
        return ""
    }
    function _queueProbe(u) {
        if (_probed[u]) return
        if (Object.keys(_probed).length >= 64) { _probed = ({}); artOk = ({}); _retried = ({}) }   // bounded: a player rotating art URLs can't grow these forever
        const p = Object.assign({}, _probed); p[u] = true; _probed = p
        _probeQueue = _probeQueue.concat([u])
        _pumpProbe()
    }
    function _pumpProbe() {
        if (probeProc.running || !_probeQueue.length) return
        const u = _probeQueue[0]; _probeQueue = _probeQueue.slice(1)
        const fsPath = decodeURIComponent(u.replace(/^file:\/\/(?:localhost)?/, ""))
        probeProc.targetUrl = u
        probeProc.command = ["test", "-s", fsPath]
        probeProc.running = true
    }
    Process {
        id: probeProc
        property string targetUrl: ""
        onExited: code => {
            const u = probeProc.targetUrl
            if (code === 0) {
                media.setArt(u, true)
            } else {
                const tries = media._retried[u] || 0
                if (tries < 2) {
                    const r = Object.assign({}, media._retried); r[u] = tries + 1; media._retried = r
                    retryArtTimer.interval = tries === 0 ? 180 : 500
                    retryArtTimer.retryUrl = u
                    retryArtTimer.restart()
                } else {
                    media.setArt(u, false)
                }
            }
            Qt.callLater(media._pumpProbe)
        }
    }
    Timer {
        id: retryArtTimer
        property string retryUrl: ""
        interval: 180
        onTriggered: {
            if (!retryUrl) return
            const u = retryUrl; retryUrl = ""
            media._probeQueue = media._probeQueue.concat([u])
            media._pumpProbe()
        }
    }

    function select(player) { selectedPlayer = player?.dbusName || "" }
    function togglePlay() { if (activePlayer?.canTogglePlaying) activePlayer.togglePlaying() }
    function next() { if (activePlayer?.canGoNext) activePlayer.next() }
    function previous() { if (activePlayer?.canGoPrevious) activePlayer.previous() }
    function seek(seconds) {
        if (!canSeek || !Number.isFinite(seconds)) return
        if (length > 0) seekTo(position + seconds)
        else activePlayer.seek(seconds)
    }
    function seekTo(seconds) {
        if (canSeek && length > 0 && Number.isFinite(seconds))
            activePlayer.position = Math.max(0, Math.min(length, seconds))
    }
    function toggleShuffle() {
        if (activePlayer?.canControl && activePlayer?.shuffleSupported) activePlayer.shuffle = !shuffle
    }
    function cycleLoop() {
        if (!activePlayer?.canControl || !activePlayer?.loopSupported) return
        const next = loopStatus === MprisLoopState.None ? MprisLoopState.Playlist
            : loopStatus === MprisLoopState.Playlist ? MprisLoopState.Track : MprisLoopState.None
        activePlayer.loopState = next
    }

    Timer {
        interval: 1000
        running: media.users > 0 && media.playing && media.activePlayer?.positionSupported === true
        repeat: true
        onTriggered: media.activePlayer?.positionChanged()
    }
}
