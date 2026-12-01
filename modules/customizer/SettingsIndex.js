.pragma library

// SettingsIndex — the runtime registry behind Ctrl+K. Cards register themselves and their sliders register
// a labelled entry, so the index can never drift from the QML the way a hand-written table would.
// Entries: { tab, card, label, kind, keywords, item }

var entries = []

function add(e) {
    if (!e || !e.tab || !e.label) return
    for (var i = 0; i < entries.length; i++) if (entries[i].item === e.item) return
    entries.push(e)
}

function score(q, s) {
    if (!s) return -1
    s = String(s).toLowerCase()
    if (s === q) return 1200
    if (s.indexOf(q) === 0) return 900 - Math.min(90, s.length - q.length)
    var idx = s.indexOf(q)
    if (idx > 0) return 600 - Math.min(60, idx)
    var qi = 0, last = -2, sc = 0
    for (var i = 0; i < s.length && qi < q.length; i++) {
        if (s[i] === q[qi]) {
            if (i === last + 1) sc += 12
            else if (i === 0 || /[\s\-_.·]/.test(s[i - 1])) sc += 9
            else sc += 2
            last = i; qi++
        }
    }
    return qi === q.length ? 200 + sc - Math.min(80, s.length) : -1
}

function search(q) {
    q = String(q || "").trim().toLowerCase()
    if (!q) return []
    var out = []
    for (var i = 0; i < entries.length; i++) {
        var e = entries[i]
        var best = score(q, e.label)
        // card names and keywords only count as substrings: fuzzy subsequence there is pure noise
        if (e.card && String(e.card).toLowerCase().indexOf(q) >= 0) {
            var byCard = score(q, e.card)
            if (byCard > best) best = byCard * 0.8
        }
        if (e.keywords && String(e.keywords).toLowerCase().indexOf(q) >= 0) {
            var byKeys = score(q, e.keywords)
            if (byKeys > best) best = byKeys * 0.7
        }
        if (best > 0) out.push({ entry: e, score: best })
    }
    out.sort(function (a, b) { return b.score - a.score })
    var seen = {}, res = []
    for (var j = 0; j < out.length && res.length < 8; j++) {
        var e = out[j].entry
        var k = e.kind + "|" + e.tab + "|" + e.card + "|" + e.label
        if (seen[k]) continue
        seen[k] = true
        res.push(e)
    }
    return res
}
