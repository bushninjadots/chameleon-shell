.pragma library
// IslandActivity — what the clock island shows beside the time, one thing at a time, by priority:
// a screen recording (when no Record module shows it) > a brief event (charger) > Song ID listening > timers.
// pick(s) -> { kind, text, tone } | null. tone: "live" (signal dot + text), "nominal" (healthy/on), "quiet".

function clock(sec) {
    const s = Math.max(0, Math.floor(Number(sec) || 0))
    const m = Math.floor(s / 60), r = s % 60
    return (m < 10 ? "0" : "") + m + ":" + (r < 10 ? "0" : "") + r
}

function pick(s) {
    s = s || {}
    if (s.recording && !s.recordShown) return { kind: "rec", text: "Recording " + clock(s.recElapsed), tone: "live" }
    if (s.event && s.event.text) return { kind: s.event.kind || "event", text: String(s.event.text), tone: s.event.tone || "quiet" }
    if (s.listening) return { kind: "song", text: "Listening", tone: "quiet" }
    if (s.timerText) return { kind: "timer", text: String(s.timerText), tone: "nominal" }
    return null
}

// the charger event: plugged in reads healthy (nominal), unplugged stays quiet; pct is 0..1 (or < 0 when unknown)
function powerEvent(discharging, pct) {
    const p = Number(pct) >= 0 ? " " + Math.round(Number(pct) * 100) + "%" : ""
    return discharging ? { kind: "power", text: "On battery" + p, tone: "quiet" }
                       : { kind: "power", text: "Charging" + p, tone: "nominal" }
}
