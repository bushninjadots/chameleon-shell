pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "week/WeekRules.js" as Rules

// WeekService — how long you played and listened, day by day, for the Your week and Your songs widgets. It counts only while
// one of them is on a display, into one file on this computer ($XDG_STATE_HOME/chameleon/week.json); nothing is sent anywhere. A game
// counts while it runs (GameLibrary, however it was started), music while a player plays a song with an artist. Browsers
// are left out unless the widget asks for them: a video there looks like a song. No timer runs while nothing counts.
Singleton {
    id: root
    // the widgets that read this history: the everyday ones and the ones of the coding profile, on every display
    readonly property var widgets: {
        const out = [], hud = ShellState.hud || {}
        for (const map of [hud.desktopWidgets, hud.codingWidgets]) for (const list of Object.values(map || {})) if (Array.isArray(list)) out.push(...list.filter(w => w && (w.type === "week" || w.type === "songs")))
        return out
    }
    readonly property bool on: ShellState.allDomainsReady && widgets.length > 0
    readonly property bool browsers: widgets.some(w => w.browsers === "count")
    property var days: ({})
    property bool loaded: false
    property string error: ""
    readonly property string dir: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/chameleon"

    // ── what counts now ──
    readonly property string gameId: on ? GameLibrary.runId : ""
    readonly property string artist: on && MprisService.playing && (browsers || !MprisService.browser) ? MprisService.primaryArtist : ""
    readonly property string song: artist !== "" && MprisService.title !== "Unknown track" ? MprisService.title : ""
    readonly property bool counting: loaded && (gameId !== "" || artist !== "")
    property var held: ({ game: "", artist: "", song: "", album: "", length: 0, at: 0 })      // what has been counting, and since when
    property var turn: null                      // how much of the song was heard so far
    onGameIdChanged: Qt.callLater(note)
    onArtistChanged: Qt.callLater(note)
    onSongChanged: Qt.callLater(note)
    onLoadedChanged: Qt.callLater(note)
    function note() {
        const now = Date.now(), secs = Math.max(0, Math.min(45, (now - held.at) / 1000)), key = Rules.key(new Date(now))      // capped: the computer may have slept
        if (loaded && secs > 0 && (held.game || held.artist)) {
            let d = days
            if (held.game) d = Rules.addGame(d, key, held.game, GameLibrary.byId(held.game)?.name ?? "", secs)
            if (held.artist) d = Rules.addMusic(d, key, held.artist, held.artist === artist ? String(MprisService.artUrl) : "", secs)
            if (held.artist && held.song) {
                const p = Rules.playing(turn, held.song + "\n" + held.artist, secs, held.length)
                turn = p.turn
                d = Rules.addSong(d, key, held.song, held.artist, secs, held.album, p.plays)
            }
            days = d; dirty = true
        }
        held = { game: gameId, artist: artist, song: song, album: song ? MprisService.album : "", length: song ? MprisService.length : 0, at: now }
        if (dirty && (!counting || now - wrote > 60000)) save()
    }
    Timer { interval: 20000; repeat: true; running: root.counting; onTriggered: root.note() }

    // ── the file ──
    property bool dirty: false
    property double wrote: 0
    function save() {
        if (!loaded || error) return
        dirty = false; wrote = Date.now()
        store.setText(JSON.stringify({ version: 1, days: Rules.prune(days, new Date()) }) + "\n")
    }
    onOnChanged: if (on) Quickshell.execDetached(["mkdir", "-p", dir])
    FileView {
        id: store
        path: root.on || root.loaded ? root.dir + "/week.json" : ""
        printErrors: false
        atomicWrites: true
        onLoaded: {
            if (root.loaded) return
            const d = Rules.parse(text())
            if (d === null) { root.error = qsTr("The history can't be read."); console.warn("chameleon: week.json is not a history:", path) }
            else root.days = d
            root.loaded = true
        }
        // no file yet is an empty history; one that cannot be read is never written over
        onLoadFailed: e => {
            if (root.loaded || !root.on) return
            if (e !== FileViewError.FileNotFound) root.error = qsTr("The history can't be read.")
            root.loaded = true
        }
        onSaveFailed: e => { root.dirty = true; console.warn("chameleon: week.json was not saved:", FileViewError.toString(e)) }
    }
    Component.onDestruction: { note(); if (dirty) { store.blockWrites = true; save() } }
}
