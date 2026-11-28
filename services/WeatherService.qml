pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// WeatherService — refcounted Open-Meteo weather telemetry (no API key required).
// Polls every 30 min ONLY while `users > 0`; caches atomically to ~/.cache/chameleon/weather.json.
Singleton {
    id: root

    property int users: 0
    property bool loading: false
    property bool loaded: false
    property real temperature: 18
    property real tempHigh: 21
    property real tempLow: 12
    property real windKmh: 8
    property real precipMm: 0
    property int weatherCode: 0
    property double lastFetchMs: 0

    readonly property var wcfg: (ShellState.layout && ShellState.layout.weather) || ({})
    readonly property string city: String(wcfg.city || "TARRAGONA").toUpperCase()
    readonly property real lat: wcfg.lat !== undefined ? Number(wcfg.lat) : 41.1189
    readonly property real lon: wcfg.lon !== undefined ? Number(wcfg.lon) : 1.2445
    readonly property string cachePath: Quickshell.env("HOME") + "/.cache/chameleon/weather.json"

    readonly property string conditionText: {
        const c = weatherCode
        if (c === 0) return "CLEAR"
        if (c <= 3) return "CLOUDY"
        if (c === 45 || c === 48) return "FOG"
        if (c >= 51 && c <= 57) return "DRIZZLE"
        if (c >= 61 && c <= 67) return "RAIN"
        if (c >= 71 && c <= 77) return "SNOW"
        if (c >= 80 && c <= 82) return "SHOWERS"
        if (c >= 95) return "STORM"
        return "CLEAR"
    }
    readonly property string conditionGlyph: {
        const c = weatherCode
        if (c === 0) return "☀"
        if (c <= 3) return "⛅"
        if (c === 45 || c === 48) return "≡"
        if (c >= 51 && c <= 67) return "☂"
        if (c >= 71 && c <= 77) return "❄"
        if (c >= 80 && c <= 82) return "☔"
        if (c >= 95) return "⚡"
        return "☀"
    }

    function _applyJson(obj) {
        if (!obj || typeof obj !== "object") return
        const cur = obj.current || {}
        const daily = obj.daily || {}
        if (cur.temperature_2m !== undefined) temperature = Number(cur.temperature_2m)
        if (cur.weather_code !== undefined) weatherCode = Number(cur.weather_code)
        if (cur.wind_speed_10m !== undefined) windKmh = Number(cur.wind_speed_10m)
        if (cur.precipitation !== undefined) precipMm = Number(cur.precipitation)
        if (Array.isArray(daily.temperature_2m_max) && daily.temperature_2m_max.length > 0) tempHigh = Number(daily.temperature_2m_max[0])
        if (Array.isArray(daily.temperature_2m_min) && daily.temperature_2m_min.length > 0) tempLow = Number(daily.temperature_2m_min[0])
        loaded = true
    }

    FileView {
        id: cacheFile
        path: root.cachePath
        printErrors: false
        onLoaded: {
            try {
                const j = JSON.parse(text())
                root._applyJson(j)
            } catch (e) {}
        }
    }

    function refresh(force) {
        if (fetchProc.running) return
        const now = Date.now()
        if (!force && lastFetchMs > 0 && (now - lastFetchMs) < 1800000 && loaded) return
        loading = true
        lastFetchMs = now
        const url = "https://api.open-meteo.com/v1/forecast?latitude=" + lat + "&longitude=" + lon
            + "&current=temperature_2m,weather_code,wind_speed_10m,precipitation"
            + "&daily=temperature_2m_max,temperature_2m_min&forecast_days=1&timezone=auto"
        fetchProc.command = ["sh", "-c",
            'mkdir -p "$(dirname "$2")" && out=$(curl -sS --max-time 8 "$1") && [ -n "$out" ] && printf "%s\n" "$out" > "$2.tmp" && mv "$2.tmp" "$2" && printf "%s" "$out"',
            "sh", url, cachePath]
        fetchProc.running = true
    }

    Process {
        id: fetchProc
        stdout: StdioCollector {
            onStreamFinished: {
                root.loading = false
                if (!text || !text.trim()) return
                try { root._applyJson(JSON.parse(text)) } catch (e) {}
            }
        }
        onExited: root.loading = false
    }

    onUsersChanged: if (users > 0) refresh(false)
    onLatChanged: if (users > 0) refresh(true)
    onLonChanged: if (users > 0) refresh(true)

    Timer {
        interval: 1800000 // 30 minutes
        repeat: true
        running: root.users > 0
        onTriggered: root.refresh(true)
    }
}
