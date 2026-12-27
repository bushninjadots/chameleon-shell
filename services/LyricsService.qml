pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "media/LyricsParse.js" as LP

// LyricsService — time-synced lyrics for the active player (MprisService) from LRCLIB (tools/lyrics-fetch.py, cached
// on disk). Works only while someone shows lyrics (`users`: the Media popup, the player pill's lyric line): it fetches
// on a track change and, while the song plays, wakes up exactly when the next line is due. A line is up `lead` seconds
// before it is sung, so it can be read as it starts. Unsynced lyrics come through as `plain`.
// `nudge` moves the words of one song that run early or late, everywhere they are shown (hud.lyricNudges).
Singleton {
    id: root
    property int users: 0
    readonly property bool wanted: users > 0
    readonly property var player: MprisService.activePlayer
    readonly property string key: player ? [MprisService.artist, MprisService.title, MprisService.album, Math.round(MprisService.length)].join("\n") : ""
    property var synced: []
    property var plain: []
    property bool none: false
    property bool loading: false
    property bool failed: false             // the library could not be reached; it is asked again by itself
    property int index: -1
    property string _loadedKey: ""
    readonly property real lead: 0.2
    // the words to show on their own; they stay up through a short pause between two lines
    readonly property string current: LP.sung(synced, index, MprisService.length, 4)

    readonly property string song: player ? [MprisService.artist, MprisService.title].join(" · ") : ""
    readonly property real nudge: Number((ShellState.hud.lyricNudges || {})[song]) || 0       // seconds; + is later
    onNudgeChanged: tick()
    function setNudge(seconds) { if (song) ShellState.set("hud", "lyricNudges", LP.nudged(ShellState.hud.lyricNudges, song, seconds, 200)) }
    // where the song is in the lyrics' own time, and the way back: play from the line stamped t
    function now() { return MprisService.now() - root.nudge }
    function playFrom(t) { return Math.max(0, t + root.nudge) }

    onKeyChanged: { failed = false; _loadedKey = ""; synced = []; plain = []; none = false; index = -1; if (wanted) debounce.restart() }
    onWantedChanged: if (wanted) { tick(); if (key !== _loadedKey) debounce.restart() } else debounce.stop()

    function tick() {
        if (!root.player || !root.synced.length) return
        const at = root.now() + root.lead
        root.index = LP.lineAt(root.synced, at)
        if (!root.running) return
        due.interval = LP.dueIn(root.synced, root.index, at, root.player.rate)
        due.restart()
    }
    readonly property bool running: root.wanted && MprisService.playing && root.synced.length > 0
    onRunningChanged: if (running) tick(); else due.stop()
    Timer { id: due; onTriggered: root.tick() }
    Binding { target: MprisService; property: "exact"; value: root.wanted }

    Timer {
        id: debounce
        interval: 400
        onTriggered: {
            if (!root.wanted || !root.player || !MprisService.hasPlayer || fetch.running) { if (fetch.running) restart(); return }
            if (!MprisService.online || !MprisService.named) { root.none = true; return }   // Activity privacy › online music lookups off, or a song without a name
            fetch.forKey = root.key
            fetch.command = ["python3", "-I", Quickshell.shellDir + "/tools/lyrics-fetch.py",
                             MprisService.artist, MprisService.title, MprisService.album, String(MprisService.length || 0)]
            root.loading = true
            fetch.running = true
        }
    }
    Process {
        id: fetch
        property string forKey: ""
        stdout: StdioCollector {
            onStreamFinished: {
                if (fetch.forKey !== root.key) return
                let payload
                try { payload = JSON.parse(text) } catch (e) { root.failed = true; return }
                if (!payload || payload.error) { root.failed = true; return }
                root.failed = false
                const r = LP.parseFetch(text)
                root.synced = r.synced
                root.plain = r.plain
                root.none = r.none
                root._loadedKey = fetch.forKey
                root.tick()
            }
        }
        onExited: {
            root.loading = false
            if (root.wanted && root.key !== root._loadedKey) {
                if (fetch.forKey !== root.key) debounce.restart()
                else retry.restart()
            }
        }
    }
    Timer { id: retry; interval: 30000; onTriggered: if (root.wanted && !fetch.running && root.key !== root._loadedKey) debounce.restart() }
    Connections {
        target: MprisService
        enabled: root.wanted
        function onPositionChanged() { root.tick() }
    }
    Connections {      // switched on again while a song plays: look this one up now, not only the next
        target: MprisService
        function onOnlineChanged() { if (MprisService.online && root.key !== root._loadedKey) { root.none = false; if (root.wanted) debounce.restart() } }
    }
}
