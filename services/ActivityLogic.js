.pragma library

// ActivityLogic — pure state arbitration, Roman formatting, and SVG octagon fallback math.

var ALL_EVENTS = ["music", "notifications", "volume", "charging", "workspace", "herdr", "recording", "timer", "transfer"]

function clamp(v, lo, hi) { return Math.max(lo, Math.min(hi, v)) }

function eventKeyForKind(kind) {
    // Forced context transitions pass through unchanged, independent of the event checklist.
    return kind === "notify" ? "notifications" : kind
}

function _f(n) { return (Math.round(n * 100) / 100).toString() }
function _p(x, y) { return _f(x) + " " + _f(y) }

function toRoman(n) {
    const map = ["", "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"]
    const k = Math.max(1, Math.round(Number(n) || 1))
    return k < map.length ? map[k] : String(k)
}

function fmtTime(sec) {
    const s = Math.max(0, Math.floor(Number(sec) || 0))
    const m = Math.floor(s / 60)
    const r = s % 60
    return m + ":" + (r < 10 ? "0" : "") + r
}

function resolveState(input) {
    const inp = input || {}
    if (inp.expanded) return "expanded"
    const allowed = Array.isArray(inp.events) ? inp.events : ALL_EVENTS
    const has = function (k) { return allowed.indexOf(k) >= 0 }
    const tk = inp.transientKind || ""
    if (tk === "notify" && inp.transientUrgency === "critical" && has("notifications")) return "notify"
    if (tk && (inp.isFocused !== false || inp.hovered)) {
        if (tk === "context") return "context"
        if (tk === "notify" && has("notifications")) return "notify"
        if (tk === "herdr" && has("herdr")) return "herdr"
        if (tk === "timer" && has("timer")) return "timer"
        if (tk === "volume" && has("volume")) return "volume"
        if (tk === "charging" && has("charging")) return "charging"
        if (tk === "workspace" && has("workspace")) return "workspace"
        if (tk === "transfer" && has("transfer")) return "transfer"
        if (tk === "music" && has("music")) return "media"
    }
    if (inp.recording && has("recording") && (inp.isFocused !== false || inp.hovered)) return "recording"
    if (inp.activeTransfer && has("transfer") && (inp.isFocused !== false || inp.hovered)) return "transfer"
    if (inp.visualiser && inp.isFocused !== false) return "media"      // the visualiser stays while music plays, whatever the events list says
    if ((inp.hovered || inp.expandMedia || (inp.lyricsEnabled && inp.hasLyric)) && inp.hasPlayer && inp.playing && has("music")) {
        return "media"
    }
    if (inp.activeTimerText && has("timer") && (inp.isFocused !== false || inp.hovered)) return "timer"
    return "idle"
}

// How much of the pop-up a mode gets. News (a transient) is shown whole. What goes on for a while (a recording, a timer, a
// transfer, a song in the music profile) is announced whole while `fresh`, then shrinks to one quiet line, and leaves
// altogether when the bar's own clock already shows it: a 25 minute timer never hangs over the windows.
function phaseOf(mode, isNews, fresh, clockShows) {
    if (!mode || mode === "idle") return "none"
    if (isNews || fresh || mode === "expanded") return "full"
    if (clockShows && (mode === "recording" || mode === "timer")) return "none"
    return "slim"
}
// the state a transient kind resolves to ("music" shows as media)
function modeOfKind(kind) { return kind === "music" ? "media" : (kind || "") }

// a short event (volume, a cable) must not swallow an alert nobody has read yet: that one comes back afterwards
function comesBack(shown, next) {
    return (shown === "notify" || shown === "herdr") && next !== shown && ["volume", "charging", "context", "music"].indexOf(next) >= 0
}

// "1 h 20 min", "35 min"; "" for nothing worth saying
function spanText(sec, hour, minute) {
    const m = Math.round((Number(sec) || 0) / 60)
    if (m < 1) return ""
    const h = Math.floor(m / 60), r = m % 60
    return h > 0 ? h + " " + hour + (r > 0 ? " " + r + " " + minute : "") : m + " " + minute
}

function pillSize(mode, barH, hasLyric, lyricsEnabled) {
    const bh = Math.max(24, Math.round((Number(barH) || 36) - 8))
    if (mode === "expanded") return { w: 410, h: 152 }
    if (mode === "notify") return { w: 390, h: 66 }
    if (mode === "media") return { w: (lyricsEnabled && hasLyric) ? 400 : 340, h: bh }
    if (mode === "context") return { w: 340, h: bh }
    if (mode === "herdr") return { w: 360, h: bh }
    if (mode === "transfer") return { w: 300, h: bh }
    if (mode === "volume") return { w: 280, h: bh }
    if (mode === "charging") return { w: 250, h: bh }
    if (mode === "timer") return { w: 248, h: bh }
    if (mode === "recording") return { w: 236, h: bh }
    if (mode === "workspace") return { w: 214, h: bh }
    return { w: 168, h: bh }
}

// 4-corner chamfered octagon for the floating island c(10, 10, 10, 10).
function islandPath(w, h, chamfer, inset) {
    if (!(w > 2) || !(h > 2)) return ""
    const s = Number(inset) || 0.5
    const x0 = s, x1 = w - s, y0 = s, y1 = h - s
    const c = clamp(chamfer !== undefined ? Number(chamfer) : 10, 0, Math.min(x1 - x0, y1 - y0) * 0.42)
    return "M " + _p(x0 + c, y0)
        + " L " + _p(x1 - c, y0) + " L " + _p(x1, y0 + c)
        + " L " + _p(x1, y1 - c) + " L " + _p(x1 - c, y1)
        + " L " + _p(x0 + c, y1) + " L " + _p(x0, y1 - c)
        + " L " + _p(x0, y0 + c) + " Z"
}
