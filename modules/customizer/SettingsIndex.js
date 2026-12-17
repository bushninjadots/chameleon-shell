.pragma library

// SettingsIndex — the runtime registry behind Ctrl+K. Cards register themselves and their sliders register
// a labelled entry, so the index can never drift from the QML the way a hand-written table would.
// Entries: { tab, section, card, label, kind, keywords, item }

var entries = []

function remove(item) {
    const before = entries.length
    entries = entries.filter(e => e.item && e.item !== item && e.cardItem !== item)
    return before !== entries.length
}

function add(e) {
    if (!e || !e.tab || !e.label || !e.item) return false
    for (var i = 0; i < entries.length; i++) if (entries[i].item === e.item) return false
    entries.push(e)
    return true
}

// the tab chip a registered tab id lives under (sub-tabs keep their old ids)
function tabName(t) {
    if (t === "modules" || t === "bar" || t === "geometry") return "BAR"
    if (t === "theme" || t === "look" || t === "style" || t === "pen") return "STYLE"
    if (t === "hyprland" || t === "hypr" || t === "hud" || t === "frames" || t === "windows") return "WINDOWS"
    if (t === "system") return "SYSTEM"
    return "HOME"
}
function groupOf(e) { return tabName(e.tab) + (e.section ? " › " + String(e.section).toUpperCase() : "") }

// the nearest enclosing SettingsSection id, read at registration
function sectionOf(item) {
    for (var p = item ? item.parent : null; p; p = p.parent) if (typeof p.settingsSection === "string") return p.settingsSection
    return ""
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
    q = String(q || "").slice(0, 256).trim().toLowerCase().replace(/\s+/g, " ")
    if (!q) return []
    var out = []
    var terms = q.split(" ")
    for (var i = 0; i < entries.length; i++) {
        var e = entries[i]
        if (!e.item) continue
        var best = score(q, e.label)
        if (terms.length > 1) {
            var haystack = [e.label, e.card, e.keywords, groupOf(e)].join(" ").toLowerCase()
            if (terms.every(t => haystack.indexOf(t) >= 0)) best = Math.max(best, 500 + terms.filter(t => String(e.label).toLowerCase().indexOf(t) >= 0).length * 60)
        }
        // card names and keywords only count as substrings: fuzzy subsequence there is pure noise.
        // Compare the discounted value: assigning it when it is lower than an already good label score sunk the row.
        if (e.card && String(e.card).toLowerCase().indexOf(q) >= 0) {
            var byCard = score(q, e.card) * 0.8
            if (byCard > best) best = byCard
        }
        if (e.keywords && String(e.keywords).toLowerCase().indexOf(q) >= 0) {
            var byKeys = score(q, e.keywords) * 0.7
            if (byKeys > best) best = byKeys
        }
        if (best > 0) out.push({ entry: e, score: best })
    }
    out.sort(function (a, b) { return b.score - a.score })
    var seen = Object.create(null), res = []
    for (var j = 0; j < out.length && res.length < 8; j++) {
        var e = out[j].entry
        var k = JSON.stringify([e.kind, e.tab, e.section, e.card, e.label])
        if (seen[k]) continue
        seen[k] = true
        res.push(e)
    }
    // grouped by tab + section: groups keep the order of their best hit, hits keep score order inside a group
    var order = [], groups = Object.create(null)
    for (var r = 0; r < res.length; r++) {
        var g = groupOf(res[r])
        if (!groups[g]) { groups[g] = []; order.push(g) }
        groups[g].push(res[r])
    }
    var grouped = []
    for (var o = 0; o < order.length; o++) grouped = grouped.concat(groups[order[o]])
    return grouped
}
