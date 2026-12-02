.pragma library

// BentoLogic — pure decisions for the Bento Control Center (docs/superpowers/specs/2026-11-30-bento-control-center-design.md).
// Checked by tools/bento-check.mjs. No QML, no services: callers pass plain values.

var views = ["home", "wifi", "bt", "audio", "agenda", "power", "media"]

// "" (closed) stays ""; a known view passes; anything else opens the home face
// IPC: "" (toggle home) or a known view
function isView(v) { return v === "" || views.indexOf(String(v)) >= 0 }

function normalizeView(v) {
    if (v === undefined || v === null || v === "") return ""
    return views.indexOf(String(v)) >= 0 ? String(v) : "home"
}

// toggle from a trigger: same view again closes, any other view switches to it
function toggleView(current, requested) {
    var want = normalizeView(requested) || "home"
    return normalizeView(current) === want ? "" : want
}

// the panel's one fault line, first fault wins: network, thermal, battery
function faultLine(s) {
    if (s.lastError && String(s.lastError).length > 0) return "[!] " + s.lastError
    if (!s.connected) return "[!] NET // OFFLINE — no active link"
    if (s.cpuTemp > 85) return "[!] THERMAL // " + Math.round(s.cpuTemp) + "°C — throttling likely"
    if (s.battPct >= 0 && s.battPct < 0.15 && !s.charging) return "[!] BAT // " + Math.round(s.battPct * 100) + "% — plug in"
    return ""
}

// the audio view's fault: no PipeWire output sink at all (kept from the retired Mixer drawer)
function audioFault(hasSink) {
    return hasSink ? "" : "[!] AUDIO // NO PIPEWIRE OUTPUT SINK"
}

// the Wi-Fi view's list meta: OFF with the radio off (kept from the retired Connections drawer)
function wifiMeta(wifiOn, count) {
    return wifiOn ? count + " FOUND" : "OFF"
}

var keys = { "1": "toggle-net", "2": "toggle-bt", "3": "toggle-dnd", "4": "toggle-glass",
             "w": "view-wifi", "b": "view-bt", "a": "view-audio", " ": "play-pause" }

function keyAction(key) {
    return keys[String(key || "").toLowerCase()] || ""
}
