pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "weather/WeatherMath.js" as WM

// WeatherService — the current weather, the next 12 hours and 7 days from tools/weather.py (Open-Meteo, no key).
// Place: layout.weather.place ("" = the city of the clock / system timezone); units: layout.weather.units.
// Refcounted like UpdatesService: fetches only while users > 0 (a visible weather module), on the first user and
// every 30 min; a place / units change or refresh() fetches at once. Zero work while nobody shows it.
Singleton {
    id: root

    property int users: 0
    readonly property var cfg: ShellState.layout.weather || {}
    readonly property string place: String(cfg.place || "")
    readonly property string units: cfg.units === "imperial" ? "imperial" : "metric"
    readonly property string tz: String(ShellState.layout.clockTimezone || "")

    property bool ok: false
    property bool checked: false
    property bool loading: false
    property string error: ""
    property double lastMs: 0
    property string placeName: ""
    property var current: ({})
    property var hourly: []
    property var daily: []

    readonly property bool day: current.day !== false
    readonly property string icon: WM.icon(current.code, day)
    readonly property string condition: WM.label(current.code)
    readonly property bool severe: ok && WM.severe(current.code)
    readonly property string tempText: ok ? WM.temp(current.temp) : "--°"
    readonly property var today: daily.length > 0 ? daily[0] : ({})
    readonly property string windUnit: units === "imperial" ? "mph" : "km/h"
    readonly property int intervalMs: Math.round(30 * 60 * 1000 * Math.max(1, ContextProfile.pollScale))
    readonly property string requestKey: JSON.stringify([place, units, tz])
    property string lastKey: "" // last successful payload
    property int requestGeneration: 0
    property string attemptKey: ""
    property double attemptMs: 0
    readonly property int retryMs: Math.round(120000 * Math.max(1, ContextProfile.pollScale))
    readonly property bool stale: ok && error.length > 0

    // pure helpers for the views (one import point)
    function kindIcon(code, isDay) { return WM.icon(code, isDay) }
    function label(code) { return WM.label(code) }
    function temp(v) { return WM.temp(v) }
    function hour(iso) { return WM.hour(iso, false) }
    function clock(iso) { return WM.clock(iso) }
    function dayName(date, i) { return WM.dayName(date, i) }
    function weekSpan() { return WM.weekSpan(daily) }
    function rangeBar(d, span) { return WM.rangeBar(d, span) }
    function uvWord(uv) { return WM.uvWord(uv) }
    function isSevere(code) { return WM.severe(code) }

    function refresh() {
        if (proc.running) { pending = true; return }
        loading = true
        attemptKey = requestKey; attemptMs = Date.now()
        proc.forKey = root.requestKey
        proc.generation = requestGeneration
        proc.payload = ""
        proc.command = [Quickshell.shellDir + "/tools/weather.py", root.place, root.units, root.tz]
        proc.running = true
    }
    property bool pending: false

    onUsersChanged: {
        if (users > 0 && (lastKey !== requestKey || lastMs === 0 || Date.now() - lastMs > intervalMs || error) && (attemptKey !== requestKey || Date.now() - attemptMs >= retryMs)) refresh()
        else if (users <= 0) pending = false
    }
    onRequestKeyChanged: {
        requestGeneration++
        if (lastKey !== requestKey) {
            ok = false; checked = false; error = ""; placeName = ""
            current = ({}); hourly = []; daily = []; lastMs = 0; lastKey = ""
        }
        if (users > 0) refresh()
    }

    Timer {
        interval: root.error ? root.retryMs : root.intervalMs
        repeat: true
        running: root.users > 0
        onTriggered: root.refresh()
    }

    Process {
        id: proc
        property string forKey: ""
        property int generation: -1
        property string payload: ""
        stdout: StdioCollector { onStreamFinished: proc.payload = text }
        onExited: (code, status) => {
            const matches = generation === root.requestGeneration && forKey === root.requestKey
            if (matches) {
                root.checked = true
                let j = null
                try { j = JSON.parse(payload) } catch (e) {}
                if (code === 0 && status === 0 && j && j.ok === true && j.current && typeof j.current === "object" && !Array.isArray(j.current) && Array.isArray(j.hourly) && Array.isArray(j.daily)) {
                    root.lastMs = Date.now(); root.lastKey = forKey
                    root.ok = true; root.error = ""
                    root.placeName = String(j.place || "")
                    root.current = j.current
                    root.hourly = j.hourly; root.daily = j.daily
                } else {
                    const message = j && j.error ? String(j.error) : qsTr("Weather request failed or returned invalid data")
                    console.warn("chameleon: weather:", j && j.detail ? j.detail : message)
                    root.error = root.ok ? "[!] " + message + " — showing the last forecast" : message
                }
            }
            const again = root.pending || !matches
            root.pending = false
            root.loading = again && root.users > 0
            if (root.loading) Qt.callLater(() => { if (root.users > 0) root.refresh(); else root.loading = false })
        }
    }
}
