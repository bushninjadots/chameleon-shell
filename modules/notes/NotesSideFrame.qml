pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Hyprland
import qs.services
import qs.modules.launcher
import "../../services/notes/NotesLogic.js" as N

// NotesSideFrame — what the Notes Side window draws (NotesSideWindow hosts it; offscreen checks load it bare): the panel
// placed by NotesLogic.sidePlacement beside the tracked window, the ink line that crawls down that edge, and the panel
// that unfolds sideways out of the line (reverse on close; reduced motion: no crawl, no travel, Theme.animMs gives 0).
// The window tracked is the one focused when the panel opened (Hypr's window feed, held only while this exists); it
// follows that window's moves and resizes; once the window is lost (closed, hidden, off this screen, its workspace switched
// away, a drop-down toggled off: NotesLogic.sideTargetRect; missing from one snapshot only is a feed gap, not a loss) the
// panel sits at the screen's right edge until it shows again.
// targetRectOverride is the test hook: {x,y,w,h} in this item's coordinates, or null (no window); undefined = follow Hyprland.
// The panel: opaque, hairline border, header "NOTES · SUN 13 DEC" (headerText); children go into `content` (NotesSide).
// compactH > 0 makes it the quick-capture box instead (NotesCapture): the same tracking, crawl, unfold and ink, but only
// compactH high and at the window's top edge.
// Ink grains (SideInk, `grains`): the crawling line sprays them into the panel as it opens, and the panel streams them
// back into the line as it closes; only while shown (or withdrawing) and never with reduced motion. A close keeps the
// grains already in flight: closed() waits until the last one has faded. NotesSide sheds its typing, add and tick ink here.
FocusScope {
    id: frame
    required property var screenRect              // {x, y, w, h, top}: the free area, in this item's coordinates
    property bool open: false
    property var targetRectOverride: undefined
    property real originX: 0                      // the monitor's origin in Hyprland's layout px
    property real originY: 0
    property int monitorId: -1                    // the screen's Hyprland monitor id; -1 = any
    property alias panel: sheet                   // the panel's rect (the window's input mask)
    property alias content: content
    default property alias contentData: content.data   // the notes content (NotesSide) goes into the panel
    property string trackedAddr: ""
    property var liveRect: null
    property var trackedWin: null                 // {address, class, title} of the window tracked at open, kept when it is lost (its tag stays valid); null until one is known
    property real compactH: 0                     // > 0: the quick-capture box — this high, at the window's top edge (N.capturePlacement), not the side panel
    property string headerText: ""                // the header line; "" = "NOTES · SUN 13 DEC"
    readonly property real chromeH: 12 + header.implicitHeight + 10 + 1 + 28   // header, rule and content margins: a compact panel is compactH = chromeH + its content
    property var targetWinOverride: undefined     // test hook: the window as NotesSide tags it; undefined = the tracked one
    readonly property var targetWin: targetWinOverride !== undefined ? targetWinOverride : trackedWin   // read by NotesSide (tags, order)
    property int _misses: 0                       // snapshots in a row without the tracked window (one gap is ignored)
    property var monitorFeed: undefined           // test hook: [{ id, specialWorkspace }]; undefined = Quickshell.Hyprland's
    property bool hyprReady: false                // a snapshot came, or 400 ms passed without one
    property bool snapshotSeen: false             // the first snapshot picks the window, even after the fallback
    property real crawlT: 0                       // the ink line, 0 = none, 1 = down the whole edge
    property real unfoldT: 0                      // the panel, 0 = folded into the line, 1 = open
    property string todayKey: TimeService.dayKey(new Date())
    readonly property bool live: targetRectOverride === undefined
    readonly property bool ready: !live || hyprReady
    readonly property var winRect: live ? liveRect : targetRectOverride
    readonly property var placed: compactH > 0 ? N.capturePlacement(winRect, screenRect, { w: 340, h: compactH, gap: 8 })
                                              : N.sidePlacement(winRect, screenRect, { w: 340, gap: 8, minH: 320 })
    readonly property bool growsRight: placed.side === "right"   // left / inside: the panel grows leftwards from the edge
    readonly property bool shown: open && ready
    readonly property bool feedOn: live && (open || closeAnim.running || _fading)   // follows Hyprland only while open or withdrawing: a warm, closed frame is idle
    readonly property bool inkLive: !Theme.reducedMotion && (shown || closeAnim.running || _fading)   // the close streams while it withdraws
    readonly property real edgeX: Math.round(growsRight ? placed.x : placed.x + placed.w - 2)   // the ink line's x
    property alias grains: grains
    property real _sprayY: 0                      // how far down the edge the open has sprayed
    property bool _fading: false                  // withdrawn, grains still in flight: closed() waits for them
    signal closed()                               // the close finished: the window may go
    signal dismissRequested()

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
        }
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
    function run() {
        if (open && ready) { closeAnim.stop(); _fading = false; _sprayY = crawlT * placed.h; openAnim.start() }   // not `shown`: it may not have caught up with `open` yet
        else if (!open) {
            openAnim.stop()
            closeAnim.start()
            if (unfoldT > 0)   // the panel's ink streams back into the line
                grains.stream({ x: placed.x - grains.x, y: placed.y - grains.y, w: placed.w, h: placed.h }, edgeX + 1 - grains.x, Math.round(180 * unfoldT))
        }
    }
    onCrawlTChanged: {   // opening: the nib sprays grains into the panel as it crawls down
        if (!openAnim.running || !grains.live) return
        const y = crawlT * placed.h
        if (y - _sprayY < 6) return
        grains.line(edgeX + 1 - grains.x, placed.y + _sprayY - grains.y, y - _sprayY, growsRight ? 1 : -1)
        _sprayY = y
    }
    onShownChanged: if (shown) run()   // opening waits for ready; closing starts at once
    onOpenChanged: if (!open) run(); else if (live) retarget()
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
    }
    Timer { interval: 400; running: frame.feedOn && !frame.hyprReady; onTriggered: frame.hyprReady = true }   // no feed: no window
    // the tracked window missing from one snapshot: ask again soon, so a real close moves the panel without waiting for
    // an unrelated event (closewindow + activewindow arrive together and make one snapshot)
    Timer { interval: 200; running: frame.feedOn && frame._misses === 1; onTriggered: Hypr.refreshWindows() }
    Connections {   // a drop-down toggled: re-read the monitors (socket, no process) before the window snapshot lands
        target: Hyprland
        enabled: frame.feedOn && frame.monitorFeed === undefined
        function onRawEvent(e) { if (e.name.indexOf("activespecial") === 0) Hyprland.refreshMonitors() }
    }
    Timer {   // a clock for the header's date, not motion
        id: midnight
        running: frame.open
        interval: N.msToMidnight(Date.now()) + 500
        onTriggered: { frame.todayKey = TimeService.dayKey(new Date()); interval = N.msToMidnight(Date.now()) + 500 }
    }
    Component.onCompleted: { if (feedOn) { holdFeed(true); if (monitorFeed === undefined) Hyprland.refreshMonitors() } if (open) run() }   // built closed (the warm capture): nothing to withdraw, so no close animation, no feed
    Component.onDestruction: holdFeed(false)
    Keys.onEscapePressed: frame.dismissRequested()

    SequentialAnimation {
        id: openAnim
        NumberAnimation { target: frame; property: "crawlT"; to: 1; duration: Theme.animMs(300); easing.type: Easing.OutCubic }
        NumberAnimation { target: frame; property: "unfoldT"; to: 1; duration: Theme.animMs(220); easing.type: Easing.OutCubic }
    }
    SequentialAnimation {
        id: closeAnim
        NumberAnimation { target: frame; property: "unfoldT"; to: 0; duration: Theme.animMs(160); easing.type: Easing.InCubic }
        NumberAnimation { target: frame; property: "crawlT"; to: 0; duration: Theme.animMs(180); easing.type: Easing.InCubic }
        ScriptAction { script: frame._fading = frame.grains.running }   // grains still in flight: let them fade first
        ScriptAction { script: if (!frame._fading) frame.closed() }
    }

    Item {   // the panel's rect; clips the panel only while it unfolds out of the line
        id: sheet
        x: frame.placed.x
        y: frame.placed.y
        width: frame.placed.w
        height: frame.placed.h
        clip: frame.unfoldT < 1
        visible: frame.unfoldT > 0

        Rectangle {
            id: panelBody
            width: sheet.width
            height: sheet.height
            color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 1)   // opaque: readable over anything
            border.width: 1
            border.color: Theme.hairline
            opacity: frame.unfoldT
            transform: Translate { x: Theme.reducedMotion ? 0 : Math.round((1 - frame.unfoldT) * (frame.growsRight ? -sheet.width : sheet.width)) }
            Accessible.role: Accessible.Dialog
            Accessible.name: qsTr("Notes")
            MouseArea { anchors.fill: parent }   // clicks on the panel stay in it

            LauncherLabel {
                id: header
                anchors { left: parent.left; right: parent.right; top: parent.top; leftMargin: 16; rightMargin: 16; topMargin: 12 }
                text: frame.headerText !== "" ? frame.headerText : qsTr("NOTES · %1").arg(N.dayLabel(frame.todayKey))
                color: Theme.textSecondary
                font.pixelSize: Theme.sizeSm
                elide: Text.ElideRight
                Accessible.role: Accessible.Heading
            }
            Rectangle {
                id: rule
                anchors { left: parent.left; right: parent.right; top: header.bottom; topMargin: 10 }
                height: 1
                color: Theme.hairline
            }
            Item {   // the scratchpad and to-do list go here
                id: content
                anchors { left: parent.left; right: parent.right; top: rule.bottom; bottom: parent.bottom; margins: 14 }
            }
        }
    }

    Connections {   // the last grain of a close faded: now the window may go
        target: grains
        enabled: frame._fading
        function onRunningChanged() { if (!grains.running) { frame._fading = false; if (!frame.open) frame.closed() } }
    }

    SideInk {   // the grains: the panel plus room to fly, over it; idle (no frames, no canvas) when none are alive
        id: grains
        x: frame.placed.x - 48
        y: frame.placed.y - 24
        width: frame.placed.w + 96
        height: frame.placed.h + 48
        live: frame.inkLive
    }

    // the ink: a line down the edge the panel grows from (the window's side), with a nib at its tip while it crawls
    Rectangle {
        id: ink
        visible: !Theme.reducedMotion && frame.crawlT > 0
        x: frame.edgeX
        y: frame.placed.y
        width: 2
        height: frame.placed.h
        color: Theme.text
        opacity: 1 - 0.6 * frame.unfoldT
        transform: Scale { yScale: frame.crawlT }
        Accessible.ignored: true
    }
    Rectangle {
        visible: ink.visible && frame.crawlT < 1
        x: ink.x - 2
        y: ink.y + frame.crawlT * ink.height - 3
        width: 6
        height: 6
        radius: 3
        color: Theme.text
        Accessible.ignored: true
    }
}
