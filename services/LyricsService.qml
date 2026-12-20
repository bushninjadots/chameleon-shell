pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "media/LyricsParse.js" as LP

// LyricsService — time-synced lyrics for the active player (MprisService) from LRCLIB (tools/lyrics-fetch.py, cached
// on disk). Works only while someone shows lyrics (`users`: the Media popup, the player pill's lyric line): it fetches
// on a track change and reads the position 4x a second while playing. Unsynced lyrics come through as `plain`.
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
    property int index: -1
    property string _loadedKey: ""
    readonly property string current: index >= 0 && index < synced.length ? synced[index].text : ""

    onKeyChanged: { _loadedKey = ""; synced = []; plain = []; none = false; index = -1; if (wanted) debounce.restart() }
    onWantedChanged: if (wanted) { tick(); if (key !== _loadedKey) debounce.restart() } else debounce.stop()

    function tick() {
        if (!root.player || !root.synced.length) return
        root.index = LP.lineAt(root.synced, Number(root.player.position) || 0)
    }

    Timer {
        id: debounce
        interval: 400
        onTriggered: {
            if (!root.wanted || !root.player || !MprisService.hasPlayer || fetch.running) { if (fetch.running) restart(); return }
            if (!MprisService.online) { root.none = true; return }   // Activity privacy › online music lookups off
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
                try { payload = JSON.parse(text) } catch (e) { return }
                if (!payload || payload.error) return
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
    Timer {
        interval: 250
        repeat: true
        running: root.wanted && MprisService.playing && root.synced.length > 0
        onTriggered: root.tick()
    }
}
