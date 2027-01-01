.pragma library

// LibraryRules — the lists and words of the game library (services/GameLibrary.qml). Pure: tools/game-library-check.mjs.

// what a list from tools/games.py may hold; anything else in the file is dropped
function clean(list) {
    return (Array.isArray(list) ? list : []).filter(function (g) { return g && typeof g.id === "string" && g.id && typeof g.name === "string" && g.name })
}

// Steam, Heroic, Lutris and Anker Launcher also write a desktop entry per game: those are the same game
function isTwin(entry) { return /steam:\/\/rungameid|heroic:\/\/launch|lutris:rungame|faugus-launcher|--launch-game=/.test(String((entry && entry.execString) || "")) }

// the found games plus the installed apps filed under Games, last played first
function merge(found, apps, log) {
    var out = clean(found).slice(), names = {}
    out.forEach(function (g) { names[g.name.toLowerCase()] = true });
    (apps || []).forEach(function (a) {
        if (names[a.name.toLowerCase()] || isTwin(a.entry)) return
        var l = (log || {})["app:" + a.id] || {}
        out.push({ id: "app:" + a.id, app: a.id, name: a.name, source: "App", cover: "", hero: "", shots: [], last: Number(l.last) || 0, secs: 0, installed: true, progress: -1, dir: "" })
    })
    return out.sort(function (a, b) { return b.last - a.last || a.name.localeCompare(b.name) })
}

function rank(name, q) {
    var n = name.toLowerCase(), at = n.indexOf(q)
    if (at === 0) return 4
    if (at > 0) return /[^a-z0-9]/.test(n[at - 1]) ? 3 : 1
    var initials = n.split(/[^a-z0-9]+/).map(function (w) { return w.charAt(0) }).join("")
    return q.length > 1 && initials.indexOf(q) === 0 ? 2 : 0
}

// tab: recent (played, then the rest while few were) | pinned | all; a search looks at every game
function shown(games, tab, query, pins) {
    var q = String(query || "").trim().toLowerCase()
    if (q) return games.map(function (g, i) { return { g: g, i: i, r: rank(g.name, q) } }).filter(function (x) { return x.r > 0 })
        .sort(function (a, b) { return b.r - a.r || a.i - b.i }).map(function (x) { return x.g })
    if (tab === "pinned") return pins.map(function (id) { return games.find(function (g) { return g.id === id }) }).filter(function (g) { return !!g })
    if (tab === "all") return games.slice().sort(function (a, b) { return a.name.localeCompare(b.name) })
    return games.slice(0, 24)
}

// ── Continue playing (the desktop widget) ──
function _ready(g) { return g.installed !== false || g.progress >= 0 }
// the game that stands first: the one that starts, the one that runs, the last one played, or simply the first there is
function lead(games, startId, runId) {
    var byId = function (id) { return id ? games.find(function (g) { return g.id === id }) : null }
    return byId(startId) || byId(runId) || games.find(function (g) { return _ready(g) && g.last > 0 }) || games.find(_ready) || null
}
// and those beside it: recent | pinned | none
function beside(games, leadId, kind, pins) {
    var list = kind === "none" ? [] : kind === "pinned" ? shown(games, "pinned", "", pins) : games
    return list.filter(function (g) { return _ready(g) && g.id !== leadId }).slice(0, 24)
}

function tidyPins(list) { return (Array.isArray(list) ? list : []).filter(function (p, i, a) { return typeof p === "string" && p && a.indexOf(p) === i }).slice(0, 100) }

// ── words ──
function ago(last, now) {
    if (!(last > 0)) return "Not played yet"
    var day = 86400, a = new Date(last * 1000), b = new Date(now * 1000)
    var days = Math.round((Date.UTC(b.getFullYear(), b.getMonth(), b.getDate()) - Date.UTC(a.getFullYear(), a.getMonth(), a.getDate())) / 1000 / day)
    if (days <= 0) return "Played today"
    if (days === 1) return "Played yesterday"
    if (days < 14) return "Played " + days + " days ago"
    if (days < 60) return "Played " + Math.round(days / 7) + " weeks ago"
    if (days < 730) return "Played " + Math.round(days / 30.4) + " months ago"
    return "Played " + Math.floor(days / 365) + " years ago"
}
function total(secs) { return !(secs >= 60) ? "" : secs < 3600 ? Math.round(secs / 60) + " min in total" : Math.round(secs / 3600) + " h in total" }
function clock(secs) {
    var m = Math.max(0, Math.floor(secs / 60)), h = Math.floor(m / 60)
    return h > 0 ? h + ":" + String(m % 60).padStart(2, "0") + " h" : m + " min"
}
function sourceWord(g) { return !g ? "" : g.source === "Folder" ? "Game folder" : g.source === "App" ? "Installed app" : g.source }

// ── windows of the running game: [{ address, class, pid }] ──
function windowsOf(run, windows, isGame) {
    if (!run || !run.id) return []
    var pids = run.pids || [], steam = /^steam:(\d+)$/.exec(run.id)
    var mine = windows.filter(function (w) { return pids.indexOf(w.pid) >= 0 || (steam && String(w.class).toLowerCase() === "steam_app_" + steam[1]) })
    if (mine.length) return mine
    return windows.filter(function (w) { return isGame(w.class) }).slice(0, 1)
}
