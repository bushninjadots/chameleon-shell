pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// ChronoService — the clock's timezone (layout.clockTimezone). Stopwatch / timers / reminders live in TimeService.
Singleton {
    id: root

    // ── Clock timezone (layout.clockTimezone; "" = local system time) ──
    // QML dates are always local, so a zone's UTC offset is asked of tools/tz-offset.sh: on change, then hourly
    // for DST. Local time (the default) runs nothing. An unknown zone falls back to local time.
    readonly property string clockTimezone: ShellState.layout.clockTimezone || ""
    property var tzOffsetMin: null                    // minutes east of UTC for clockTimezone, null = use local
    readonly property bool tzValid: clockTimezone === "" || tzOffsetMin !== null
    // one source for every clock and date: the user's bar clock format (12 h when it has AP) and English dates,
    // since the shell's copy is English (audit V-6)
    readonly property bool twelveHour: (ShellState.layout.clockFormat || "hh:mm AP").indexOf("AP") >= 0
    readonly property var locale: Qt.locale("en_GB")
    function timeFormat(seconds) { return twelveHour ? (seconds ? "hh:mm:ss AP" : "hh:mm AP") : (seconds ? "HH:mm:ss" : "HH:mm") }
    function zoned(d) {
        if (clockTimezone === "" || tzOffsetMin === null) return d
        return new Date(d.getTime() + (d.getTimezoneOffset() + tzOffsetMin) * 60000)
    }
    // the command is set right before each run: a binding can still hold the previous zone inside this handler
    // a lookup already running is for a zone that may be stale: queue one re-run and drop that result
    property string _tzFor: ""
    property bool _tzAgain: false
    function refreshTz() {
        if (clockTimezone === "") return
        if (tzProc.running) { _tzAgain = true; return }
        _tzFor = clockTimezone
        tzProc.command = [Quickshell.shellDir + "/tools/tz-offset.sh", clockTimezone]
        tzProc.running = true
    }
    onClockTimezoneChanged: { tzOffsetMin = null; refreshTz() }
    Component.onCompleted: refreshTz()
    Process {
        id: tzProc
        stdout: StdioCollector { onStreamFinished: { if (root._tzFor !== root.clockTimezone) return; const n = parseInt(text, 10); root.tzOffsetMin = isNaN(n) ? null : n } }
        onExited: if (root._tzAgain) { root._tzAgain = false; Qt.callLater(root.refreshTz) }
    }
    Timer { interval: 3600000; repeat: true; running: root.clockTimezone !== ""; onTriggered: root.refreshTz() }
}
