.pragma library
// Flip — the letter-flip ("decode") text kept from the Neon Noir rail: a new value resolves left to right through
// block glyphs over L * 22 + 160 ms; spaces keep their place. Plus the glitch clock's modes. Pure JS
// (tools/flip-check.mjs loads it through vm).

var GLYPHS = "▓▒░<>/\\|#%&*01ABCDEF"

function pad2(n) { n = Math.max(0, Math.floor(Number(n) || 0)); return n < 10 ? "0" + n : String(n) }

function decodeMs(text) { return Math.min(380, String(text || "").length * 22 + 160) }
function decodeFrame(text, t, rnd) {
    var s = String(text || ""), L = s.length, pr = t / decodeMs(s), out = ""
    for (var i = 0; i < L; i++) {
        var ch = s.charAt(i)
        out += (i < pr * L || ch === " ") ? ch : GLYPHS.charAt(Math.floor(rnd() * GLYPHS.length) % GLYPHS.length)
    }
    return out
}

// glitch clock modes: 0 time (HH:MM, ss, YYYY.DOY), 1 uptime, 2 hex epoch
function clockParts(mode, d, uptimeS, twelve) {
    if (mode === 1) {
        var s = Math.max(0, Math.floor(uptimeS || 0))
        return { t: pad2(Math.floor(s / 3600)) + ":" + pad2(Math.floor(s / 60) % 60), s: pad2(s % 60), d: "UPTIME" }
    }
    if (mode === 2) return { t: Math.floor(d.getTime() / 1000).toString(16).toUpperCase(), s: "", d: "EPOCH/16" }
    var doy = Math.floor((d - new Date(d.getFullYear(), 0, 0)) / 864e5), ds = String(doy)
    while (ds.length < 3) ds = "0" + ds
    return { t: pad2(twelve ? (d.getHours() % 12) || 12 : d.getHours()) + ":" + pad2(d.getMinutes()), s: pad2(d.getSeconds()), d: d.getFullYear() + "." + ds }
}
