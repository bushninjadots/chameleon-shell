import QtQuick
import Quickshell.Hyprland
import qs.services
import "../../services/notes/NotesLogic.js" as N

// NotesTrack — the window the notes belong to: the one focused when they opened (Hypr's window feed, held only while `open` or
// `lingering`). It follows that window's moves and resizes; once the window is lost (closed, hidden, off this screen, its
// workspace switched away, a drop-down toggled off: NotesLogic.sideTargetRect; missing from one snapshot only is a feed gap,
// not a loss) winRect is null until it shows again. targetWin is what new notes are tagged with, kept when the window is lost.
// targetRectOverride is the test hook: {x,y,w,h} in the layer's coordinates, or null (no window); undefined = follow Hyprland.
Item {
    id: frame
    required property var screenRect              // {x, y, w, h, top}: the free area, in the layer's coordinates
    property bool open: false
    property bool lingering: false                // closed, but its last ink is still moving
    property var targetRectOverride: undefined
    property real originX: 0                      // the monitor's origin in Hyprland's layout px
    property real originY: 0
    property int monitorId: -1                    // the screen's Hyprland monitor id; -1 = any
    property string trackedAddr: ""
    property var liveRect: null
    property var trackedWin: null                 // {address, class, title} of the window tracked at open
    property var targetWinOverride: undefined     // test hook
    readonly property var targetWin: targetWinOverride !== undefined ? targetWinOverride : trackedWin
    readonly property var tag: N.cleanSrc(targetWin)
    property int _misses: 0                       // snapshots in a row without the tracked window (one gap is ignored)
    property var monitorFeed: undefined           // test hook: [{ id, specialWorkspace }]; undefined = Quickshell.Hyprland's
    property bool hyprReady: false                // a snapshot came, or 400 ms passed without one
    property bool snapshotSeen: false             // the first snapshot picks the window, even after the fallback
    property string todayKey: TimeService.dayKey(new Date())
    readonly property bool live: targetRectOverride === undefined
    readonly property bool ready: !live || hyprReady
    readonly property var winRect: live ? liveRect : targetRectOverride
    readonly property bool feedOn: live && (open || lingering)
    visible: false

    function sync() {   // a fresh Hypr snapshot: pick the focused window once, then follow it by address
        const act = Hypr.activeWindow
        if (trackedAddr === "" && !snapshotSeen && act && act.address && (monitorId < 0 || act.monitor === monitorId)) trackedAddr = act.address
        if (trackedAddr !== "") {
            const c = (Hypr.clients || []).find(x => x.address === trackedAddr) || (act && act.address === trackedAddr ? act : null)
            _misses = c ? 0 : _misses + 1
            if (c) holdWin(c)
            // lost (closed, hidden, elsewhere): null, so the panel goes to the screen's right edge; a window missing from
            // one snapshot only (a gap in the feed) keeps its place, gone from two in a row it is lost
            if (c || _misses >= 2)
                liveRect = N.sideTargetRect(c, { originX: originX, originY: originY, screen: screenRect, monitorId: monitorId,
                                                 active: act, activeWs: Hypr.activeWorkspace, monitors: monitorList() })
        } else liveRect = null                     // no window at all: not where the last one was
        snapshotSeen = true
        hyprReady = true
    }
    // the tracked window as a tag source; a new object only when its address, class or title changed (the lists rebuild on it)
    function holdWin(c) {
        const w = trackedWin
        if (w && w.address === c.address && w.class === (c.class || c.initialClass || "") && w.title === (c.title || "")) return
        trackedWin = { address: c.address, class: c.class || c.initialClass || "", title: c.title || "" }
    }
    // which special workspace each monitor shows (drop-downs): Quickshell.Hyprland's monitors over the socket, refreshed
    // only while this frame follows Hyprland (open, on activespecial); monitors not yet read are left out ([] = focus rule)
    function monitorList() {
        if (monitorFeed !== undefined) return monitorFeed
        return Hyprland.monitors.values.filter(m => m.lastIpcObject && m.lastIpcObject.specialWorkspace)
            .map(m => ({ id: m.id, specialWorkspace: m.lastIpcObject.specialWorkspace }))
    }
    function retarget() {   // reopened while it withdraws: pick the window focused now, not the old one
        trackedAddr = ""
        trackedWin = null
        _misses = 0
        snapshotSeen = false
        hyprReady = false
        Hypr.refreshWindows()
    }

    onFeedOnChanged: {
        holdFeed(feedOn)
        if (feedOn && monitorFeed === undefined) Hyprland.refreshMonitors()
    }
    property bool _held: false
    function holdFeed(on) {
        if (on && !_held) { Hypr.windowUsers++; _held = true; Hypr.refreshWindows() }
        else if (!on && _held) { Hypr.windowUsers = Math.max(0, Hypr.windowUsers - 1); _held = false }
    }
    Connections {
        target: Hypr
        enabled: frame.feedOn
        function onWindowsUpdated() { frame.sync() }
        function onWindowsRetitled() { const c = (Hypr.clients || []).find(x => x.address === frame.trackedAddr); if (c) frame.holdWin(c) }
    }
    Timer { interval: 400; running: frame.feedOn && !frame.hyprReady; onTriggered: { frame.liveRect = null; frame.hyprReady = true } }   // no feed: no window
    // the tracked window missing from one snapshot: ask again soon, so a real close moves the panel without waiting for
    // an unrelated event (closewindow + activewindow arrive together and make one snapshot)
    Timer { interval: 200; running: frame.feedOn && frame._misses === 1; onTriggered: Hypr.refreshWindows() }
    Connections {   // a drop-down toggled: re-read the monitors (socket, no process) before the window snapshot lands
        target: Hyprland
        enabled: frame.feedOn && frame.monitorFeed === undefined
        function onRawEvent(e) { if (e.name.indexOf("activespecial") === 0) Hyprland.refreshMonitors() }
    }
    Timer {   // a clock for the page's date, not motion
        id: midnight
        running: frame.open
        interval: N.msToMidnight(Date.now()) + 500
        onTriggered: { frame.todayKey = TimeService.dayKey(new Date()); interval = N.msToMidnight(Date.now()) + 500 }
    }
    onOpenChanged: if (open && live) retarget()
    Component.onCompleted: if (feedOn) { holdFeed(true); if (monitorFeed === undefined) Hyprland.refreshMonitors() }
    Component.onDestruction: holdFeed(false)
}
