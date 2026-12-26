pragma Singleton
import QtQuick
import Quickshell
import qs.services
import "Inkwell.js" as I

// InkwellState — what every screen's Inkwell shares: which one is open, the sleep timer, and the player that went away.
// Opening names the screen it was asked on, so only that screen's opens ("" = every screen).
Singleton {
    id: root
    readonly property var cfg: ShellState.layout.inkwell || {}
    readonly property bool enabled: root.cfg.enabled === true
    property bool pinned: false
    property string screenName: ""
    // its text is read from across the desk: a step up from the bars' sizes
    readonly property int textSub: Math.round(Theme.sizeLg * 1.08)
    readonly property int textMain: Math.round(Theme.sizeLg * 1.17)
    readonly property int textTitle: Math.round(Theme.sizeXl * 1.11)

    function openOn(name) { return root.pinned && (!root.screenName || root.screenName === String(name || "")) }
    function toggle(name) {
        const n = String(name || "")
        if (root.pinned && (!n || !root.screenName || root.screenName === n)) { root.pinned = false; return }
        root.screenName = n
        root.pinned = true
    }
    function close() { root.pinned = false }
    // opened by its shortcut while it is off in the settings: the windows live until it has closed again
    property bool lingering: false
    readonly property bool wanted: root.enabled || root.pinned || root.lingering
    onPinnedChanged: if (root.pinned) root.lingering = true; else linger.restart()
    Timer { id: linger; interval: 2800; onTriggered: root.lingering = root.pinned }

    // while Inkwell shows the volume itself, the volume pop-up stays away (Osd)
    readonly property bool showsVolume: volumeShown.running
    function volumeInInk() { volumeShown.restart() }
    Timer { id: volumeShown; interval: 1200 }

    // ── sleep timer ── minutes, or -1: the end of this song. The last seconds fade the cover (InkwellDial)
    property int sleepMode: 0
    property double sleepAt: 0
    property real sleepLeft: 0                    // seconds; 0 while off
    property string _sleepSong: ""
    readonly property bool sleeping: root.sleepMode !== 0
    readonly property real drain: root.sleeping && root.sleepLeft < 6 ? I.clamp(1 - root.sleepLeft / 6, 0, 1) : 0
    function setSleep(mode) {
        root.sleepMode = mode === -1 && !(MprisService.length > 0) ? 0 : mode
        root.sleepAt = root.sleepMode > 0 ? Date.now() + root.sleepMode * 60000 : 0
        root._sleepSong = MprisService.title
        root.sleepLeft = 0
        if (root.sleeping) root.sleepTick()
    }
    function sleepTick() {
        const left = root.sleepMode > 0 ? (root.sleepAt - Date.now()) / 1000 : MprisService.length - MprisService.position
        root.sleepLeft = Math.max(0, left)
        if (left > 0.4 && (root.sleepMode > 0 || MprisService.title === root._sleepSong)) return
        root.sleepMode = 0; root.sleepLeft = 0
        if (MprisService.playing) MprisService.togglePlay()
    }
    property bool _held: false
    onSleepingChanged: {
        if (root.sleeping === root._held) return
        root._held = root.sleeping
        MprisService.users = Math.max(0, MprisService.users + (root.sleeping ? 1 : -1))
    }
    Timer { interval: root.sleepLeft < 8 ? 100 : 1000; repeat: true; running: root.sleeping; onTriggered: root.sleepTick() }

    // ── a player that closed while it played ── remembered, so its own app can be opened again from the wheel
    property string lostName: ""
    property string lostEntry: ""
    property string _name: ""
    property string _entry: ""
    property bool _played: false
    function noteP() {
        const p = MprisService.activePlayer
        if (!p) return
        root._name = p.identity || ""; root._entry = p.desktopEntry || ""; root._played = MprisService.playing
        root.lostName = ""; root.lostEntry = ""
    }
    Connections {
        target: MprisService
        function onActivePlayerChanged() { root.noteP() }
        function onPlayingChanged() { root.noteP() }
        function onHasPlayerChanged() {
            if (MprisService.hasPlayer) { root.noteP(); return }
            if (root._played) { root.lostName = root._name || qsTr("The player"); root.lostEntry = root._entry }
            root._played = false
        }
    }
    Component.onCompleted: root.noteP()
    function reopen() {
        const e = root.lostEntry ? DesktopEntries.heuristicLookup(root.lostEntry) : null
        if (e) AppCatalog.start(e)
        root.lostName = ""
    }
    readonly property bool canReopen: root.lostEntry !== "" && !!DesktopEntries.heuristicLookup(root.lostEntry)
}
