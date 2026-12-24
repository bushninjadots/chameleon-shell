pragma Singleton
import QtQuick
import Quickshell

// StepNews — what a stepped border set to "opens by itself" has to say right now (components/StepHost.qml): a new song, a timer
// that starts or is nearly up, a low battery. One line at a time, a few seconds, then it folds. Listens only while a step does.
Singleton {
    id: root
    // The steps that come out (StepHost: show "music" or "open"). Music moves in one step of each bar; news is said by one step of
    // each screen: the first bar (top, bottom, left, right, then the corners), its middle island before the others. A step that
    // was given this on its own (`insists`) always acts.
    property var hosts: []
    readonly property bool on: hosts.some(h => h && h.show === "open")
    function join(host, on) { hosts = hosts.filter(h => h && h !== host).concat(on ? [host] : []) }
    function acts(host) {
        const at = hosts.indexOf(host), rank = h => h.rank * 2 + (h.first ? 0 : 1)
        if (at < 0 || host.insists) return at >= 0
        return !hosts.some((h, i) => h !== host && h.show === host.show && h.screen === host.screen && !h.insists
            && (host.show === "open" || h.barKey === host.barKey) && (rank(h) < rank(host) || rank(h) === rank(host) && i < at))
    }
    property string kind: ""                 // "" = nothing to say | song | timer | warning | sample
    readonly property bool warning: kind === "warning"
    readonly property var timer: {
        let best = null
        if (on) for (const t of TimeService.timers) if (t.pausedLeft === null && (!best || t.endsAt < best.endsAt)) best = t
        return best
    }
    readonly property real timerLeft: timer ? TimeService.timerLeft(timer) : 0
    readonly property string title: kind === "song" ? MprisService.title : kind === "timer" ? (timer && timer.label ? timer.label : qsTr("TIMER"))
        : kind === "warning" ? qsTr("[!] BATTERY") : kind === "sample" ? qsTr("SONG, TIMER OR WARNING") : ""
    readonly property string detail: kind === "song" ? (MprisService.length > 0 ? TimeService.fmt(MprisService.position * 1000) + " / " + TimeService.fmt(MprisService.length * 1000) : MprisService.artist)
        : kind === "timer" ? TimeService.fmtLeft(timerLeft) : kind === "warning" ? qsTr("%1% LEFT").arg(Math.round(BatteryWatch.pct * 100)) : ""
    // 0..1 along the line, −1 = a plain line
    readonly property real part: kind === "song" ? (MprisService.length > 0 ? MprisService.progress : -1)
        : kind === "timer" ? (timer ? timerLeft / Math.max(1, timer.durationMs) : -1) : kind === "warning" ? BatteryWatch.pct : -1

    // a warning keeps its place until it folds; anything else gives way to what is newer
    function say(what, ms) {
        if (kind === "warning" && fold.running && what !== "warning") return
        kind = what; fold.interval = ms; fold.restart()
    }
    function sample() { if (kind === "") say(MprisService.playing ? "song" : "sample", 3500) }
    Timer { id: fold; onTriggered: root.kind = "" }
    onOnChanged: if (!on) { fold.stop(); kind = "" }
    readonly property bool _song: kind === "song"
    on_SongChanged: MprisService.users += _song ? 1 : -1      // the position is read only while it shows

    property string _track: ""
    readonly property string track: on && MprisService.playing ? MprisService.title + "\n" + MprisService.artist : ""
    onTrackChanged: {
        if (track === "" || track === _track) return
        _track = track
        say("song", 4500)
    }
    readonly property string timerId: timer ? timer.id : ""
    onTimerIdChanged: if (timerId !== "") say("timer", 4000)
    readonly property bool ending: timer !== null && timerLeft > 0 && timerLeft <= 10000
    onEndingChanged: if (ending) say("timer", 11000); else if (kind === "timer" && timer === null) kind = ""
    Connections {
        target: BatteryWatch; enabled: root.on
        function onSentChanged() { if (BatteryWatch.sent < 100) root.say("warning", 9000) }
    }
}
