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
    readonly property string title: activePlayer?.trackTitle || (hasPlayer ? "Unknown track" : "Nothing playing")
    readonly property string artist: activePlayer?.trackArtist || ""
    readonly property string album: activePlayer?.trackAlbum || ""
    readonly property url artUrl: art(activePlayer?.trackArtUrl)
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
    function cyclePlayer(step) {
        if (players.length < 2) return
        const index = players.indexOf(activePlayer)
        select(players[(index + (step < 0 ? -1 : 1) + players.length) % players.length])
    }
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
    function changeVolume(delta) {
        if (activePlayer?.canControl && activePlayer?.volumeSupported)
            activePlayer.volume = Math.max(0, Math.min(1, activePlayer.volume + delta))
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
    function clock(seconds) {
        const value = Math.max(0, Math.floor(seconds || 0))
        return Math.floor(value / 60) + ":" + String(value % 60).padStart(2, "0")
    }

    Timer {
        interval: 1000
        running: media.users > 0 && media.playing && media.activePlayer.positionSupported
        repeat: true
        onTriggered: media.activePlayer?.positionChanged()
    }
}
