pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import "./NotchFit.js" as NotchFit

// NotchTicker — one line of text in the bar's first notch bay.
//  • Events (a new notification that is one line, a song change) open it for notchMotion.peekHoldMs, then it folds.
//  • Lyrics (opt-in) are a steady strip: it opens once synced lyrics are playing, stays open between lines and only
//    swaps the text, and folds after a pause/skip grace. An event during the strip replaces the line briefly.
// The line gets its own band below the bay's resting depth; the width only grows while open, so nothing twitches.
// For the kinds it shows, the full event peek is skipped (NotchMotionHost). Works with any notch behavior.
// Settings: bars.<id>.notchMotion.ticker { notifications, music, lyrics, style: fade|type|roll }. Click: notification → drawer.
Item {
    id: tk
    required property var bar
    required property Item hostBox
    property var activity: null            // NotchActivity: takes alerts and songs over while the activity pill is on
    anchors.fill: parent

    readonly property var cfg: (bar && bar.nmCfg && bar.nmCfg.ticker) || ({})
    readonly property bool onNotif: cfg.notifications !== false && !(bar?.isBottom && Ui.topTickerNotif > 0) && !(activity && activity.handles("notifications"))
    readonly property bool onMusic: cfg.music !== false && !(bar?.isBottom && Ui.topTickerMusic > 0) && !(activity && activity.handles("music")) && ContextProfile.allows("music", "")
    readonly property bool onLyrics: (cfg.lyrics === true || Boolean(activity && activity.armed && ActivityService.lyricsEnabled)) && !ContextProfile.lowMotion && ContextProfile.allows("music", "")
    readonly property string style: ["fade", "type", "roll"].indexOf(cfg.style) >= 0 ? cfg.style : "fade"
    readonly property bool hasBay: Boolean(bar && bar.baseNotches && bar.baseNotches.length > 0)
    readonly property bool armed: hasBay && (onNotif || onMusic || onLyrics)
    function handles(kind) { return armed && ((kind === "notifications" && onNotif) || (kind === "music" && onMusic)) }

    // ── what is shown ────────────────────────────────────────────────────
    property string kind: ""
    property string lead: ""
    property string line: ""
    property bool urgent: false
    property bool eventShown: false        // a notification / song note is up (timed)
    property bool session: false           // the steady lyrics strip is up
    readonly property bool open: eventShown || session
    property real p: open ? 1 : 0
    Behavior on p { NumberAnimation { duration: tk.open ? Theme.animPanel : Theme.animQuick; easing.type: tk.open ? Easing.OutCubic : Easing.InCubic } }

    // ── geometry ─────────────────────────────────────────────────────────
    readonly property bool hasBayMods: Boolean(bar && (bar.nmModules.length > 0
        || (hasBay && Array.isArray(bar.baseNotches[0].modules) && bar.baseNotches[0].modules.length > 0)))
    readonly property var restBay: hasBay ? NotchFit.bay(bar.baseNotches[0], hostBox.width) : null
    readonly property var motionBay: hasBay && bar.motionNotchList && bar.motionNotchList.length > 0
        ? NotchFit.bay(bar.motionNotchList[0], hostBox.width) : restBay
    readonly property real curBaseDepth: motionBay ? motionBay.depth : (restBay ? restBay.depth : 0)
    readonly property bool restOccupied: restBay !== null && (hasBayMods ? restBay.depth >= 12 : restBay.depth >= 4)
    readonly property bool bayShowsMods: hasBayMods && curBaseDepth >= 12
    readonly property real occDepth: bayShowsMods ? curBaseDepth
        : (restOccupied && restBay ? Math.min(restBay.depth, Math.max(4, Math.round(restBay.depth * 0.42))) : 0)
    readonly property real lineH: Math.ceil(Math.max(lineMetrics.height, lineText.implicitHeight)) + 2
    readonly property real bandPad: 4
    readonly property real extraDepth: lineH + 2 * bandPad                 // the line's own band, not a sliver
    readonly property real wantTotalDepth: occDepth + extraDepth
    readonly property real maxExtraDepth: extraDepth
    readonly property real sidePad: 12
    readonly property real restInnerW: restBay ? Math.max(0, restBay.width - 2 * (restBay.slope + restBay.radius + sidePad)) : 0
    readonly property real maxW: Math.min(Math.max(360, restInnerW), Math.max(160, hostBox.width * 0.38))
    readonly property real leadW: lead !== "" ? Math.min(leadMetrics.advanceWidth, 140) + 8 : 0
    readonly property real badgeExtra: (kind === "notifications" && urgent) ? 14 : (kind === "music" || kind === "lyrics") ? 8 : 0
    readonly property real measuredLineW: Math.ceil(Math.max(lineMetrics.advanceWidth, lineMetrics.boundingRect.width)) + (kind === "lyrics" ? 4 : 0)
    readonly property real textW: 12 + badgeExtra + leadW + measuredLineW + (style === "type" ? 4 : 0)
    // lyrics (and songs while lyrics are on) use the full strip width so the bay never resizes per line
    readonly property bool wide: session || kind === "lyrics" || (wantLyrics && MprisService.playing)
    property real stickyW: 0               // grows while open, resets when folded
    readonly property real lineW: wide ? maxW : Math.min(maxW, Math.max(stickyW, textW))
    readonly property real rawNeedW: restBay ? lineW + 2 * (restBay.slope + restBay.radius + sidePad) : 0
    readonly property real needW: Math.min(hostBox.width * 0.44, rawNeedW)
    readonly property var tick: p > 0.001 ? ({ p: p, depth: extraDepth, totalDepth: wantTotalDepth, width: needW }) : null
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

    function present(k, lead, line, isUrgent) {
        prevLine = open ? tk.line : ""
        kind = k; tk.lead = lead || ""; tk.line = line; urgent = Boolean(isUrgent)
        stickyW = Math.max(open ? stickyW : 0, Math.min(maxW, textW))
        restartStyle()
    }
    function show(k, lead, line, isUrgent) {
        if (!handles(k) || !_ready || Ui.editMode || !line) return
        present(k, lead, line, isUrgent)
        eventShown = true
        hold.restart()
    }
    function presentLyric() { present("lyrics", "", LyricsService.current || "♪", false) }

    // TYPE: one character per keystroke tick; ROLL: the old line leaves upward as the new one rises. Reduced motion: whole line.
    property string prevLine: ""
    property int typed: 0
    function restartStyle() {
        const still = Theme.reducedMotion
        rollAnim.stop(); fadeSwapAnim.stop(); inShift.y = 0; lineText.opacity = 1
        typed = style === "type" && !still ? 0 : line.length
        typeFrom = Date.now()
        if (typed < line.length) typer.restart(); else typer.stop()
        if (style === "roll" && !still && prevLine && prevLine !== line) rollAnim.restart()
        else if (style === "fade" && !still && prevLine && prevLine !== line) fadeSwapAnim.restart()
    }
    // typed by the clock, not by ticks: a sung line is whole within 300 ms however busy the shell is, or it trails the voice
    property double typeFrom: 0
    readonly property int typeMs: kind === "lyrics" ? 300 : Math.max(17 * line.length, Math.min(34 * line.length, 900))
    Timer {
        id: typer
        interval: Math.max(17, Math.min(34, tk.typeMs / Math.max(1, tk.line.length)))   // >=17ms avoids 60Hz jitter
        repeat: true
        onTriggered: {
            if (!box.visible || Theme.reducedMotion) tk.typed = tk.line.length
            else tk.typed = Math.min(tk.line.length, Math.max(tk.typed, Math.ceil(tk.line.length * (Date.now() - tk.typeFrom) / tk.typeMs)))
            if (tk.typed >= tk.line.length) stop()
        }
    }
    onArmedChanged: if (!armed) { eventShown = false; session = false }

    // ── lyrics strip ─────────────────────────────────────────────────────
    property bool _notifOwned: false
    readonly property bool wantNotifOwner: hasBay && onNotif
    function syncNotifOwner() {
        if (wantNotifOwner === _notifOwned) return
        _notifOwned = wantNotifOwner
        Ui.notchTickerNotifUsers = Math.max(0, Ui.notchTickerNotifUsers + (wantNotifOwner ? 1 : -1))
    }
    onWantNotifOwnerChanged: syncNotifOwner()
    // a notch at the top says what it tells, so that one at the bottom leaves it out
    readonly property bool tellsNotif: hasBay && !bar.isBottom && onNotif
    readonly property bool tellsMusic: hasBay && !bar.isBottom && onMusic
    property int _toldNotif: 0
    property int _toldMusic: 0
    function tell(notif, music) {
        if (notif !== _toldNotif) { Ui.topTickerNotif += notif - _toldNotif; _toldNotif = notif }
        if (music !== _toldMusic) { Ui.topTickerMusic += music - _toldMusic; _toldMusic = music }
    }
    onTellsNotifChanged: tell(tellsNotif ? 1 : 0, _toldMusic)
    onTellsMusicChanged: tell(_toldNotif, tellsMusic ? 1 : 0)
    property bool _lyricsHeld: false
    readonly property bool wantLyrics: armed && onLyrics
    function syncLyrics() {
        if (wantLyrics === _lyricsHeld) return
        _lyricsHeld = wantLyrics
        LyricsService.users = Math.max(0, LyricsService.users + (wantLyrics ? 1 : -1))
    }
    onWantLyricsChanged: syncLyrics()
    Component.onCompleted: { syncLyrics(); syncNotifOwner(); tell(tellsNotif ? 1 : 0, tellsMusic ? 1 : 0) }
    Component.onDestruction: {
        tell(0, 0)
        if (_lyricsHeld) LyricsService.users = Math.max(0, LyricsService.users - 1)
        if (_notifOwned) Ui.notchTickerNotifUsers = Math.max(0, Ui.notchTickerNotifUsers - 1)
    }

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
            if (!n.toastActive || n.dismissed || Ui.notificationsOpen || !NotificationService.oneLine(n)) return      // with a text or buttons: a card (NotifToasts)
            tk.show("notifications", n.appName, n.summary, n.urgency === "critical")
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
            const title = MprisService.activePlayer && MprisService.activePlayer.trackTitle ? MprisService.title : ""
            if (!title) return
            const key = title + "\n" + MprisService.artist
            if (key === tk._lastSong) return
            tk._lastSong = key
            tk.show("music", MprisService.artist, title)
        }
    }

    // ── the line, in its own band inside the bay (shoulder-safe) ─────────
    readonly property var liveBay: hasBay && bar.notchList.length > 0 ? NotchFit.bay(bar.notchList[0], hostBox.width) : null
    readonly property var band: NotchFit.tickerBand(liveBay, occDepth, lineH, bar ? bar.barH : 34, sidePad, Boolean(bar && bar.isBottom))
    readonly property real coverFade: 1
    readonly property bool covered: Boolean(activity && activity.p > 0.02)

    function activateBox() {
        if (tk.kind === "notifications") Ui.notificationsOpen = true
        else if (tk.kind === "music" || tk.kind === "lyrics") Ui.musicOpen = true
        if (tk.eventShown) { tk.eventShown = false; if (tk.session) tk.presentLyric() }
    }

    Item {
        id: box
        visible: tk.p > 0.01 && !tk.covered && tk.band.visible
        clip: true
        x: tk.band.x
        width: tk.band.width
        height: tk.band.height
        y: tk.band.y
        opacity: Math.max(0, Math.min(1, (tk.p - 0.35) / 0.65)) * tk.coverFade
        activeFocusOnTab: (tk.kind === "notifications" || tk.kind === "music" || tk.kind === "lyrics") && visible
        Accessible.role: (tk.kind === "notifications" || tk.kind === "music" || tk.kind === "lyrics") ? Accessible.Button : Accessible.StaticText
        Accessible.name: (tk.kind === "music" ? "Now playing: " : tk.kind === "lyrics" ? "Lyric: " : "Notification: ")
                         + (tk.lead ? tk.lead + ", " : "") + tk.line
        Accessible.onPressAction: tk.activateBox()
        Keys.onReturnPressed: tk.activateBox()
        Keys.onSpacePressed: tk.activateBox()

        Rectangle {
            anchors { top: parent.top; left: parent.left; right: parent.right; leftMargin: 8; rightMargin: 8 }
            height: 1; opacity: 0.42
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: "transparent" }
                GradientStop { position: 0.5; color: Theme.hairline }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }

        Row {
            id: row
            anchors.centerIn: parent
            spacing: 8
            Text {
                visible: tk.kind === "notifications" && tk.urgent
                anchors.verticalCenter: parent.verticalCenter
                text: "[!]"
                color: Theme.warning
                font.family: Theme.font; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold
            }
            Text {
                visible: tk.kind === "music" || tk.kind === "lyrics"
                anchors.verticalCenter: parent.verticalCenter
                text: "\u266a"
                color: tk.kind === "lyrics" ? Theme.prismPrimary : Theme.signal
                font.family: Theme.font; font.pixelSize: Theme.sizeSm
            }
            Rectangle {
                visible: !(tk.kind === "notifications" && tk.urgent) && tk.kind !== "music" && tk.kind !== "lyrics"
                anchors.verticalCenter: parent.verticalCenter
                width: 4; height: 4; radius: 2
                color: tk.kind === "notifications" ? Theme.signal : Theme.textSecondary
            }
            Text {
                id: leadText
                anchors.verticalCenter: parent.verticalCenter
                visible: tk.lead !== ""
                width: Math.min(implicitWidth, Math.max(0, Math.min(140, box.width * 0.35)))
                text: tk.lead
                textFormat: Text.PlainText
                elide: Text.ElideRight
                color: (tk.kind === "notifications" && tk.urgent) ? Theme.warning : Theme.textSecondary
                font.family: Theme.font
                font.pixelSize: Theme.sizeSm
            }
            // FADE shows the line whole, TYPE types it out with a caret, ROLL scrolls it up like a teleprompter
            Item {
                id: lineBox
                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(0, Math.min(tk.measuredLineW + (tk.style === "type" ? 4 : 0),
                                            box.width - 12 - tk.badgeExtra - (leadText.visible ? leadText.width + 8 : 0)))
                height: tk.lineH
                clip: true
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
                    id: prevLineText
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
                    x: Math.max(0, Math.min(lineText.contentWidth + 1, parent.width - 2))
                    anchors.verticalCenter: parent.verticalCenter
                    width: 2; height: Math.round(tk.lineH * 0.7)
                    color: Theme.text
                    visible: typer.running && parent.width >= 4 && !lineText.truncated
                }
                ParallelAnimation {
                    id: rollAnim
                    NumberAnimation { target: inShift; property: "y"; from: tk.lineH; to: 0; duration: Theme.animMs(220); easing.type: Easing.OutCubic }
                    NumberAnimation { target: outShift; property: "y"; from: 0; to: -tk.lineH; duration: Theme.animMs(220); easing.type: Easing.OutCubic }
                    NumberAnimation { target: lineText; property: "opacity"; from: 0; to: 1; duration: Theme.animMs(180); easing.type: Easing.OutCubic }
                    NumberAnimation { target: prevLineText; property: "opacity"; from: 1; to: 0; duration: Theme.animMs(160); easing.type: Easing.OutCubic }
                }
                NumberAnimation { id: fadeSwapAnim; target: lineText; property: "opacity"; from: 0.25; to: 1.0; duration: Theme.animMs(140); easing.type: Easing.OutCubic }
            }
        }
        HoverHandler { id: tapZone }
        TapHandler { onTapped: tk.activateBox() }
    }
}
