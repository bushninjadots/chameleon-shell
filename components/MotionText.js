.pragma library
// MotionText — pure rules for the round-2 motion ideas (docs/reviews/chameleon-inspiration-brief.md R1, R3, R5).
// Checked by tools/motion-check.mjs. Durations here are design values; QML passes them through Theme.animMs().

var GLYPHS = "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
var KEEP = " /.:[]!-_|·%×"          // separators keep their place so the label's shape reads while it decodes

// R1: per-character stagger, capped so a long label still settles inside ~420 ms
function _stagger(n) { return n > 0 ? Math.min(28, 340 / n) : 0 }
function decodeDurationMs(text) {
    var n = String(text || "").length
    return n ? Math.round(n * _stagger(n) + 80) : 0
}
// the label at time t: characters before the resolve front are final, the rest show random glyphs (rnd() in [0,1))
function decodeFrame(text, t, rnd) {
    var s = String(text || ""), n = s.length, st = _stagger(n), out = ""
    for (var i = 0; i < n; i++) {
        var c = s.charAt(i)
        if (KEEP.indexOf(c) !== -1 || t >= (i + 1) * st + 80 * (i + 1) / n) out += c
        else out += GLYPHS.charAt(Math.floor(rnd() * GLYPHS.length) % GLYPHS.length)
    }
    return out
}

// R3: a highlight travelling from [fromL, fromR] to [toL, toR]: the edge in the travel direction leads, the other trails,
// so the line stretches toward its target and contracts as it lands
function snapEdges(fromL, fromR, toL, toR, base) {
    if (fromL === toL && fromR === toR) return { leftMs: 0, rightMs: 0 }
    var lead = Math.round(base * 0.6)
    return toL > fromL ? { leftMs: base, rightMs: lead } : { leftMs: lead, rightMs: base }
}

// R5: only the row that initiated a connect may display its completion; other rows ignore stale/superseded outcomes.
// nmcli exit code 0 = connected; the active flag arrives later with the next status poll.
function connectOutcomeResult(outcome, requestId, target) {
    if (!outcome || requestId <= 0 || outcome.id !== requestId || outcome.target !== target) return ""
    return outcome.error ? "fail" : "ok"
}
// the row's status chip; result lingers briefly (QML clears it), rest shows LINKED / signal %
function wifiStatus(s) {
    if (s.busy) return { text: "[··]", role: "signal" }
    if (s.result === "ok") return { text: "OK", role: "nominal" }
    if (s.result === "fail") return { text: "[!] FAIL", role: "warning" }
    return s.active ? { text: "Connected", role: "nominal" } : { text: s.signal + "%", role: "secondary" }
}

// R2: which characters roll when a readout changes (clock, VOL %): only digits that changed, and only when the
// string keeps its length (a width change would make the row jump); the stagger grows to the right, so the
// least significant digit lands last, like a mechanical counter
function rollPlan(oldS, newS) {
    var a = String(oldS || ""), b = String(newS || ""), same = a.length === b.length, out = [], k = 0
    for (var i = 0; i < b.length; i++) {
        var c = b.charAt(i), roll = same && c !== a.charAt(i) && /[0-9]/.test(c) && /[0-9]/.test(a.charAt(i))
        out.push({ ch: c, roll: roll, delay: roll ? (k++) * 40 : 0 })
    }
    return out
}
// +1 rolls the new digit up from below (counting up), -1 down from above; compares the digits as one number
function rollDirection(oldS, newS) {
    var a = Number(String(oldS || "").replace(/[^0-9]/g, "")), b = Number(String(newS || "").replace(/[^0-9]/g, ""))
    return b >= a ? 1 : -1
}

// R9: one bright dash running once around a w×h outline. Qt's dashPattern/dashOffset are in stroke-width units;
// the gap is the rest of the perimeter so only one dash is ever on the outline
function lapDash(w, h, seg, stroke) {
    var per = 2 * (Math.max(0, w) + Math.max(0, h)), s = Math.max(0.5, stroke)
    if (per <= 0) return { pattern: [0, 1], travel: 0 }
    var dash = Math.min(seg, per / 4)
    return { pattern: [dash / s, (per - dash) / s], travel: per / s }
}

// R4: a dot-matrix cover over a popup that dissolves row by row from the edge it opened from. Cells inside a cut
// corner (radius or chamfer, `cut` px) are left out so the cover never shows square corners. rnd() adds a little
// per-cell jitter so the sweep reads as pixels, not a wipe. totalMs = when the last cell is gone.
function revealCells(w, h, cell, cut, fromTop, rnd) {
    var cols = Math.ceil(Math.max(0, w) / cell), rows = Math.ceil(Math.max(0, h) / cell), out = []
    if (!cols || !rows) return { cells: out, totalMs: 0 }
    var step = Math.min(18, 220 / rows), fade = 90, jit = 30, maxDelay = 0
    for (var r = 0; r < rows; r++) for (var c = 0; c < cols; c++) {
        var x = c * cell, y = r * cell, x2 = Math.min(w, x + cell), y2 = Math.min(h, y + cell)
        // inside a corner zone: the cell's outer corner is closer to the panel corner than the cut
        var dx = Math.min(x, w - x2), dy = Math.min(y, h - y2)
        if (cut > 0 && dx < cut && dy < cut && dx + dy < cut) continue
        var fromEdge = fromTop ? r : rows - 1 - r
        var d = Math.round(fromEdge * step + rnd() * jit)
        if (d > maxDelay) maxDelay = d
        out.push({ x: x, y: y, w: x2 - x, h: y2 - y, delay: d })
    }
    return { cells: out, totalMs: maxDelay + fade }
}
