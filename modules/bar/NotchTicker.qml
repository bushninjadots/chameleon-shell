pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import "./NotchFit.js" as NotchFit

// NotchTicker — one line of text in the bar's first notch bay.
//  • Events (a new notification, a song change) open it for notchMotion.peekHoldMs, then it folds.
//  • Lyrics (opt-in) are a steady strip: it opens once synced lyrics are playing, stays open between lines and only
//    swaps the text, and folds after a pause/skip grace. An event during the strip replaces the line briefly.
// The line gets its own band below the bay's resting depth; the width only grows while open, so nothing twitches.
// For the kinds it shows, the full event peek is skipped (NotchMotionHost). Works with any notch behavior.
// Settings: bars.<id>.notchMotion.ticker { notifications, music, lyrics, style: fade|type|roll }. Click: notification → drawer.
Item {
    id: tk
    required property var bar
    required property Item hostBox
    anchors.fill: parent

    readonly property var cfg: (bar && bar.nmCfg && bar.nmCfg.ticker) || ({})
    readonly property bool onNotif: cfg.notifications !== false
    readonly property bool onMusic: cfg.music !== false
    readonly property bool onLyrics: cfg.lyrics === true                     // opt-in: fetches from LRCLIB
    readonly property string style: ["fade", "type", "roll"].indexOf(cfg.style) >= 0 ? cfg.style : "fade"
    readonly property bool hasBay: Boolean(bar && bar.baseNotches && bar.baseNotches.length > 0)
    readonly property bool armed: hasBay && (onNotif || onMusic || onLyrics)
    function handles(kind) { return armed && ((kind === "notifications" && onNotif) || (kind === "music" && onMusic)) }

    // ── what is shown ────────────────────────────────────────────────────
    property string kind: ""
    property string lead: ""
    property string line: ""
    property bool eventShown: false        // a notification / song note is up (timed)
    property bool session: false           // the steady lyrics strip is up
    readonly property bool open: eventShown || session
    property real p: open ? 1 : 0
    Behavior on p { NumberAnimation { duration: Theme.animMs(220); easing.type: Easing.OutCubic } }

    // ── geometry ─────────────────────────────────────────────────────────
    readonly property real lineH: Math.ceil(lineMetrics.height) + 2
    readonly property real bandPad: 5
    readonly property real extraDepth: lineH + 2 * bandPad                 // the line's own band, not a sliver
    readonly property var restBay: hasBay ? NotchFit.bay(bar.baseNotches[0], hostBox.width) : null
    readonly property real sidePad: 14
    readonly property real maxW: Math.min(460, hostBox.width * 0.45)
    readonly property real leadW: lead !== "" ? Math.min(leadMetrics.advanceWidth, 140) + 8 : 0
    readonly property real textW: 10 + leadW + lineMetrics.advanceWidth + (style === "type" ? 4 : 0)
    // lyrics (and songs while lyrics are on) use the full strip width so the bay never resizes per line
    readonly property bool wide: session || kind === "lyrics" || (wantLyrics && MprisService.playing)
    property real stickyW: 0               // grows while open, resets when folded
    readonly property real lineW: wide ? maxW : Math.min(maxW, Math.max(stickyW, textW))
    readonly property real needW: restBay ? lineW + 2 * (restBay.slope + restBay.radius + sidePad) : 0
    readonly property var tick: p > 0.001 ? ({ p: p, depth: extraDepth, width: needW }) : null
    onOpenChanged: if (!open) stickyW = 0

    TextMetrics { id: lineMetrics; text: tk.line || "Ag"; font: lineText.font }
    TextMetrics { id: leadMetrics; text: tk.lead; font: leadText.font }

    property bool _ready: false
    Timer { interval: 1500; running: true; onTriggered: { tk._ready = true; tk.updateSession() } }
    Timer {
        id: hold
        interval: tk.bar ? tk.bar.nmHoldMs : 3000
        onTriggered: {
            if (tapZone.hovered) { restart(); return }
            tk.eventShown = false
            if (tk.session) tk.presentLyric()
        }
    }

    function present(k, lead, line) {
        prevLine = open ? tk.line : ""
        kind = k; tk.lead = lead || ""; tk.line = line
        stickyW = Math.max(open ? stickyW : 0, Math.min(maxW, textW))
        restartStyle()
    }
    function show(k, lead, line) {
        if (!handles(k) || !_ready || Ui.editMode || !line) return
        present(k, lead, line)
        eventShown = true
        hold.restart()
    }
    function presentLyric() { present("lyrics", "", LyricsService.current || "♪") }

    // TYPE: one character per keystroke tick; ROLL: the old line leaves upward as the new one rises. Reduced motion: whole line.
    property string prevLine: ""
    property int typed: 0
    function restartStyle() {
        const still = Theme.reducedMotion
        typed = style === "type" && !still ? 0 : line.length
        if (typed < line.length) typer.restart(); else typer.stop()
        if (style === "roll" && !still && prevLine && prevLine !== line) rollAnim.restart()
    }
    Timer {
        id: typer
        interval: Math.max(14, Math.min(34, 900 / Math.max(1, tk.line.length)))   // long lines type faster, done within ~1 s
        repeat: true
        onTriggered: {
            if (!box.visible || Theme.reducedMotion) tk.typed = tk.line.length
            else tk.typed = Math.min(tk.line.length, tk.typed + 1)
            if (tk.typed >= tk.line.length) stop()
        }
    }
    onArmedChanged: if (!armed) { eventShown = false; session = false }

    // ── lyrics strip ─────────────────────────────────────────────────────
    property bool _lyricsHeld: false
    readonly property bool wantLyrics: armed && onLyrics
    function syncLyrics() {
        if (wantLyrics === _lyricsHeld) return
        _lyricsHeld = wantLyrics
        LyricsService.users = Math.max(0, LyricsService.users + (wantLyrics ? 1 : -1))
    }
    onWantLyricsChanged: syncLyrics()
    Component.onCompleted: syncLyrics()
    Component.onDestruction: if (_lyricsHeld) LyricsService.users = Math.max(0, LyricsService.users - 1)

    readonly property bool lyricsLive: wantLyrics && MprisService.playing && LyricsService.synced.length > 0 && !Ui.editMode
    onLyricsLiveChanged: sessionGate.restart()
    // opening waits a beat (a track that starts and stops at once never opens); closing waits out a skip or short pause
    Timer { id: sessionGate; interval: tk.lyricsLive ? 800 : 2500; onTriggered: tk.updateSession() }
    function updateSession() {
        const want = lyricsLive && _ready
        if (want === session) return
        session = want
        if (session && !eventShown) presentLyric()
    }
    Connections {
        target: LyricsService
        enabled: tk.session
        function onCurrentChanged() { if (!tk.eventShown) tk.presentLyric() }
    }

    // a new notification is the newest snapshot with an id we haven't shown (replacements reuse the id: no re-peek)
    property var _lastNotif: undefined
    Connections {
        target: NotificationService
        function onNotificationsChanged() {
            const n = (NotificationService.notifications || [])[0]
            if (!n || n.id === tk._lastNotif) return
            tk._lastNotif = n.id
            if (n.dismissed || NotificationService.dnd || Ui.notificationsOpen) return
            tk.show("notifications", n.appName, n.summary || String(n.body || "").replace(/<[^>]*>/g, ""))
        }
    }
    // song change: title and artist arrive as separate property updates, so settle them before showing
    property string _lastSong: ""
    Connections {
        target: MprisService
        function onTitleChanged() { songSettle.restart() }
        function onArtistChanged() { if (songSettle.running) songSettle.restart() }
    }
    Timer {
        id: songSettle
        interval: 300
        onTriggered: {
            const title = MprisService.activePlayer ? (MprisService.activePlayer.trackTitle || "") : ""
            if (!title) return
            const key = title + "\n" + MprisService.artist
            if (key === tk._lastSong) return
            tk._lastSong = key
            tk.show("music", MprisService.artist, title)
        }
    }

    // ── the line, in its own band below the resting bay (shoulder-safe) ───
    readonly property var liveBay: hasBay && bar.notchList.length > 0 ? NotchFit.bay(bar.notchList[0], hostBox.width) : null
    readonly property real bandDepth: liveBay && restBay ? Math.max(0, liveBay.depth - restBay.depth) : 0
    readonly property real inset: liveBay ? liveBay.slope + liveBay.radius + sidePad : 0
    readonly property bool covered: bar.notchProgress > 0.5
        && (bar.nmModules.length > 0 || (hasBay && Array.isArray(bar.baseNotches[0].modules) && bar.baseNotches[0].modules.length > 0))

    Item {
        id: box
        visible: tk.p > 0.01 && !tk.covered && tk.liveBay !== null && width > 24 && tk.bandDepth >= tk.lineH * 0.6
        x: tk.liveBay ? tk.liveBay.x0 + tk.inset : 0
        width: tk.liveBay ? Math.max(0, tk.liveBay.x1 - tk.liveBay.x0 - 2 * tk.inset) : 0
        height: tk.lineH
        y: !tk.restBay ? 0 : tk.bar.isBottom
            ? Math.max(0, (tk.bandDepth - tk.lineH) / 2)
            : tk.bar.barH + tk.restBay.depth + Math.max(0, (tk.bandDepth - tk.lineH) / 2)
        opacity: Math.max(0, Math.min(1, (tk.p - 0.5) / 0.5))
        Accessible.role: tk.kind === "notifications" ? Accessible.Button : Accessible.StaticText
        Accessible.name: (tk.kind === "music" ? "Now playing: " : tk.kind === "lyrics" ? "Lyric: " : "Notification: ")
                         + (tk.lead ? tk.lead + ", " : "") + tk.line

        Row {
            id: row
            anchors.centerIn: parent
            spacing: 8
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 4; height: 4
                radius: tk.kind === "notifications" ? 0 : 2
                color: Theme.textSecondary
            }
            Text {
                id: leadText
                anchors.verticalCenter: parent.verticalCenter
                visible: tk.lead !== ""
                width: Math.min(implicitWidth, 140)
                text: tk.lead
                textFormat: Text.PlainText
                elide: Text.ElideRight
                color: Theme.textSecondary
                font.family: Theme.font
                font.pixelSize: Theme.sizeSm
            }
            // FADE shows the line whole, TYPE types it out with a caret, ROLL scrolls it up like a teleprompter
            Item {
                id: lineBox
                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(0, Math.min(lineMetrics.advanceWidth + (tk.style === "type" ? 4 : 0),
                                            box.width - 12 - (leadText.visible ? leadText.width + 8 : 0)))
                height: tk.lineH
                clip: tk.style === "roll"
                Text {
                    id: lineText
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width
                    text: tk.style === "type" ? tk.line.slice(0, tk.typed) : tk.line
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    color: Theme.text
                    font.family: Theme.font
                    font.italic: tk.kind === "lyrics"
                    font.pixelSize: Theme.sizeSm
                    transform: Translate { id: inShift }
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width
                    visible: rollAnim.running
                    text: tk.prevLine
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    color: Theme.textSecondary
                    font: lineText.font
                    transform: Translate { id: outShift }
                }
                Rectangle {
                    x: Math.min(lineText.contentWidth + 1, parent.width - 2)
                    anchors.verticalCenter: parent.verticalCenter
                    width: 2; height: Math.round(tk.lineH * 0.7)
                    color: Theme.text
                    visible: typer.running
                }
                ParallelAnimation {
                    id: rollAnim
                    NumberAnimation { target: inShift; property: "y"; from: tk.lineH; to: 0; duration: Theme.animMs(240); easing.type: Easing.OutCubic }
                    NumberAnimation { target: outShift; property: "y"; from: 0; to: -tk.lineH; duration: Theme.animMs(240); easing.type: Easing.InCubic }
                }
            }
        }
        HoverHandler { id: tapZone }
        TapHandler {
            onTapped: {
                if (tk.kind === "notifications") Ui.notificationsOpen = true
                if (tk.eventShown) { tk.eventShown = false; if (tk.session) tk.presentLyric() }
            }
        }
    }
}
