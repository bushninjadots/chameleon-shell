import QtQuick
import Quickshell
import Quickshell.Io
import "Playhead.js" as P

// PositionProbe — keeps the song's clock right (Playhead.js): asks the player itself where it is, soon after anything
// changed and now and then while it plays, only while `wanted`. MPD is asked directly (tools/mpd.py position): its MPRIS
// bridge counts in whole seconds of its own. Other players answer over D-Bus (tools/player-position.py).
Item {
    id: probe
    required property var player
    property bool wanted: false
    property bool mpd: false
    readonly property int every: 20000
    property var fix: null
    readonly property bool perf: Quickshell.env("CHAMELEON_PERF") === "1"
    property bool _mpdLost: false               // MPD did not answer: its bridge has to do
    readonly property bool playing: Boolean(player?.isPlaying)
    readonly property bool on: wanted && Boolean(player?.positionSupported) && !/["\s]/.test(player?.dbusName || "")

    function _rate() { return Number(probe.player?.rate) || 1 }
    function now(counted) { return P.corrected(probe.fix, counted, Date.now(), probe._rate(), probe.playing) }

    function soon(ms) { if (probe.on) { next.interval = ms; next.restart() } }
    onPlayerChanged: { fix = null; _mpdLost = false; soon(150) }
    onOnChanged: if (on) soon(50); else next.stop()
    onPlayingChanged: soon(350)
    Connections {
        target: probe.player
        ignoreUnknownSignals: true
        function onPostTrackChanged() { probe.fix = null; probe.soon(350) }
        // also said once a second by MprisService: only a new count (a seek, a pause, a new song) is worth asking about
        function onPositionChanged() {
            if (!probe.on || !probe.player) return
            if (probe.fix && P.holds(probe.fix, probe.player.position, Date.now(), probe._rate(), probe.playing)) return
            if (probe.fix) { probe.fix = null; probe.soon(350) }
        }
    }
    Timer {
        id: next
        onTriggered: {
            if (!probe.on) return
            if (ask.running) { probe.soon(200); return }
            ask.from = probe.player.dbusName
            ask.song = probe.player.uniqueId
            ask.wasPlaying = probe.playing
            ask.direct = probe.mpd && !probe._mpdLost
            ask.startedAt = probe.perf ? Date.now() : 0
            ask.command = ["python3", "-I"].concat(ask.direct ? [Quickshell.shellDir + "/tools/mpd.py", "position"]
                : [Quickshell.shellDir + "/tools/player-position.py", ask.from, probe.playing ? "playing" : "paused"])
            ask.running = true
        }
    }
    Process {
        id: ask
        property string from: ""
        property int song: -1
        property bool wasPlaying: false
        property bool direct: false
        property double startedAt: 0
        stdout: StdioCollector { id: said }
        onExited: code => {
            if (probe.perf && ask.startedAt > 0)
                console.log("[perf] position-probe", ask.direct ? "mpd" : ask.from, "code=" + code, (Date.now() - ask.startedAt) + "ms")
            if (!probe.on || !probe.player) return
            let r = null
            try { r = JSON.parse(said.text) } catch (e) { r = null }
            if (ask.direct && (code !== 0 || !r)) { probe._mpdLost = true; probe.soon(50); return }
            // something changed while it was being asked
            if (probe.player.dbusName !== ask.from || probe.player.uniqueId !== ask.song || probe.playing !== ask.wasPlaying) { probe.soon(200); return }
            const good = code === 0 && r && Number.isFinite(r.pos) && Number.isFinite(r.at)
            if (good) probe.fix = P.measure(r, probe.player.position, Date.now(), probe._rate(), probe.playing)
            if (probe.playing) probe.soon(good ? P.nextAsk(probe.every, probe.now(probe.player.position), probe.player.lengthSupported ? probe.player.length : 0, probe._rate()) : probe.every)
        }
    }
}
