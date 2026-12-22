import QtQuick
import qs.services
import qs.components

// ReactorMedia — the Corner Reactor's media clock and the services it keeps awake. The clock extrapolates between the
// player's once-a-second position reports; a scrub (ReactorDialHit's ring, ReactorSeek) previews scrubFrac on every face
// and sends one seek on release. Services: MPRIS while the dial is on screen, lyrics and MPD while the bar is out, the
// spectrum while the bar is out and something plays. MPD is also kept while the closed dial shows an MPD song whose
// player sends no cover, because the cover then comes from the library.
Item {
    id: media
    required property var host
    visible: false

    property real pos: 0
    property real _basePos: 0
    property real _baseAt: 0
    property real _seekAt: 0
    readonly property real len: MprisService.length
    property bool scrubbing: false
    property real scrubFrac: 0
    readonly property real shownPos: media.scrubbing ? media.scrubFrac * media.len : media.pos
    readonly property real prog: media.scrubbing ? media.scrubFrac : media.len > 0 ? Math.max(0, Math.min(1, media.pos / media.len)) : 0

    function seekTo(sec) {                   // seek and move the clock at once, not on the player's next report
        if (!(media.len > 0) || !Number.isFinite(sec)) return
        const t = Math.max(0, Math.min(media.len, sec))
        MprisService.seekTo(t)
        media._basePos = t; media._baseAt = Date.now(); media._seekAt = media._baseAt; media.pos = t
    }
    function resync() {
        // just after a local seek the player may still report the old spot: keep the target until it catches up
        if (Date.now() - media._seekAt < 1500 && Math.abs(MprisService.position - media.pos) > 2) return
        media._basePos = MprisService.position
        media._baseAt = Date.now()
        if (!media.host.ticking) media.pos = media._basePos
    }
    function advance() {                     // one frame
        const p = MprisService.playing ? media._basePos + (Date.now() - media._baseAt) / 1000 : media._basePos
        media.pos = media.len > 0 ? Math.min(media.len, p) : p
    }
    Connections {
        target: MprisService
        function onPositionChanged() { media.resync() }
        function onPlayingChanged() { media.resync() }
        function onTitleChanged() { media._seekAt = 0; media.resync() }
    }

    // ── holds ──
    // a cover that is only late (the player's file is still being written) shouldn't wake MPD: wait a moment
    readonly property bool coverless: media.host.active && MpdService.isMpd && !MprisService.ownArt
    property bool coverHeld: false
    onCoverlessChanged: if (!media.coverless) media.coverHeld = false
    Timer { running: media.coverless && !media.coverHeld; interval: 1500; onTriggered: media.coverHeld = true }

    UsersDemand { service: MprisService; active: media.host.active }
    UsersDemand { service: LyricsService; active: media.host.barOpen }
    UsersDemand { service: MpdService; active: media.host.barOpen || media.coverHeld }
    readonly property bool specWant: media.host.barOpen && MprisService.playing
    property bool _specHeld: false
    function holdSpec(on) {
        if (on === media._specHeld) return
        media._specHeld = on
        AudioService.spectrumUsers = Math.max(0, AudioService.spectrumUsers + (on ? 1 : -1))
    }
    onSpecWantChanged: media.holdSpec(media.specWant)
    Component.onCompleted: { media.holdSpec(media.specWant); media.resync() }
    Component.onDestruction: media.holdSpec(false)
}
