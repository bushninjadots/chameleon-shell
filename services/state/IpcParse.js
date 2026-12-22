.pragma library
// IpcParse — turns IPC text (shell.qml's IpcHandler, setup import) into values: { value } or { error: "ERR: ..." }.
// Shape and type only; whether a value is allowed at a state path is StateValidator.js's job.

// `dnd on|off|toggle` (also 1/0/true/false); anything else is an error and leaves DND alone
function parseDnd(state) {
    var s = String(state || "").toLowerCase()
    if (s === "toggle") return { value: "toggle" }
    if (s === "on" || s === "1" || s === "true") return { value: true }
    if (s === "off" || s === "0" || s === "false") return { value: false }
    return { error: "ERR: dnd expects on|off|toggle, got " + JSON.stringify(String(state)) }
}

// ── IPC payload decoding ──
// set: JSON, or a bare word (letters, digits, . _ - : /) kept as a string, so `set layout bars.top.shape notch`,
// `set layout clockFormat HH:mm` and `set layout clockTimezone Europe/Madrid` all work unquoted.
function parseSetArg(text) {
    try { return { value: JSON.parse(text) } } catch (e) {}
    if (/^[A-Za-z][A-Za-z0-9._:\/-]*$/.test(String(text))) return { value: String(text) }
    return { error: "ERR: invalid JSON payload" }
}
// setb64: strict base64 → UTF-8 → JSON; no Qt.atob (deprecated, and it logs a WARN on every call)
function parseB64Arg(b64) {
    var s = String(b64 || "").replace(/\s+/g, "")
    if (s.length === 0 || s.length % 4 !== 0 || !/^[A-Za-z0-9+/]*={0,2}$/.test(s)) return { error: "ERR: invalid base64 payload" }
    var abc = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/", pct = ""
    for (var i = 0; i < s.length; i += 4) {
        var n = 0, pad = 0
        for (var j = 0; j < 4; j++) {
            var c = s.charAt(i + j)
            if (c === "=") { pad++; n <<= 6 } else n = (n << 6) | abc.indexOf(c)
        }
        var bytes = [(n >> 16) & 255, (n >> 8) & 255, n & 255].slice(0, 3 - pad)
        for (var b = 0; b < bytes.length; b++) pct += "%" + (bytes[b] < 16 ? "0" : "") + bytes[b].toString(16)
    }
    var text
    try { text = decodeURIComponent(pct) } catch (e) { return { error: "ERR: base64 payload is not valid UTF-8" } }
    try { return { value: JSON.parse(text) } } catch (e) { return { error: "ERR: invalid JSON payload" } }
}

function parseHyprOption(option, raw) {
    const text = raw.trim()
    switch (option) {
    case "general:gaps_in":
    case "general:gaps_out":
        if (/^\d{1,3}(?: +\d{1,3}){0,3}$/.test(text)) {
            const gaps = text.split(/ +/).map(Number)
            if (gaps.every(n => n <= 200))
                return { value: gaps.length === 1 ? gaps[0] : gaps.join(" ") }
        }
        break
    case "general:border_size":
    case "decoration:rounding":
    case "decoration:blur:size":
    case "decoration:blur:passes":
    case "misc:vrr": {
        const limits = { "general:border_size": 16, "decoration:rounding": 100,
            "decoration:blur:size": 18, "decoration:blur:passes": 8, "misc:vrr": 2 }
        if (/^\d{1,3}$/.test(text) && Number(text) <= limits[option]) return { value: Number(text) }
        break
    }
    case "decoration:active_opacity":
    case "decoration:inactive_opacity":
    case "decoration:dim_strength":
        if (/^(?:\d+(?:\.\d+)?|\.\d+)$/.test(text) && Number(text) <= 1)
            return { value: Number(text) }
        break
    case "decoration:blur:enabled":
    case "decoration:shadow:enabled":
    case "decoration:dim_inactive":
    case "animations:enabled":
        if (text === "true" || text === "1") return { value: true }
        if (text === "false" || text === "0") return { value: false }
        break
    default:
        return { error: "ERR: unsupported Hyprland option" }
    }
    return { error: "ERR: invalid Hyprland option value" }
}
