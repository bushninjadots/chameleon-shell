pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// ChronoService — reactive Stopwatch + Countdown/Pomodoro Timer singleton.
// Zero idle CPU: internal 100ms tick timer runs ONLY while stopwatch or countdown is actively running.
Singleton {
    id: root

    // ── Stopwatch ──
    property bool swRunning: false
    property real swElapsedMs: 0
    property double _swStartEpoch: 0
    property real _swBaseMs: 0
    property var swLaps: []           // newest first: ["01  00:12.4", ...]

    // ── Countdown / Pomodoro Timer ──
    property bool tmRunning: false
    property real tmDurationMs: 25 * 60 * 1000
    property real tmRemainingMs: 25 * 60 * 1000
    property double _tmEndEpoch: 0
    property bool tmFinished: false
    readonly property real tmProgress: tmDurationMs > 0 ? Math.max(0, Math.min(1, tmRemainingMs / tmDurationMs)) : 0

    readonly property bool anyActive: swRunning || tmRunning

    function swStartPause() {
        if (swRunning) {
            swElapsedMs = _swBaseMs + (Date.now() - _swStartEpoch)
            _swBaseMs = swElapsedMs
            swRunning = false
        } else {
            _swStartEpoch = Date.now()
            swRunning = true
        }
    }

    function swLap() {
        if (swElapsedMs <= 0) return
        const idx = String(swLaps.length + 1).padStart(2, "0")
        const next = [idx + "  " + formatMs(swElapsedMs, true)].concat(swLaps).slice(0, 6)
        swLaps = next
    }

    function swReset() {
        swRunning = false
        swElapsedMs = 0
        _swBaseMs = 0
        swLaps = []
    }

    function tmSetMinutes(mins) {
        const clamped = Math.max(1, Math.min(180, Math.round(Number(mins) || 1)))
        tmRunning = false
        tmFinished = false
        tmDurationMs = clamped * 60 * 1000
        tmRemainingMs = tmDurationMs
    }

    function tmAdjustMinutes(delta) {
        const curMins = Math.max(1, Math.round(tmRemainingMs / 60000))
        tmSetMinutes(curMins + delta)
    }

    function tmStartPause() {
        tmFinished = false
        if (tmRunning) {
            tmRemainingMs = Math.max(0, _tmEndEpoch - Date.now())
            tmRunning = false
        } else {
            if (tmRemainingMs <= 500) tmRemainingMs = tmDurationMs
            _tmEndEpoch = Date.now() + tmRemainingMs
            tmRunning = true
        }
    }

    function tmReset() {
        tmRunning = false
        tmFinished = false
        tmRemainingMs = tmDurationMs
    }

    function formatMs(ms, showTenths) {
        const total = Math.max(0, Math.floor(ms))
        const mins = Math.floor(total / 60000)
        const secs = Math.floor((total % 60000) / 1000)
        const tenths = Math.floor((total % 1000) / 100)
        const base = String(mins).padStart(2, "0") + ":" + String(secs).padStart(2, "0")
        return showTenths ? (base + "." + tenths) : base
    }

    function formatCountdown(ms) {
        const totalSec = Math.max(0, Math.ceil(ms / 1000))
        const hrs = Math.floor(totalSec / 3600)
        const mins = Math.floor((totalSec % 3600) / 60)
        const secs = totalSec % 60
        if (hrs > 0) return String(hrs).padStart(2, "0") + ":" + String(mins).padStart(2, "0")
        return String(mins).padStart(2, "0") + ":" + String(secs).padStart(2, "0")
    }

    // ── Clock timezone (layout.clockTimezone; "" = local system time) ──
    // QML dates are always local, so a zone's UTC offset is asked of tools/tz-offset.sh: on change, then hourly
    // for DST. Local time (the default) runs nothing. An unknown zone falls back to local time.
    readonly property string clockTimezone: ShellState.layout.clockTimezone || ""
    property var tzOffsetMin: null                    // minutes east of UTC for clockTimezone, null = use local
    readonly property bool tzValid: clockTimezone === "" || tzOffsetMin !== null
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

    Timer {
        interval: 100
        repeat: true
        running: root.anyActive
        onTriggered: {
            const now = Date.now()
            if (root.swRunning) {
                root.swElapsedMs = root._swBaseMs + (now - root._swStartEpoch)
            }
            if (root.tmRunning) {
                const rem = root._tmEndEpoch - now
                if (rem <= 0) {
                    root.tmRemainingMs = 0
                    root.tmRunning = false
                    root.tmFinished = true
                    Quickshell.execDetached(["notify-send", "-u", "critical", "-a", "CHAMELEON CHRONO", "TIMER COMPLETE", "Countdown reached 00:00"])
                } else {
                    root.tmRemainingMs = rem
                }
            }
        }
    }
}
