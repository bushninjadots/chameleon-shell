.pragma library

// HerdrDecision — pure decision prompt extraction and status summary for Smart Agent Hub.

var PROMPT_RE = /\?\s*$|\b(approve|confirm|proceed|permission|allow|choose|select|y\/n|continue\?)\b/i

function extractPending(paragraphs, state) {
    var list = Array.isArray(paragraphs) ? paragraphs : []
    var st = String(state || "")
    var prompt = ""
    for (var i = list.length - 1; i >= 0; i--) {
        var line = String(list[i] || "").trim().replace(/\s+/g, " ")
        if (!line) continue
        if (PROMPT_RE.test(line)) { prompt = line; break }
        if (!prompt && st === "needs") prompt = line
    }
    var pending = Boolean(prompt && (st === "needs" || PROMPT_RE.test(prompt)))
    if (prompt.length > 120) prompt = prompt.slice(0, 117) + "…"
    return { pending: pending, prompt: prompt }
}

function progressSummary(working, waiting, done) {
    var w = Math.max(0, Math.floor(Number(working) || 0))
    var n = Math.max(0, Math.floor(Number(waiting) || 0))
    var d = Math.max(0, Math.floor(Number(done) || 0))
    var parts = []
    if (n > 0) parts.push(n + " WAIT")
    if (w > 0) parts.push(w + " ACT")
    if (d > 0) parts.push(d + " DONE")
    return parts.length ? parts.join(" · ") : "IDLE"
}
