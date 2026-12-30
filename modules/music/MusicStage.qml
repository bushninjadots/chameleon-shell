import QtQuick
import qs.services
import qs.components
import "InkMath.js" as IM

// MusicStage — Inkform Music's content: one of three pictures made of the song that plays (LookRecord, LookWater,
// LookGlass), and beside it the title, the words or a list, and the buttons, which leave with the pointer. A plain Item so
// tests can host it in a window; MusicSurface wires the services. It is dark in light mode too: the picture is.
Item {
    id: stage
    property bool live: true                 // the window is shown
    property var player: MprisService
    property var audio: AudioService
    property var lyrics: LyricsService
    property var mpd: MpdService
    property string look: IM.look((ShellState.layout.player || {}).look)
    property real ratio: 1                   // the screen's pixels per point
    signal fullscreenAsked()
    signal escaped()                         // Escape, with nothing left to close here

    readonly property bool reduce: Theme.reducedMotion
    readonly property bool playing: player.playing
    readonly property bool mpdReady: mpd.active && mpd.reachable
    readonly property string playerName: player.activePlayer ? String(player.activePlayer.identity || qsTr("This player")) : ""
    readonly property string artUrl: String(player.artUrl || "") || (mpdReady ? mpd.artUrl(mpd.currentFile) : "")
    readonly property string trackKey: player.title + "\n" + player.artist
    readonly property bool canSeek: player.canSeek && player.length > 0
    function setLook(id) { ShellState.set("layout", "player.look", IM.look(id)) }
    function volumeBy(d) { audio.setVolume(Math.max(0, Math.min(1, audio.volume + d))) }

    // ── colours ── light on near black, with the cover's own light
    readonly property color ink: Theme.isLight ? Theme.base : Theme.text
    readonly property color soft: Qt.alpha(ink, 0.66)
    readonly property color line: Qt.alpha(ink, 0.12)
    property color accent: art.light
    Behavior on accent { ColorAnimation { duration: Theme.animMs(700) } }
    readonly property color ground: Qt.hsla(Math.max(0, accent.hslHue), Math.min(0.35, accent.hslSaturation * 0.5), 0.028, 1)
    readonly property color sheet: Qt.hsla(Math.max(0, accent.hslHue), Math.min(0.2, accent.hslSaturation * 0.3), 0.07, 1)

    // ── sizes ──
    readonly property var shape: IM.shape(width, height, look === "glass" && !plain)
    readonly property real k: shape.k
    readonly property int tTitle: Math.round(Theme.sizeXl * k * 3.75)
    readonly property int tWord: Math.round(Theme.sizeLg * k * 2.9)
    readonly property int tSub: Math.round(Theme.sizeLg * k * 1.95)
    readonly property int tRow: Math.round(Theme.sizeMd * k * 1.9)
    readonly property int tMeta: Math.round(Theme.sizeSm * k * 1.75)
    readonly property int tLabel: Math.round(Theme.sizeSm * k * 1.6)

    // ── the place in the song ── moved on by a clock as slow as the picture allows
    property real pos: 0
    property bool scrubbing: false
    readonly property real progress: player.length > 0 ? Math.min(1, pos / player.length) : 0
    function _place() { if (!scrubbing) { const p = player.now ? player.now() : player.position; pos = player.length > 0 ? Math.min(player.length, p) : p } }
    Timer {
        interval: stage.look === "glass" && !stage.plain ? Math.max(33, Math.min(250, stage.player.length * 1000 / Math.max(1, stage.width * stage.ratio))) : 250
        repeat: true; triggeredOnStart: true
        running: stage.live && stage.playing && !stage.scrubbing
        onTriggered: stage._place()
    }
    Connections { target: stage.player; function onPositionChanged() { stage._place() } }
    onTrackKeyChanged: _place()
    onLiveChanged: if (live) _place()
    Component.onCompleted: { _place(); wake() }
    function scrub(s) { if (canSeek) { scrubbing = true; pos = Math.max(0, Math.min(player.length, s)); stir(2) } }
    function drop() { scrubbing = false; _place() }
    function seekTo(s) {
        scrubbing = false
        if (!Number.isFinite(s) || !canSeek) return
        const t = Math.max(0, Math.min(player.length, s))
        player.seekTo(t)
        pos = t
    }
    function previous() { if (pos > 3 && canSeek) seekTo(0); else player.previous() }

    // ── the music's levels ── pictures come with them, thirty a second, and stop soon after the music does
    property real bass: 0
    property real mid: 0
    property real high: 0
    property real loud: 0
    property real beat: 0
    property real _slow: 0
    property real _rest: 0                   // seconds the picture still moves without music
    function stir(s) { if (s > _rest) _rest = s }
    onPlayingChanged: stir(3)
    readonly property bool still: look === "glass" || plain || eq      // the equaliser listens for itself
    readonly property bool moving: live && !reduce && (playing || _rest > 0) && (!still || (tab === 1 && !eq))
    readonly property bool listening: live && playing && ((!reduce && (!still || (tab === 1 && !eq))) || (!loudness.known && player.length > 0))
    function tick(d) {
        const b = IM.bands(playing ? audio.spectrum : null), m = Math.min(1, d * 12)
        bass = IM.follow(bass, b.bass, m); mid = IM.follow(mid, b.mid, m); high = IM.follow(high, b.high, m)
        loud = IM.follow(loud, IM.loudness(b), Math.min(1, d * 3))
        _slow = IM.follow(_slow, b.bass, Math.min(1, d * 1.5))
        beat = Math.max(IM.clamp((b.bass - _slow) * 2, 0, 1), beat * Math.exp(-d * 6))
        _rest = Math.max(0, _rest - d)
        if (picture.item) picture.item.tick(d)
    }
    InkClock { live: stage.moving; fast: picture.item?.fast ?? false; onTick: dt => stage.tick(dt) }
    SongLoudness { id: loudness; host: stage }
    Connections {
        target: stage.audio
        enabled: stage.live && stage.playing && !loudness.known && !stage.scrubbing
        function onSpectrumChanged() { loudness.hear(IM.loudness(IM.bands(stage.audio.spectrum))) }
    }
    readonly property alias loudness: loudness
    readonly property alias art: art

    // ── what the actions say ──
    property bool addedFlash: false
    property string actionError: ""
    function flashAdded() { addedFlash = true; flashT.restart() }
    Timer { id: flashT; interval: 1400; onTriggered: stage.addedFlash = false }
    Timer { id: errorTimer; interval: 6000; onTriggered: stage.actionError = "" }
    Connections {
        target: stage.mpd
        function onActionFailed(message) { stage.actionError = message; errorTimer.restart() }
    }

    // ── the buttons leave with the pointer ──
    readonly property bool awake: rest.running || controls.busy || scrubbing || keyed
    readonly property bool keyed: {          // the keyboard is on one of them
        for (let i = Window.activeFocusItem; i; i = i.parent) if (i === controls || i === tools || i === rail || i === tune.item) return true
        return false
    }
    function wake() { rest.restart() }
    Timer { id: rest; interval: 3500 }
    HoverHandler {
        property point last: Qt.point(-1, -1)
        onPointChanged: { const p = point.position; if (p.x !== last.x || p.y !== last.y) { last = p; stage.wake() } }     // Qt repeats a still pointer's point
    }

    // ── the equaliser ── (E) takes the place of the picture and the words
    property bool eq: false
    function toggleEq() { eq = !eq; forceActiveFocus(); wake() }

    // ── keys ──
    property int tab: 0
    function setTab(i) { if (i !== tab && i >= 0 && i <= 4) tab = i }
    focus: true
    Keys.onPressed: e => {
        const k = e.key
        stage.wake()
        if (e.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)) return
        if (e.isAutoRepeat && k !== Qt.Key_Left && k !== Qt.Key_Right && k !== Qt.Key_Up && k !== Qt.Key_Down) return
        if (k === Qt.Key_Space) player.togglePlay()
        else if (k === Qt.Key_Escape) { if (keyed) forceActiveFocus(); else if (eq) toggleEq(); else escaped() }
        else if (k === Qt.Key_Left) seekTo(pos - 5)
        else if (k === Qt.Key_Right) seekTo(pos + 5)
        else if (k === Qt.Key_Up) volumeBy(0.05)
        else if (k === Qt.Key_Down) volumeBy(-0.05)
        else if (k === Qt.Key_N) player.next()
        else if (k === Qt.Key_P) previous()
        else if (k === Qt.Key_L) { if (mpdReady) mpd.toggleLike() }
        else if (k === Qt.Key_M) audio.toggleMute()
        else if (k === Qt.Key_S) player.toggleShuffle()
        else if (k === Qt.Key_R) player.cycleLoop()
        else if (k === Qt.Key_V) setLook(IM.after(look))
        else if (k === Qt.Key_F) fullscreenAsked()
        else if (k === Qt.Key_E) toggleEq()
        else if (k >= Qt.Key_1 && k <= Qt.Key_5 && !eq) setTab(k - Qt.Key_1)
        else return
        e.accepted = true
    }

    // ── the picture ──
    readonly property bool plain: GraphicsInfo.api === GraphicsInfo.Software
    SongArt { id: art; source: stage.artUrl }
    Rectangle { anchors.fill: parent; color: stage.ground }
    Loader {
        id: picture
        property string shown: stage.look
        anchors.fill: parent
        active: !stage.eq
        sourceComponent: stage.plain ? plainLook : shown === "water" ? waterLook : shown === "glass" ? glassLook : recordLook
        onLoaded: arrive.restart()
        NumberAnimation on opacity { id: arrive; from: 0; to: 1; duration: Theme.animMs(420); easing.type: Easing.OutCubic }
    }
    Component { id: recordLook; LookRecord { host: stage } }
    Component { id: waterLook; LookWater { host: stage } }
    Component { id: glassLook; LookGlass { host: stage } }
    Component { id: plainLook; LookPlain { host: stage } }

    // ── the words ──
    SongTitle { host: stage; visible: !stage.eq; x: stage.shape.x; y: stage.shape.title; width: stage.shape.w }
    TabRail {
        id: rail
        host: stage
        visible: !stage.eq
        x: stage.shape.x; y: stage.shape.tabs; width: stage.shape.w
        opacity: stage.awake ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.animMs(400) } }
    }
    Item {
        visible: !stage.eq
        x: stage.shape.x; y: stage.shape.body
        width: stage.shape.w; height: stage.shape.bodyH
        MusicSlot { host: stage; index: 0; LyricsView { anchors.fill: parent; host: stage } }
        MusicSlot { id: s1; host: stage; index: 1; Loader { anchors.fill: parent; active: s1.seen; sourceComponent: QueueView { host: stage } } }
        MusicSlot { id: s2; host: stage; index: 2; Loader { anchors.fill: parent; active: s2.seen; sourceComponent: PlaylistsView { host: stage } } }
        MusicSlot { id: s3; host: stage; index: 3; Loader { anchors.fill: parent; active: s3.seen; sourceComponent: AlbumView { host: stage } } }
        MusicSlot { id: s4; host: stage; index: 4; Loader { anchors.fill: parent; active: s4.seen; sourceComponent: ArtistView { host: stage } } }
    }
    MusicControls {
        id: controls
        host: stage
        visible: !stage.eq
        x: stage.shape.x; y: stage.shape.controls; width: stage.shape.w
        opacity: stage.awake ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.animMs(400) } }
    }
    SongLine {
        host: stage
        visible: !stage.eq && stage.player.length > 0 && (stage.look !== "glass" || stage.plain)
        x: stage.shape.x; y: stage.shape.line; width: stage.shape.w; height: 96 * stage.k
    }
    Loader { id: tune; anchors.fill: parent; active: stage.eq; sourceComponent: EqPane { host: stage } }
    LookBar {
        id: tools
        host: stage
        x: stage.eq ? stage.width - width - 24 : 24
        y: stage.shape.wide && !stage.eq ? stage.height - height - 24 : 16
        opacity: stage.awake ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.animMs(400) } }
    }
    MouseArea { anchors.fill: parent; visible: !stage.awake; acceptedButtons: Qt.NoButton; cursorShape: Qt.BlankCursor; Accessible.ignored: true }
}
