pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "weather/WeatherMath.js" as WM

// WeatherService — current weather, the next 12 hours and 7 days from tools/weather.py (Open-Meteo, no key).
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
    readonly property int intervalMs: 30 * 60 * 1000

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
        proc.command = [Quickshell.shellDir + "/tools/weather.py", root.place, root.units, root.tz]
        proc.running = true
    }
    property bool pending: false

    onUsersChanged: if (users > 0 && (lastMs === 0 || Date.now() - lastMs > intervalMs)) refresh()
    onPlaceChanged: if (users > 0) refresh()
    onUnitsChanged: if (users > 0) refresh()

    Timer {
        interval: root.intervalMs
        repeat: true
        running: root.users > 0
        onTriggered: root.refresh()
    }

    Process {
        id: proc
        stdout: StdioCollector {
            onStreamFinished: {
                root.loading = false
                root.lastMs = Date.now()
                root.checked = true
                if (root.pending) { root.pending = false; Qt.callLater(root.refresh) }
                let j = null
                try { j = JSON.parse(text) } catch (e) {}
                if (!j || j.ok !== true) {
                    root.error = j && j.error ? String(j.error) : "no answer from Open-Meteo"
                    if (!root.ok) return          // keep the last good forecast on a failed refresh
                    root.error = "[!] " + root.error + " — showing the last forecast"
                    return
                }
                root.ok = true
                root.error = ""
                root.placeName = String(j.place || "")
                root.current = j.current || {}
                root.hourly = Array.isArray(j.hourly) ? j.hourly : []
                root.daily = Array.isArray(j.daily) ? j.daily : []
            }
        }
    }
}
