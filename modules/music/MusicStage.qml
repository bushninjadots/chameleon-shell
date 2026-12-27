import QtQuick
import QtQuick.Effects
import qs.services
import qs.components
import "InkMath.js" as IM

// MusicStage — Inkform Music's content (design/inkform-music/HANDOVER.md): the disc, Now Playing and the library
// column over the ink field, plus the per-frame motion state every part reads (disc angle, spin, smoothed bands,
// interpolated position). A plain Item so tests can host it in a window; MusicSurface wires the services.
Item {
    id: stage
    property bool live: true                 // the window is shown
    property var player: MprisService
    property var audio: AudioService
    property var lyrics: LyricsService
    property var mpd: MpdService
    signal closeRequested()

    readonly property color chassis: Theme.base
    readonly property bool reduce: Theme.reducedMotion
    readonly property bool playing: player.playing
    readonly property bool mpdReady: mpd.active && mpd.reachable
    readonly property string playerName: player.activePlayer ? String(player.activePlayer.identity || "This player") : ""
    readonly property string artUrl: String(player.artUrl || "") || (mpdReady ? mpd.artUrl(mpd.currentFile) : "")
    readonly property string trackKey: player.title + "\n" + player.artist
    readonly property var spectrum: audio.spectrum || []

    // type: Theme tokens scaled by the surface (handover §2 / open question 4)
    // k: layout scale against the prototype's 1536×1024 viewport; ts: type scale on top of the shell's small tokens
    readonly property real k: Math.max(0.75, Math.min(1.8, Math.min(width / 1536, height / 1024)))
    readonly property real ts: k * 1.6
    readonly property int tTitle: Math.round(Theme.sizeXl * ts * 1.5)
    readonly property int tSub: Math.round(Theme.sizeLg * ts)
    readonly property int tRow: Math.round(Theme.sizeMd * ts)
    readonly property int tMeta: Math.round(Theme.sizeSm * ts)
    readonly property int tLabel: Math.round(Theme.sizeXs * ts)

    // ── motion state, advanced by the frame clock ──
    property real angle: 0
    property real omega: 0
    property real bass: 0
    property real mid: 0
    property real high: 0
    property real boost: 0
    property real clock: 0
    property real dt: 0
    property real pos: 0
    property bool scratching: false
    property real _scratchTurn: 0
    readonly property real energy: IM.energy(bass, boost)
    readonly property real progress: player.length > 0 ? Math.min(1, pos / player.length) : 0
    readonly property string rpmText: (Math.abs(omega) * 60 / (Math.PI * 2)).toFixed(1) + " RPM"
    readonly property real lyricProgress: {
        const L = lyrics.synced, i = lyrics.index
        if (!L || i < 0 || i >= L.length) return 0
        const t0 = L[i].t, t1 = i + 1 < L.length ? L[i + 1].t : player.length
        return t1 > t0 ? Math.max(0, Math.min(1, (pos - t0) / (t1 - t0))) : 0
    }
    Connections { target: stage.player; function onPositionChanged() { if (Math.abs(stage.player.position - stage.pos) > 0.6 || !stage.playing) stage.pos = stage.player.position } }

    function kick(v) { boost = Math.max(boost, v) }
    function seekTo(s) {
        if (!Number.isFinite(s) || !player.canSeek || player.length <= 0) return
        const t = Math.max(0, Math.min(player.length, s))
        player.seekTo(t)
        pos = t
    }
    function previous() { if (pos > 3 && player.canSeek) seekTo(0); else player.previous() }
    function scratchBegin() { scratching = true; _scratchTurn = 0 }
    function scratchBy(d, secs) { angle += d; omega = d / secs; _scratchTurn += d }
    function scratchEnd() {
        scratching = false
        if (player.canSeek && Math.abs(_scratchTurn) > 0.05) seekTo(pos + _scratchTurn / (Math.PI * 2) * 8)
    }
    property bool addedFlash: false
    property string actionError: ""
    function flashAdded() { addedFlash = true; flashT.restart() }
    Timer { id: flashT; interval: 1400; onTriggered: stage.addedFlash = false }
    Timer { id: errorTimer; interval: 6000; onTriggered: stage.actionError = "" }
    Connections {
        target: stage.mpd
        function onActionFailed(message) { stage.actionError = message; errorTimer.restart() }
    }

    // paused and still: advance at ~12 fps instead of every frame (nothing moves but the fading trails)
    property real _idleAcc: 0
    readonly property bool _still: !playing && !scratching && Math.abs(omega) < 0.005 && boost <= 0 && !hover.containsMouse
    function tick(d) {
        if (!_still) { _idleAcc = 0; frame(d); return }
        _idleAcc += d
        if (_idleAcc >= 0.08) { frame(_idleAcc); _idleAcc = 0 }
    }
    function frame(d) {
        dt = d; clock += d
        const b = IM.bands(spectrum), k = playing ? Math.min(1, d * 12) : Math.min(1, d * 3)
        bass = IM.follow(bass, playing ? b.bass : 0, k); mid = IM.follow(mid, playing ? b.mid : 0, k); high = IM.follow(high, playing ? b.high : 0, k)
        boost = Math.max(0, boost - d * 1.5)
        if (!scratching) {
            omega = IM.stepOmega(omega, IM.targetOmega(playing, bass, reduce), playing, d)
            angle = (angle + omega * d) % (Math.PI * 2)
        }
        if (playing) { const p = player.now ? player.now() : pos + d; pos = player.length > 0 ? Math.min(player.length, p) : p }
        lyricsView.stepScroll(d)
        ink.requestPaint()
    }
    FrameAnimation {
        running: stage.live && !stage.reduce
        onTriggered: stage.tick(Math.min(0.05, frameTime))
    }
    Timer {   // reduced motion: levels at most 10 times a second, no spin
        running: stage.live && stage.reduce
        interval: 100; repeat: true
        onTriggered: stage.frame(0.1)
    }

    // ── tabs ──
    property int tab: 0
    property int _prevTab: 0
    function setTab(i) { if (i === tab || i < 0 || i > 4) return; _prevTab = tab; tab = i }

    // ── visualizer geometry (stage coords) ──
    readonly property real discCx: disc.x + disc.size / 2
    readonly property real discCy: disc.y + disc.size / 2
    readonly property real discR: disc.size / 2
    property bool mouseIn: hover.containsMouse
    property real mouseX: hover.mouseX
    property real mouseY: hover.mouseY
    // ── keys (handover §6) ──
    focus: true
    Keys.onPressed: e => {
        const k = e.key
        if (k === Qt.Key_Space) player.togglePlay()
        else if (k === Qt.Key_Left) seekTo(pos - 5)
        else if (k === Qt.Key_Right) seekTo(pos + 5)
        else if (k === Qt.Key_Up) audio.setVolume(Math.min(1, audio.volume + 0.05))
        else if (k === Qt.Key_Down) audio.setVolume(Math.max(0, audio.volume - 0.05))
        else if (k === Qt.Key_N) { player.next(); kick(0.8) }
        else if (k === Qt.Key_P) previous()
        else if (k === Qt.Key_L) { if (mpdReady) { mpd.toggleLike(); kick(0.6) } }
        else if (k === Qt.Key_M) audio.toggleMute()
        else if (k === Qt.Key_S) player.toggleShuffle()
        else if (k === Qt.Key_R) player.cycleLoop()
        else if (k >= Qt.Key_1 && k <= Qt.Key_5) setTab(k - Qt.Key_1)
        else return
        e.accepted = true
    }

    Rectangle { anchors.fill: parent; color: stage.chassis }
    SilkField {   // the global layout.inkBackdrop shader, audio-reactive, behind the ink field
        anchors.fill: parent
        visible: stage.live && !stage.reduce && ((ShellState.layout || {}).inkBackdrop || "ribbons") !== "off"
        opacity: 0.26
        wallpaperTint: false
        time: stage.clock
        audio: Qt.vector4d(stage.bass, stage.mid, stage.high, 0)
        pulse: stage.boost
        mousePos: musicPtrInk.pointerPos
        mouseStrength: musicPtrInk.pointerStrength
    }
    InkField { id: ink; host: stage }
    MouseArea { id: hover; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.NoButton }

    // ── layout (handover §1, in prototype px × k): disc 460 | gap 40 | Now Playing ≤470 | gap 40 | library 470, the
    // group centred; below 1280 px the disc sits above Now Playing ──
    readonly property bool wide: width >= 1280
    readonly property real padT: 48 * k
    readonly property real padS: 56 * k
    readonly property real gap: 40 * k
    readonly property real colLib: Math.min(470 * k, width * 0.36)
    readonly property real colDisc: wide ? 460 * k : 0
    readonly property real colNp: Math.min(470 * k, width - 2 * padS - colDisc - colLib - 2 * gap)
    readonly property real groupX: wide ? Math.max(padS, (width - colDisc - colNp - colLib - 2 * gap) / 2) : padS
    MusicDisc {
        id: disc
        host: stage
        size: stage.wide ? 340 * stage.k : Math.min(260 * stage.k, stage.height * 0.26)
        x: stage.wide ? stage.groupX + (stage.colDisc - size) / 2 : stage.groupX + (np.width - size) / 2
        y: stage.wide ? (stage.height - height) / 2 : stage.padT * 0.6
    }
    NowPlaying {
        id: np
        host: stage
        spacing: stage.wide ? 28 * stage.k : 14 * stage.k
        x: stage.wide ? stage.groupX + stage.colDisc + stage.gap : stage.groupX
        width: stage.colNp
        y: stage.wide ? Math.max(stage.padT, (stage.height - implicitHeight) / 2) : disc.y + disc.height + 4
    }
    component Slot: Item {
        id: slot
        property int index: 0
        readonly property bool on: stage.tab === index
        property bool seen: on
        onOnChanged: if (on) seen = true
        anchors.fill: parent
        visible: opacity > 0.01
        opacity: on ? 1 : 0
        Accessible.role: Accessible.Pane
        transform: Translate {
            x: slot.on ? 0 : (slot.index < stage.tab ? -14 : 14)
            Behavior on x { NumberAnimation { duration: Theme.animMs(400); easing.type: Easing.OutCubic } }
        }
        Behavior on opacity { NumberAnimation { duration: Theme.animMs(300); easing.type: Easing.OutCubic } }
        // every view but Lyrics fades out over its last 15 %
        layer.enabled: index > 0 && visible
        layer.effect: MultiEffect { maskEnabled: true; maskSource: viewMask; maskThresholdMin: 0.5; maskSpreadAtMin: 1 }
    }
    Item {
        id: library
        x: stage.wide ? np.x + np.width + stage.gap : stage.width - stage.padS - stage.colLib
        y: stage.padT
        width: stage.colLib
        height: stage.height - stage.padT - 56
        TabRail { id: rail; host: stage; width: parent.width }
        Item {
            id: views
            anchors { left: parent.left; right: parent.right; top: rail.bottom; topMargin: 24; bottom: parent.bottom }
            FadeMask { id: viewMask; anchors.fill: parent; fadeBottom: 0.15 }
            Slot { index: 0; LyricsView { id: lyricsView; anchors.fill: parent; host: stage } }
            Slot { id: s1; index: 1; Loader { anchors.fill: parent; active: s1.seen; sourceComponent: QueueView { host: stage } } }
            Slot { id: s2; index: 2; Loader { anchors.fill: parent; active: s2.seen; sourceComponent: PlaylistsView { host: stage } } }
            Slot { id: s3; index: 3; Loader { anchors.fill: parent; active: s3.seen; sourceComponent: AlbumView { host: stage } } }
            Slot { id: s4; index: 4; Loader { anchors.fill: parent; active: s4.seen; sourceComponent: ArtistView { host: stage } } }
        }
    }
    PointerInkLayer { id: musicPtrInk; anchors.fill: parent; z: 55; active: stage.live }   // pointer ink wake (layout.pointerInk)
}
