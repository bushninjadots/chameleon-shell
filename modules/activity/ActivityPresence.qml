import QtQuick
import Quickshell
import qs.services
import "../../services/ActivityLogic.js" as AL
import "../../components/FileUrl.js" as FileUrl

// ActivityPresence — what an activity pop-up shows right now, for the notch (bar/NotchActivity), the panel under a bar
// without one (island/ActivityStageBridge) and the pill bars (bar/DynamicPillHost). They draw it with ActivityFace.
//   phase  "full" news, or something that just began · "slim" one line while it goes on · "none"
//   view   what to draw. `shown` keeps the last one, so a closing pop-up does not empty before it has left.
QtObject {
    id: root
    property bool on: true
    property var bar: null
    property bool focusedScreen: true
    property bool hovered: false             // pill bars: the pointer brings the song up
    property bool expanded: false
    property bool lyrics: ActivityService.lyricsEnabled      // the line being sung stays up
    property bool over: false                // a notch: under the pointer the visualiser opens to the whole song
    property bool visual: false              // a notch: the visualiser keeps it open while music plays
    property string away: ""                 // the song it was sent away for
    readonly property bool _plays: visual && MprisService.hasPlayer && MprisService.playing
    property bool _live: false
    property Timer _lull: Timer { interval: 1500; onTriggered: root._live = false }      // a skip is not the end of the music
    function _follow() { if (_plays) { _live = true; _lull.stop() } else if (_live) _lull.restart() }
    on_PlaysChanged: _follow()
    Component.onCompleted: _follow()
    readonly property bool staying: visual && _live && away !== String(MprisService.title)
    // the clock on this bar already shows a running timer or recording beside the time
    property bool clockShows: Boolean(bar && bar.popouts && (bar.popouts.triggers || []).some(t => t.name === "time" && t.item && t.item.visible))

    readonly property var _facts: ({
        events: ActivityService.events, transientUrgency: ActivityService.transientUrgency,
        isFocused: root.focusedScreen, hovered: root.hovered || (root.focusedScreen && ContextProfile.expandMedia), expandMedia: ContextProfile.expandMedia,
        lyricsEnabled: root.lyrics, visualiser: root.staying, hasLyric: Boolean(LyricsService.current),
        hasPlayer: MprisService.hasPlayer, playing: MprisService.playing,
        recording: ActivityService.recording, herdrWaiting: ActivityService.herdrWaiting,
        activeTransfer: Boolean(ActivityService.transferState), activeTimerText: ActivityService.activeTimer ? "on" : ""
    })
    readonly property string news: AL.modeOfKind(ActivityService.transientKind)
    readonly property string steady: on ? AL.resolveState(_facts) : "idle"
    readonly property string mode: !on ? "idle" : AL.resolveState(Object.assign({}, _facts, { expanded: expanded, transientKind: ActivityService.transientKind }))
    readonly property bool isNews: news !== "" && mode === news
    property bool fresh: false
    readonly property string phase: AL.phaseOf(mode, isNews, fresh || (staying && over && mode === "media"), clockShows)
    readonly property var view: phase === "none" || mode === "expanded" ? null : _view(mode, isNews)
    property var shown: null
    onViewChanged: if (view) shown = view

    // announced when it begins, not when the bar is built
    property bool _ready: false
    property Timer _arm: Timer { interval: 1500; running: true; onTriggered: root._ready = true }
    property Timer _fresh: Timer { interval: ActivityService.holdMs; onTriggered: if (ActivityService.holdPaused) restart(); else root.fresh = false }
    onSteadyChanged: {
        fresh = _ready && ["recording", "timer", "transfer"].includes(steady)
        if (fresh) _fresh.restart(); else _fresh.stop()
    }

    // a sender's own picture first (a face, a cover), then its app's icon
    function _picture(n) {
        if (!n) return ""
        if (n.image) return n.image.charAt(0) === "/" ? FileUrl.of(n.image) : n.image
        const i = n.appIcon || ""
        if (i.charAt(0) === "/") return FileUrl.of(i)
        return (i.indexOf("file:") === 0 ? i : i ? Quickshell.iconPath(i, true) : "") || AppCatalog.iconForEntry(AppCatalog.entryForClass(n.desktopEntry || n.appName))
    }
    readonly property var _contexts: ({ gaming: "gamepad", coding: "agents", music: "note", battery: "power", focus: "moon", presentation: "monitor" })
    function _base(o) {
        return Object.assign({ mode: "", icon: "", image: "", tone: "", title: "", sub: "", trail: "", meter: -1, ring: -1, level: -1, more: 0, note: null, urgent: false, playing: false, dim: false }, o)
    }
    function _view(m, isNews) {
        const a = ActivityService, title = a.transientTitle, body = a.transientBody
        if (m === "volume") return _base({ mode: m, icon: a.transientMuted ? "volMute" : "vol", title: a.transientMuted ? qsTr("Muted") : qsTr("Volume"),
            trail: Math.round(a.transientValue * 100) + "%", meter: AL.clamp(a.transientValue, 0, 1), dim: a.transientMuted })
        if (m === "charging") {
            const left = AL.spanText(BatteryWatch.device?.timeToFull, qsTr("h"), qsTr("min")), full = a.transientValue >= 99
            return _base({ mode: m, tone: "nominal", level: AL.clamp(a.transientValue / 100, 0, 1), title: full ? qsTr("Fully charged") : qsTr("Charging"),
                sub: full ? qsTr("Running on the cable") : left ? qsTr("Full in %1").arg(left) : qsTr("Plugged in"), trail: Math.round(a.transientValue) + "%" })
        }
        if (m === "workspace") return _base({ mode: m, icon: "panels", title: qsTr("Workspace %1").arg(a.transientWs) })
        if (m === "notify") {
            const n = a.transientNote, urgent = a.transientUrgency === "critical"
            return _base({ mode: m, icon: "bell", image: _picture(n), note: n, urgent: urgent, tone: urgent ? "warning" : "",
                title: (urgent && !/^\[!\]/.test(title) ? "[!] " : "") + (title || a.transientApp), app: a.transientApp, sub: body || (title ? a.transientApp : ""), more: a.transientMore })
        }
        if (m === "media") {
            const sung = root.lyrics && !isNews ? LyricsService.current || (root.staying && LyricsService.synced.length > 0 ? "♪" : "") : ""
            return _base({ mode: m, icon: "note", image: String(MprisService.hasPlayer ? MprisService.artUrl : ""), playing: MprisService.hasPlayer ? MprisService.playing : true,
                title: sung || (MprisService.hasPlayer && MprisService.title) || title || qsTr("Now playing"),
                sub: sung ? (MprisService.title || "") : ((MprisService.hasPlayer && MprisService.artist) || body), sung: sung !== "" })
        }
        if (m === "herdr") {
            const top = a.topHerdrAgent
            return _base({ mode: m, icon: "agents", title: top?.summary || title || (a.herdrWaiting === 1 ? qsTr("An agent is waiting") : qsTr("%1 agents are waiting").arg(a.herdrWaiting)),
                sub: a.herdrWaiting > 1 ? qsTr("and %1 more waiting for you").arg(a.herdrWaiting - 1) : qsTr("Waiting for your answer"), jump: String(top?.address || "") })
        }
        if (m === "recording") return _base({ mode: m, icon: "record", title: qsTr("Recording the screen"), trail: AL.fmtTime(a.recordingSec) })
        if (m === "timer") {
            const t = a.activeTimer, whole = t ? Number(t.durationMs) || 0 : 0
            return _base({ mode: m, icon: "clock", title: (t && t.label) || title || qsTr("Timer"), sub: whole > 0 ? qsTr("of %1").arg(TimeService.fmt(whole)) : "",
                trail: a.activeTimerText || "0:00", ring: t && whole > 0 ? AL.clamp(TimeService.timerLeft(t) / whole, 0, 1) : -1 })
        }
        if (m === "transfer") {
            const tx = isNews ? null : a.transferState
            if (tx) return _base({ mode: m, icon: "send", title: tx.title, trail: Math.round(tx.progress * 100) + "%", meter: AL.clamp(tx.progress, 0, 1) })
            const failed = a.transientValue < 0
            if (a.transientValue === 0) return _base({ mode: m, icon: "send", title: title, sub: body })
            return _base({ mode: m, icon: failed ? "close" : "check", tone: failed ? "warning" : "nominal", urgent: failed, title: (failed ? "[!] " : "") + (title || (failed ? qsTr("Not sent") : qsTr("Sent"))), sub: body })
        }
        if (m === "context") return _base({ mode: m, icon: _contexts[String(a.transientApp)] || "sun", title: title, sub: body })
        return _base({ mode: m, icon: "bell", title: title, sub: body })
    }
}
