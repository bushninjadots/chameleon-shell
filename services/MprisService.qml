pragma Singleton
import QtQuick
import QtQml
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris

Singleton {
    id: media
    property int users: 0
    property string selectedPlayer: ""
    readonly property var players: Mpris.players.values
    readonly property var activePlayer: players.find(player => player.dbusName === selectedPlayer)
        || players.find(player => player.isPlaying) || players[0] || null
    readonly property bool hasPlayer: activePlayer !== null
    readonly property bool playing: Boolean(activePlayer?.isPlaying)
    // An untagged file: mpd-mpris sends its filename as the title and "unknown artist", and keeps the previous song's
    // album, album artist and artwork. Show a cleaned filename and drop the stale fields instead of the last album's.
    readonly property string _rawTitle: activePlayer?.trackTitle || ""
    readonly property bool untagged: /\.(flac|mp3|ogg|oga|opus|m4a|aac|wav|wma|ape|wv|alac|aiff?)$/i.test(_rawTitle)
    readonly property string title: untagged ? cleanFileTitle(_rawTitle) : (_rawTitle || (hasPlayer ? "Unknown track" : "Nothing playing"))
    readonly property string artist: /^unknown artist$/i.test(activePlayer?.trackArtist || "") ? "" : (activePlayer?.trackArtist || "")
    readonly property string album: untagged ? "" : (activePlayer?.trackAlbum || "")
    readonly property url artUrl: untagged ? "" : art(activePlayer?.trackArtUrl)
    // "01 - The_Link.flac" → "The Link"; "01-02 Backbone.FLAC.1099 kbps.flac" → "Backbone"
    function cleanFileTitle(name) {
        let s = String(name || "").replace(/\.[a-z0-9]{2,5}$/i, "").replace(/\.(flac|mp3)\.\d+ kbps$/i, "")
        s = s.replace(/^\s*\d{1,3}(?:[-.]\d{1,3})?(?:\s*[-._)]\s*|\s+)(?=\S)/, "").replace(/\s*\[[\w-]{6,}\]$/, "").replace(/_/g, " ").trim()
        return s || String(name || "")
    }
    readonly property real position: activePlayer?.positionSupported ? Math.max(0, activePlayer.position) : 0
    readonly property real length: activePlayer?.lengthSupported ? Math.max(0, activePlayer.length) : 0
    readonly property real progress: length > 0 ? Math.min(1, position / length) : 0
    readonly property bool canSeek: Boolean(activePlayer?.canSeek && activePlayer?.positionSupported)
    readonly property bool shuffle: Boolean(activePlayer?.shuffle)
    readonly property int loopStatus: activePlayer?.loopState ?? MprisLoopState.None

    onPlayersChanged: if (selectedPlayer && !players.some(player => player.dbusName === selectedPlayer)) selectedPlayer = ""

    function artworkUrl(value) {
        const source = String(value || "").trim()
        return /^(?:file:\/\/(?:localhost)?\/[^?#]+|https?:\/\/[^/?#\s]+(?:[/?#].*)?)$/i.test(source) ? source : ""
    }

    // Artwork guard: a player can advertise an art file it never wrote (mpd-mpris does), and every Image bound to it
    // then logs "Cannot open". Each advertised file: URL is checked once with a quiet FileView; art() hands an Image
    // the URL only when the file exists (web URLs pass through), so missing art shows the no-art state silently.
    property var artOk: ({})
    function setArt(u, ok) { const m = Object.assign({}, artOk); m[u] = ok; artOk = m }
    function art(raw) { const u = artworkUrl(raw); return u.indexOf("file:") === 0 ? (artOk[u] === true ? u : "") : u }
    Instantiator {
        model: { const s = []; for (const p of media.players) { const u = media.artworkUrl(p?.trackArtUrl); if (u.indexOf("file:") === 0 && s.indexOf(u) < 0) s.push(u) } return s }
        delegate: FileView {
            required property string modelData
            path: decodeURIComponent(modelData.replace(/^file:\/\/(?:localhost)?/, ""))
            printErrors: false
            onLoaded: media.setArt(modelData, true)
            onLoadFailed: media.setArt(modelData, false)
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
        running: media.users > 0 && media.playing && media.activePlayer.positionSupported
        repeat: true
        onTriggered: media.activePlayer?.positionChanged()
    }
}
