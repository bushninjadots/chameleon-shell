import QtQuick
import qs.services
import qs.modules.visuals
import "Inkwell.js" as I

// InkwellPlayer — the whole player as a plain Item, so InkwellWindow hosts it and tools/inkwell-check.mjs mounts it
// offscreen. At rest a small round cover with a thin ring; pointed at, one slim line slides out of it (InkwellLine); its
// lists open into a large cover beside the songs (InkwellLists). Ink moves only when the lists open or close and between
// two songs (InkwellTurn). This file holds the state, the frame loop and what the controls do. Frames run only while
// something moves; a song that plays moves the ring once a second, and turns the cover (InkwellPlatter).
FocusScope {
    id: root
    property bool active: true
    property bool buried: false                 // a window lies over the closed player
    property string screenName: ""
    property real screenWidth: 1920
    property real screenHeight: 1080

    // ── settings ── layout.inkwell
    readonly property var cfg: InkwellState.cfg
    readonly property var spot: I.place(root.cfg.place)
    readonly property bool flip: root.spot.right
    readonly property string closed: InkwellState.enabled ? I.closedKind(root.cfg.closed) : "hidden"
    readonly property bool plain: GraphicsInfo.api === GraphicsInfo.Software
    readonly property bool animate: root.active && root.visible && !Theme.reducedMotion && !root.plain

    // ── geometry ──
    readonly property real rFull: root.closed === "drop" ? I.GROWN : I.restRadius(root.cfg.size)
    readonly property real r: root.closed === "drop" ? I.mix(I.DROP, root.rFull, I.smooth(0, 1, root.hov)) : root.rFull      // a drop grows while it is pointed at
    readonly property var lay: I.layout(root.spot, root.rFull, I.openScale(root.cfg.openSize), root.screenWidth, root.screenHeight)
    readonly property int hand: root.lay.hand                 // the line and the lists go right (1) or left (-1)
    implicitWidth: root.lay.w
    implicitHeight: root.lay.h
    function coverRadius(large) { const d = large ? root.lay.R : root.r; return d - Math.min(7, d * 0.2) }     // InkwellDial's `inner`

    // ── what is on show ──
    readonly property bool open: InkwellState.openOn(root.screenName)          // the lists are wanted
    property bool listed: false                 // the lists are what lies there now
    property bool want: false                   // the slim line is wanted
    property real hov: 0                        // the slim line: in 0, out 1
    property real fade: 1                       // what has just changed fades in
    property string mode: "now"                 // the slim line: now | more | vol
    property double _wantAt: 0
    readonly property bool opening: root.active && (root.open || root.listed || turn.view)
    readonly property bool raised: root.open || root.listed || turn.view || root.want || root.hov > 0
    readonly property bool shown: root.closed !== "hidden" || root.open || root.listed || turn.view
    function show() {
        if (root.open || root.listed || turn.view || root.closed === "hidden") return
        if (!root.want) { root._wantAt = Date.now(); root.mode = "now"; root.want = true }
        if (!root.over) away.restart(); else away.stop()
    }
    function setMode(m) { root.mode = m; root.fade = root.animate ? 0 : 1 }
    // the small cover was clicked: the click that brings the line out does nothing else
    function tapped() {
        if (!MprisService.hasPlayer) root.openLists(false)
        else if (root.want && Date.now() - root._wantAt > 350) root.togglePlay()
        else root.show()
    }
    onWantChanged: if (!root.animate) root.snap()
    function openLists(search) {
        if (!root.open) InkwellState.toggle(root.screenName)
        if (search) root.find(true)
    }
    function fold() { if (root.open) InkwellState.close() }
    onOpenChanged: {
        root.entered = false; root.keyed = false; away.stop()
        if (root.open) root.takeFocus(); else { lists.hit.cancel(); if (root.finding) root.find(false) }
        if (!root.animate || InkLevel.off) { root.snap(); return }
        if (turn.song) turn.finish()
        if (!turn.view) turn.begin(root.open ? "open" : "close")
    }
    onAnimateChanged: if (!root.animate) root.snap()
    function snap() {
        if (turn.busy) turn.finish()
        root.listed = root.open
        if (root.open) root.want = false
        root.hov = root.want ? 1 : 0; root.fade = 1
        lists.wheel.pos = lists.wheel.target
    }

    // ── covers ── two take turns: the one on show, and the one that comes
    property int slot: 0
    readonly property var art: root.slot ? artB : artA
    readonly property var spare: root.slot ? artA : artB
    readonly property url wantArt: MprisService.artUrl
    readonly property var face: visual.on ? visual : root.art              // what the round cover shows
    InkwellVisual { id: visual; host: root }
    function syncArt() {
        if (turn.song) { if (turn.early) root.spare.url = root.wantArt; return }          // later than that: when it is over
        if (String(root.art.url) === String(root.wantArt)) return
        root.spare.url = root.wantArt
        if (root.spare.ready) root.slot = 1 - root.slot
    }
    onWantArtChanged: root.syncArt()
    Connections { target: root.spare; function onReadyChanged() { if (root.spare.ready) root.syncArt() } }
    readonly property string artMode: root.cfg.cover === "ink" || root.cfg.cover === "theme" ? root.cfg.cover : "sharp"
    InkwellArt { id: artA; note: MprisService.hasPlayer; mode: root.artMode }
    InkwellArt { id: artB; note: MprisService.hasPlayer; mode: root.artMode }
    readonly property string songKey: MprisService.title + "\n" + MprisService.artist + "\n" + MprisService.album
    property bool _had: false                   // a song was there before: only then one gives way to the next
    function named() { return (MprisService.activePlayer?.trackTitle || "") !== "" }
    onSongKeyChanged: Qt.callLater(root.newSong)        // title, artist and album come one after another
    function newSong() {
        waiting.stop(); giveUp.stop(); root.late = false
        if (turn.song && !turn.early) turn.finish()
        if (root.animate && !InkLevel.off && root.shown && root._had && MprisService.hasPlayer && !turn.busy) { root.spare.url = root.wantArt; turn.begin("song") } else root.syncArt()
        root._had = root.named()
    }
    Component.onCompleted: { root._had = root.named(); root.syncArt(); if (root.open) root.snap() }

    // ── lists ──
    property string tab: "queue"
    property bool finding: false
    property string query: ""
    property bool keyed: false                  // the keyboard has been used: show where it is
    function takeFocus() { if (!root.finding) lists.hit.forceActiveFocus() }
    function setTab(k) { root.finding = false; root.query = ""; lists.field.text = ""; root.tab = k; root.fade = root.animate ? 0 : 1 }
    function find(on) {
        if (on && !MpdService.isMpd) return
        root.finding = on; lists.field.text = ""; root.fade = root.animate ? 0 : 1
        if (on) lists.field.forceActiveFocus(); else root.takeFocus()
    }

    // ── a word on the cover ── the volume, a time, a choice made with a key or a mouse button
    property string note: ""
    property string noteIcon: ""
    property bool noteOn: false
    function say(text, icon, ms, on) {          // ms 0: until unsay()
        root.note = text; root.noteIcon = icon; root.noteOn = on
        if (ms > 0) root.unsay(ms); else quiet.stop()
    }
    function unsay(ms) { quiet.interval = ms; quiet.restart() }
    Timer { id: quiet; onTriggered: { root.note = ""; root.noteIcon = "" } }
    function tell(icon, on) { if (!root.want || root.mode === "now") root.say("", icon, 1000, on) }      // the line's own icons show it already

    // ── what the controls do ──
    property bool late: false                   // a song was asked for and hasn't come yet: the ring turns
    property real spin: 0
    function awaitSong() { waiting.restart() }
    Timer { id: waiting; interval: 900; onTriggered: { root.late = true; giveUp.restart() } }
    Timer { id: giveUp; interval: 8000; onTriggered: root.late = false }
    function togglePlay() {
        if (MprisService.canToggle) MprisService.togglePlay()
        else if (!root.open) root.openLists(false)
    }
    function skip(dir) {
        if (dir > 0 ? !MprisService.canNext : !MprisService.canPrevious) return
        dir > 0 ? MprisService.next() : MprisService.previous()
    }
    function cantSeek() { if (MprisService.hasPlayer) root.say(MprisService.live ? qsTr("Live") : qsTr("Can’t skip"), "", 1100, false) }
    function nudge(sec) {
        if (!media.seekable) { root.cantSeek(); return }
        media.seekTo(media.pos + sec)
        root.say(I.fmt(media.pos), "", 900, false)
    }
    function setVolume(v, hold) {
        const to = I.clamp(v, 0, 1)
        InkwellState.volumeInInk()
        AudioService.unmute()
        AudioService.setVolume(to)
        if (root.want && root.mode === "vol") return
        root.say(Math.round(to * 100) + "%", "", hold ? 0 : 950, false)
    }
    function toggleMute() {
        const off = !AudioService.muted
        InkwellState.volumeInInk()
        AudioService.toggleMute()
        off ? root.tell("volMute", false) : root.tell("vol", false)
    }
    function toggleLike() {
        if (!MpdService.isMpd || !MpdService.currentFile) return
        const on = !MpdService.liked
        MpdService.toggleLike()
        root.tell("heart", on)
    }
    function toggleShuffle() {
        if (!MprisService.canShuffle) return
        const on = !MprisService.shuffle
        MprisService.toggleShuffle()
        root.tell("shuffle", on)
    }
    function cycleRepeat() {
        if (!MprisService.canLoop) return
        MprisService.cycleLoop()
        Qt.callLater(() => root.tell(MprisService.loopStatus === 1 ? "repeatOne" : "repeat", MprisService.loopStatus > 0))
    }
    function openVisuals() {                    // the visualiser screen, out of this cover
        const at = root.listed ? { x: root.lay.ox, y: root.lay.oy, r: root.lay.R } : { x: root.lay.x, y: root.lay.y, r: root.r }
        VisualsState.openFrom(root.screenName, I.onScreen(at, root.spot, root.lay, root.screenWidth, root.screenHeight))
        root.want = false
        root.fold()
    }
    function cycleSleep() {
        InkwellState.setSleep(I.nextSleep(InkwellState.sleepMode))
        root.tell("moon", InkwellState.sleeping)
    }

    // ── parts ──
    InkwellMedia { id: media; host: root }
    InkwellList { id: list; host: root }
    InkwellPlatter { id: platter; host: root }
    InkwellStir { id: stir; host: root }
    readonly property alias platter: platter
    readonly property alias stir: stir
    readonly property alias media: media
    readonly property alias list: list
    readonly property alias turn: turn
    readonly property alias wheel: lists.wheel
    readonly property alias dialHit: dialBox
    readonly property alias lineHit: lineBox
    readonly property alias listHit: listBox

    // ── frame loop ──
    readonly property real hovTo: turn.view ? root.hov : root.want && !root.listed ? 1 : 0
    readonly property bool lively: root.hov !== root.hovTo || root.fade < 1 || turn.busy || lists.wheel.busy || root.late
    function step(dt) {
        const ds = dt / Math.max(0.25, Theme.motionPreset ? Theme.motionPreset.speed : 1)
        const ease = (v, to, rate) => { const n = v + (to - v) * (1 - Math.exp(-ds * rate)); return Math.abs(n - to) < 0.004 ? to : n }
        root.hov = ease(root.hov, root.hovTo, 11)
        root.fade = ease(root.fade, 1, 12)
        if (root.late) root.spin = (root.spin + dt * 200) % 360
        turn.step(ds, turn.kind === "open" && !root.open || turn.kind === "close" && root.open)
        lists.wheel.step(ds)
    }
    FrameAnimation {
        id: frames
        running: root.animate && root.shown && root.lively
        onTriggered: root.step(Math.min(0.045, frameTime))
    }
    readonly property bool ticking: second.running
    readonly property real ringFrac: media.prog
    Timer {                                     // the ring, and the time in the list
        id: second
        interval: 1000; repeat: true
        running: root.active && root.shown && MprisService.playing
        onTriggered: media.advance()
    }

    // ── the pointer ── the line folds up shortly after it leaves; so do the lists, a little later
    property bool entered: false
    property bool over: false
    function look() {
        const p = hover.point.position, b = root.open ? listBox : root.want ? lineBox : dialBox
        root.over = hover.hovered && p.x >= b.x && p.x <= b.x + b.width && p.y >= b.y && p.y <= b.y + b.height
    }
    onOverChanged: {
        if (!root.over) { away.restart(); return }
        away.stop(); root.entered = true
        root.show()
    }
    HoverHandler { id: hover; onHoveredChanged: root.look(); onPointChanged: root.look() }
    Timer {
        id: away
        interval: root.open ? 2500 : 700
        onTriggered: {
            root.look()                         // what lies under a still pointer may have changed
            if (root.over) return
            if (hit.grabbing || lists.hit.grabbing || line.grabbing) { away.restart(); return }
            if (!root.open) root.want = false
            else if (root.entered && !root.finding) root.fold()
        }
    }

    // ── keys ──
    function fieldKey(e) {
        if (e.key === Qt.Key_Down) lists.wheel.turn(1); else if (e.key === Qt.Key_Up) lists.wheel.turn(-1)
        else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) list.act(lists.wheel.current)
        else if (e.key === Qt.Key_Escape) root.find(false)
        else return
        e.accepted = true
    }
    Keys.onPressed: e => {
        const shift = e.modifiers & Qt.ShiftModifier
        if (e.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)) return
        let on = true
        switch (e.key) {
        case Qt.Key_Escape: if (lists.hit.cancel()) break; root.keyed = false; if (root.finding) root.find(false); else root.fold(); e.accepted = true; return
        case Qt.Key_Space: root.togglePlay(); break
        case Qt.Key_Return: case Qt.Key_Enter: list.act(lists.wheel.current); break
        case Qt.Key_Down: lists.wheel.turn(1); break
        case Qt.Key_Up: lists.wheel.turn(-1); break
        case Qt.Key_PageDown: lists.wheel.turn(6); break
        case Qt.Key_PageUp: lists.wheel.turn(-6); break
        case Qt.Key_Right: shift ? root.skip(1) : root.nudge(5); break
        case Qt.Key_Left: shift ? root.skip(-1) : root.nudge(-5); break
        case Qt.Key_Plus: case Qt.Key_Equal: root.setVolume(AudioService.volume + 0.05, false); break
        case Qt.Key_Minus: root.setVolume(AudioService.volume - 0.05, false); break
        case Qt.Key_M: root.toggleMute(); break
        case Qt.Key_L: root.toggleLike(); break
        case Qt.Key_S: root.toggleShuffle(); break
        case Qt.Key_R: root.cycleRepeat(); break
        case Qt.Key_T: root.cycleSleep(); break
        case Qt.Key_V: root.openVisuals(); break
        case Qt.Key_Slash: root.find(true); break
        case Qt.Key_MediaTogglePlayPause: case Qt.Key_MediaPlay: case Qt.Key_MediaPause: root.togglePlay(); break
        case Qt.Key_MediaNext: root.skip(1); break
        case Qt.Key_MediaPrevious: root.skip(-1); break
        default:
            if (e.key >= Qt.Key_1 && e.key <= Qt.Key_6) root.setTab(lists.kinds[e.key - Qt.Key_1].k); else on = false
        }
        if (on) { root.keyed = true; root.entered = false; e.accepted = true }      // in use by key: a pointer elsewhere doesn't close it
    }

    // ── drawn ──
    Item {
        id: rest
        anchors.fill: parent
        visible: !root.listed || turn.view
        enabled: !root.open && !root.listed
        Item {
            anchors.fill: parent
            visible: root.closed !== "hidden"
            InkwellLine { id: line; host: root; visible: root.hov > 0 }
            InkwellDial { host: root; r: root.r; x: root.lay.x - r; y: root.lay.y - r }
            InkwellHit { id: hit; host: root; width: root.r * 2; x: root.lay.x - r; y: root.lay.y - r }
            InkwellTip { host: root; hit: hit; cx: root.lay.x; cy: root.lay.y }
        }
    }
    InkwellLists { id: lists; anchors.fill: parent; host: root; visible: root.listed || turn.view; enabled: root.open }
    InkwellTip { host: root; hit: lists.hit; cx: root.lay.ox; cy: root.lay.oy; visible: root.listed && opacity > 0.01 }
    InkwellTurn {
        id: turn
        host: root; restView: rest; openView: lists
        onEnded: kind => {
            if (kind === "song") {
                if (String(root.spare.url) === String(root.wantArt)) root.slot = 1 - root.slot
                else root.syncArt()
                return
            }
            root.listed = kind === "open"
            if (root.listed) { root.want = false; root.hov = 0 }
            if (root.animate && root.open !== root.listed) turn.begin(root.open ? "open" : "close")          // turned round half-way
        }
    }

    // where the window takes input (InkwellWindow's mask): the small cover, its line while that is out, or the lists
    Item { id: dialBox; x: root.lay.x - width / 2; y: root.lay.y - width / 2; width: root.r * 2 + 8; height: width }
    Item {
        id: lineBox
        readonly property real reach: root.r + root.lay.lw + 16
        x: root.hand > 0 ? dialBox.x : root.lay.x - reach
        width: dialBox.width / 2 + reach
        y: root.lay.y - height / 2
        height: Math.max(dialBox.height, I.LINE_H) + 12
    }
    Item { id: listBox; x: root.lay.box.x; y: root.lay.box.y; width: root.lay.box.w; height: root.lay.box.h }
}
