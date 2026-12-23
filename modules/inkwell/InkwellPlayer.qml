import QtQuick
import qs.services
import "../../components/Spring.js" as Spring
import "Inkwell.js" as I

// InkwellPlayer — the whole player as a plain Item, so InkwellWindow hosts it and tools/inkwell-check.mjs mounts it
// offscreen. Closed it is small (or a drop, or nothing) in its place; opened the same shape grows, its buttons come up on the neck and
// the lists grow out of the dial's missing quarter, away from the screen's edge (the outline: Inkwell.js). This file holds the geometry, the frame loop and what the controls do. Frames run only while something moves:
// a paused, settled player draws nothing, and a closed one that plays turns its ring 20 times a second.
FocusScope {
    id: root
    property bool active: true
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

    // ── open / closed ── pinned by a click or the shortcut; "hover+click" also peeks
    property bool peek: false
    readonly property bool pinned: InkwellState.openOn(root.screenName)
    readonly property bool open: root.pinned || root.peek
    property real grow: 0; property real _vg: 0          // closed 0, open 1
    property real wide: 0; property real _vw: 0          // the lists: in 0, out 1
    readonly property bool opening: root.active && (root.open || root.grow > 0.02)
    readonly property bool raised: root.open || root.grow > 0.004
    readonly property bool shown: root.closed !== "hidden" || root.raised
    function toggleOpen() { InkwellState.toggle(root.screenName) }
    function fold() { root.peek = false; root.peekSpent = true; if (root.pinned) InkwellState.close() }
    onOpenChanged: {
        if (root.open) { root.takeFocus(); root.keyed = false } else { hit.cancel(); if (root.finding) root.find(false) }
        if (!root.animate) root.snap()
    }
    onAnimateChanged: if (!root.animate) root.snap()

    // ── geometry ── everything follows the circle's radius
    readonly property real margin: I.MARGIN
    readonly property real rcOpen: I.fitRadius(I.openRadius(root.cfg.openSize), root.screenWidth, root.screenHeight)
    readonly property real rcRest: root.closed === "well" ? I.restRadius(root.cfg.size) : I.DROP
    readonly property real far: I.cardFar(root.rcOpen, root.screenWidth)        // the card's far side, from the dial's centre
    readonly property real g: I.smooth(0, 1, root.grow) + Math.max(0, root.grow - 1)
    readonly property real rc: I.mix(root.rcRest, root.rcOpen, root.g)
    readonly property real cut: I.cutAt(root.rc)         // a drop is a plain circle; any larger it has its shape
    readonly property real r: root.rc * I.glassAt(root.cut)
    readonly property real slim: I.clamp(root.g, 0, 1) * root.cut      // how far the neck has drawn out, 0..1
    readonly property int hand: root.flip ? -1 : 1        // the neck points right or left
    readonly property int vs: root.spot.top ? 1 : -1      // the missing quarter, and the lists, open down or up
    readonly property real cx: {
        const o = root.spot.middle ? root.width / 2 - (root.far - root.rcOpen) / 2 : root.flip ? root.width - root.margin - root.rcOpen : root.margin + root.rcOpen
        const c = root.spot.middle ? root.width / 2 - (I.below(I.cutAt(root.rcRest)) - 1) / 2 * root.rcRest : root.flip ? root.width - root.margin - root.rcRest : root.margin + root.rcRest
        return I.mix(c, o, root.g)
    }
    readonly property real cy: root.spot.top ? root.margin + root.rc : root.height - root.margin - root.rc
    readonly property real panelX: root.flip ? root.cx - root.far : root.cx + root.rcOpen * I.CARD.u
    readonly property real step1: 62
    readonly property real step2: 42
    implicitWidth: Math.ceil(root.rcOpen + root.far + 2 * root.margin)
    implicitHeight: Math.ceil(root.rcOpen + I.cardDeep(root.rcOpen) + 2 * root.margin)

    // ── lists ──
    property string tab: "queue"
    property bool finding: false
    property string query: ""
    property bool keyed: false                  // the keyboard has been used: show where it is
    function takeFocus() { if (!root.finding) hit.forceActiveFocus() }
    function setTab(k) { root.finding = false; root.query = ""; tabs.field.text = ""; root.tab = k }
    function find(on) {
        if (on && !MpdService.isMpd) return
        root.finding = on; tabs.field.text = ""
        if (on) tabs.field.forceActiveFocus(); else root.takeFocus()
    }

    // ── what the controls do ── each one shows itself in the ink
    readonly property string songKey: MprisService.title + "\n" + MprisService.artist + "\n" + MprisService.album
    property real _dir: 1
    onSongKeyChanged: {
        waiting.stop(); root.late = false
        if (MprisService.hasPlayer && root.active && root.shown) ink.pourTo(root._dir)
        root._dir = 1
    }
    property bool late: false                   // a song was asked for and hasn't come yet: the ink turns
    function awaitSong() { waiting.restart() }
    Timer { id: waiting; interval: 900; onTriggered: { root.late = true; giveUp.restart() } }
    Timer { id: giveUp; interval: 8000; onTriggered: root.late = false }
    function togglePlay() {
        if (MprisService.canToggle) { MprisService.togglePlay(); return }
        if (!root.open) root.toggleOpen()
    }
    function skip(dir) {
        if (dir > 0 ? !MprisService.canNext : !MprisService.canPrevious) return
        root._dir = dir
        dir > 0 ? MprisService.next() : MprisService.previous()
    }
    function cantSeek() { if (MprisService.hasPlayer) ink.show(MprisService.live ? qsTr("Live") : qsTr("Can’t skip"), "wall", 1100) }
    function nudge(sec) {
        if (!media.seekable) { root.cantSeek(); return }
        media.seekTo(media.pos + sec)
        ink.show(I.fmt(media.pos), "wall", 900)
    }
    function showScrub() { ink.show(I.fmt(media.scrubFrac * media.len), "wall", 0) }
    function setVolume(v, hold) {
        const to = I.clamp(v, 0, 1)
        InkwellState.volumeInInk()
        AudioService.unmute()
        AudioService.setVolume(to)
        ink.show(Math.round(to * 100) + "%", "pool", hold ? 0 : 950, Theme.text, to)
    }
    function toggleMute() {
        const off = !AudioService.muted
        InkwellState.volumeInInk()
        AudioService.toggleMute()
        off ? ink.show("#mute", "pool", 1100, Theme.text, 0.05) : ink.show(Math.round(AudioService.volume * 100) + "%", "pool", 950, Theme.text, AudioService.volume)
    }
    function toggleLike() {
        if (!MpdService.isMpd || !MpdService.currentFile) return
        const on = !MpdService.liked
        MpdService.toggleLike()
        if (on) { ink.show("#heart", "wall", 1100, Theme.nominal); ink.beat(1) } else ink.beat(0.5)
    }
    function toggleShuffle() {
        if (!MprisService.canShuffle) return
        const on = !MprisService.shuffle
        MprisService.toggleShuffle()
        ink.show(on ? "#shuffle" : "#inorder", "wall", 1100, on ? Theme.nominal : Theme.text)
    }
    function cycleRepeat() {
        if (!MprisService.canLoop) return
        MprisService.cycleLoop()
        Qt.callLater(() => {
            const n = MprisService.loopStatus             // 0 none, 1 track, 2 playlist
            ink.show(["#inorder", "#repeatone", "#repeat"][n] || "#repeat", "wall", 1200, n ? Theme.nominal : Theme.text)
            if (n && root.animate) ring.race = 0
        })
    }
    function cycleSleep() {
        InkwellState.setSleep(I.nextSleep(InkwellState.sleepMode))
        InkwellState.sleeping ? ink.show("#moon", "wall", 1000, Theme.nominal) : ink.show("#inorder", "wall", 700)
    }
    // the pointer over the well parts the grains
    function stir(p) {
        if (!p || Math.hypot(p.x, p.y) > 1.02 || !root.animate || root.grow < 0.9) { ink.ptrIn = false; return }
        if (ink.ptrIn || ink.ptrK > 0.1) ink.ptrV = Qt.vector2d(I.clamp((p.x - ink.ptr.x) * 22, -4, 4), I.clamp((p.y - ink.ptr.y) * 22, -4, 4))
        ink.ptr = p
        ink.ptrIn = true
        stirred.restart()
    }
    Timer { id: stirred; interval: 900; onTriggered: ink.ptrIn = false }     // a resting pointer lets the cover close again

    // ── parts ──
    InkwellMedia { id: media; host: root }
    InkwellInk {
        id: ink
        host: root
        coverMode: root.cfg.cover === "ink" || root.cfg.cover === "theme" ? root.cfg.cover : "sharp"
        rest: root.late ? "loading" : !MprisService.hasPlayer ? (InkwellState.lostName !== "" ? "fault" : "empty") : MprisService.playing ? "cover" : "paused"
        nextArt: MprisService.artUrl
        artReady: next.status !== Image.Loading
        drain: InkwellState.drain
    }
    Image { id: next; visible: false; source: MprisService.artUrl; sourceSize: Qt.size(512, 512); asynchronous: true; mipmap: true }
    InkwellList { id: list; host: root }
    readonly property alias media: media
    readonly property alias ink: ink
    readonly property alias list: list
    readonly property alias wheel: wheel
    readonly property alias hit: hit
    readonly property alias panelHit: panel
    readonly property alias dialHit: dialBox
    readonly property alias neckHit: neckBox
    readonly property alias footHit: footBox
    readonly property real side: root.wide

    // ── frame loop ──
    readonly property bool sprung: root.grow === (root.open ? 1 : 0) && root._vg === 0 && root.wide === (root.open ? 1 : 0) && root._vw === 0
    readonly property bool lively: ink.busy || ring.busy || wheel.busy || InkwellState.drain > 0
    function snap() {
        root.grow = root.open ? 1 : 0; root.wide = root.grow; root._vg = 0; root._vw = 0
        ink.snap(); wheel.pos = wheel.target; wheel.enter = 1
        media.advance(); ring.set(media.prog)
    }
    function step(dt) {
        const speed = Math.max(0.25, Theme.motionPreset ? Theme.motionPreset.speed : 1), ds = dt / speed
        // out: the well first, then the lists. In: the lists first
        const go = (x, v, to, w) => { const n = Spring.step(x, v, to, w * w, 2 * w * 0.9, ds); return Math.abs(n.x - to) < 0.0012 && Math.abs(n.v) < 0.012 ? [to, 0] : [Math.max(0, n.x), n.x < 0 ? 0 : n.v] }
        const gTo = root.open ? 1 : root.wide > 0.35 ? root.grow : 0
        if (gTo !== root.grow || root._vg !== 0) { const a = go(root.grow, root._vg, gTo, 11); root.grow = a[0]; root._vg = a[1] }
        const wTo = root.open && root.grow > 0.72 ? 1 : 0
        const b = go(root.wide, root._vw, wTo, 12); root.wide = b[0]; root._vw = b[1]
        media.advance()
        const spec = root.opening && MprisService.playing ? AudioService.spectrum : []
        if (root.opening && MprisService.playing) ink.hear(I.bass(spec))
        ink.step(dt); ring.step(dt, spec); wheel.step(ds)
    }
    FrameAnimation {
        id: frames
        running: root.animate && root.shown && (!root.sprung || root.lively || root.opening && MprisService.playing)
        onTriggered: root.step(Math.min(0.045, frameTime))
    }
    readonly property bool ticking: frames.running || coast.running
    Timer {
        id: coast                                        // closed and playing: only the ring moves
        interval: 50; repeat: true
        running: root.animate && root.shown && !frames.running && MprisService.playing
        onTriggered: root.step(0.05)
    }
    Timer {                                              // reduced motion, or no graphics card: the time still counts
        interval: 1000; repeat: true
        running: root.active && root.shown && !root.animate && MprisService.playing
        onTriggered: { media.advance(); ring.set(media.prog) }
    }
    Connections {                                        // still, but something changed it: draw that once
        target: media
        function onProgChanged() { if (!root.ticking) ring.set(media.prog) }
    }
    Connections { target: MprisService; function onPlayingChanged() { ink.beat(MprisService.playing ? 1 : 0) } }

    // ── hover ── "hover+click": resting on the closed well opens it until the pointer leaves
    property bool peekSpent: false
    // a surface that moves under a still pointer gets no leave event, so where the pointer last was counts too
    readonly property bool over: hover.hovered && (I.onBody(hover.point.position.x - root.cx, hover.point.position.y - root.cy, root.rc, root.cut, root.hand, root.vs, root.slim)
        || root.wide > 0.5 && hover.point.position.y > panel.y && hover.point.position.y < panel.y + panel.height && hover.point.position.x > panel.x && hover.point.position.x < panel.x + panel.width)
    onOverChanged: { if (!root.over) root.peekSpent = false; peekTimer.restart() }
    HoverHandler { id: hover }
    Timer {
        id: peekTimer
        interval: root.over ? 220 : 450
        onTriggered: root.peek = root.cfg.trigger === "hover+click" && root.over && !root.peekSpent && !hit.grabbing || hit.grabbing && root.peek
    }

    // ── keys ──
    function fieldKey(e) {
        if (e.key === Qt.Key_Down) wheel.turn(1); else if (e.key === Qt.Key_Up) wheel.turn(-1)
        else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) list.act(wheel.current)
        else if (e.key === Qt.Key_Escape) root.find(false)
        else return
        e.accepted = true
    }
    Keys.onPressed: e => {
        const shift = e.modifiers & Qt.ShiftModifier
        if (e.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)) return
        let on = true
        switch (e.key) {
        case Qt.Key_Escape: if (hit.cancel()) break; root.keyed = false; if (root.finding) root.find(false); else root.fold(); e.accepted = true; return
        case Qt.Key_Space: hit.press(); break
        case Qt.Key_Return: case Qt.Key_Enter: root.open ? list.act(wheel.current) : root.toggleOpen(); break
        case Qt.Key_Down: wheel.turn(1); break
        case Qt.Key_Up: wheel.turn(-1); break
        case Qt.Key_PageDown: wheel.turn(6); break
        case Qt.Key_PageUp: wheel.turn(-6); break
        case Qt.Key_Right: shift ? root.skip(1) : root.nudge(5); break
        case Qt.Key_Left: shift ? root.skip(-1) : root.nudge(-5); break
        case Qt.Key_Plus: case Qt.Key_Equal: root.setVolume(AudioService.volume + 0.05, false); break
        case Qt.Key_Minus: root.setVolume(AudioService.volume - 0.05, false); break
        case Qt.Key_M: root.toggleMute(); break
        case Qt.Key_L: root.toggleLike(); break
        case Qt.Key_S: root.toggleShuffle(); break
        case Qt.Key_R: root.cycleRepeat(); break
        case Qt.Key_T: root.cycleSleep(); break
        case Qt.Key_Slash: root.find(true); break
        case Qt.Key_MediaTogglePlayPause: case Qt.Key_MediaPlay: case Qt.Key_MediaPause: root.togglePlay(); break
        case Qt.Key_MediaNext: root.skip(1); break
        case Qt.Key_MediaPrevious: root.skip(-1); break
        default:
            if (e.key >= Qt.Key_1 && e.key <= Qt.Key_6) root.setTab(tabs.kinds[e.key - Qt.Key_1].k); else on = false
        }
        if (on) { root.keyed = true; e.accepted = true }
    }

    // ── drawn ──
    InkwellChassis { host: root; visible: root.shown; opacity: root.closed === "hidden" ? Math.min(1, root.grow * 6) : 1 }
    Item {
        anchors.fill: parent
        visible: root.shown
        opacity: root.closed === "hidden" ? Math.min(1, root.grow * 6) : 1
        InkwellRing { id: ring; host: root; anchors.fill: parent; visible: !root.plain && root.rc > 24 }
        InkwellBody { anchors.fill: parent; host: root; ink: ink; visible: !root.plain }
        Loader { active: root.plain; sourceComponent: InkwellPlain { host: root } }
    }
    InkwellHit { id: hit; host: root; focus: true; visible: root.shown }
    // where the window takes input: the dial, the neck and the foot (InkwellWindow's mask)
    Item { id: dialBox; x: root.cx - root.rc; y: root.cy - root.rc; width: root.rc * 2; height: width }
    component Part: Item {                               // a stretch of the body: u0..u1 along the neck, v0..v1 across it
        property real u0; property real u1; property real v0; property real v1
        x: root.cx + (root.flip ? -u1 : u0) * root.rc
        y: root.cy + (root.vs > 0 ? v0 : -v1) * root.rc
        width: root.cut > 0.5 ? (u1 - u0) * root.rc : 0
        height: (v1 - v0) * root.rc
    }
    Part { id: neckBox; u0: 0; u1: I.along(1.95, root.slim); v0: I.thin(I.NECK.left, I.NECK.back, root.slim); v1: I.thin(I.NECK.right, I.NECK.back, root.slim) }
    Part { id: footBox; u0: I.footAt(root.slim) - I.FOOT.r; u1: I.along(I.BELOW, root.slim); v0: I.FOOT.x - I.FOOT.r; v1: 0.23 }
    Item {
        id: panel                                        // the lists' card, also what the window's input mask reads
        x: root.panelX
        y: root.vs > 0 ? root.cy + root.rcOpen * I.CARD.v : root.cy - I.cardDeep(root.rcOpen)
        width: root.far - root.rcOpen * I.CARD.u
        height: I.CARD.tall
        opacity: I.smooth(0.7, 0.98, root.wide)
        visible: root.wide > 0.6
        enabled: root.open
        MouseArea { anchors.fill: parent; onPressed: root.takeFocus() }          // a click beside a row is not a click on the dial
        InkwellTabs { id: tabs; host: root; x: root.flip && root.vs < 0 ? 30 : 8; y: 2; width: panel.width - (root.vs < 0 ? 38 : 16); height: 42 }
        InkwellWheel { id: wheel; host: root; x: 12; y: 42; width: panel.width - 24; height: panel.height - 46 }
    }
    InkwellControls { host: root; anchors.fill: parent; opacity: I.smooth(0.7, 0.98, root.grow); visible: root.grow > 0.7; enabled: root.open }
    InkwellTip { host: root; hit: hit }
}
