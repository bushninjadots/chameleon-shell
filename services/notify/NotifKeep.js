.pragma library

// NotifKeep — the notification history as a file, and searching it (NotifStore.qml, modules/NotificationsDrawer.qml). Pure.

var CAP = 50, WIDTH = { appName: 120, summary: 500, body: 2000, appIcon: 500, desktopEntry: 200 }
function str(v, max) { return typeof v === "string" ? v.slice(0, max) : "" }

// What is written: only what a card shows and what a click needs to find the app. Not the picture (it lives in memory), not
// the buttons (their sender is gone after a restart), nothing you took away and nothing its sender marked as passing.
function pack(list) {
    var rows = (Array.isArray(list) ? list : []).filter(function (n) { return n && !n.dismissed && !n.passing }).slice(0, CAP)
    return JSON.stringify({ version: 1, notifications: rows.map(function (n) {
        var row = { urgency: n.urgency, timestamp: n.timestamp, read: n.read === true }
        for (var k in WIDTH) row[k] = str(n[k], WIDTH[k])
        return row
    }) }) + "\n"
}

// Back from the file, newest first; null when it is no history. The numbers count down from -2: a new notification counts up
// from 1, and -1 means "none" to those who remember the last one.
function unpack(text) {
    var d = null
    try { d = JSON.parse(text) } catch (e) { return null }
    if (!d || !Array.isArray(d.notifications)) return null
    return d.notifications.filter(function (n) { return n && typeof n === "object" && isFinite(n.timestamp) && n.timestamp > 0 && (n.summary || n.body) })
        .slice(0, CAP).map(function (n, i) {
            var e = { id: -(i + 2), urgency: ["low", "normal", "critical"].indexOf(n.urgency) >= 0 ? n.urgency : "normal", timestamp: Number(n.timestamp), read: n.read === true,
                actions: [], image: "", pid: 0, hasInlineReply: false, inlineReplyPlaceholder: "", dismissed: false, toastActive: false, passing: false }
            for (var k in WIDTH) e[k] = str(n[k], WIDTH[k])
            return e
        })
}

function plain(s) { return String(s || "").normalize("NFD").replace(/[\u0300-\u036f]/g, "").toLowerCase() }
// every word you typed is somewhere in the sender, the title or the text; capitals and accents don't matter
function matches(n, query) {
    var hay = plain([n.appName, n.summary, n.body].join("\n"))
    return plain(query).split(/\s+/).every(function (w) { return hay.indexOf(w) >= 0 })
}

// how many days ago it came, by the calendar: 0 today, 1 yesterday
function daysAgo(ts, now) {
    var a = new Date(ts), b = new Date(now)
    return Math.round((new Date(b.getFullYear(), b.getMonth(), b.getDate()) - new Date(a.getFullYear(), a.getMonth(), a.getDate())) / 86400000)
}

var BROWSERS = /^(firefox|zen|zen browser|chromium|google-chrome|chrome|brave|brave-browser|vivaldi|librewolf)$/
var WEB_SOURCES = [
    ["github", "GitHub"], ["gitlab", "GitLab"], ["discord", "Discord"], ["slack", "Slack"],
    ["reddit", "Reddit"], ["youtube", "YouTube"], ["twitch", "Twitch"], ["linear", "Linear"],
    ["gmail", "Gmail"], ["outlook", "Outlook"], ["telegram", "Telegram"], ["whatsapp", "WhatsApp"],
    ["signal", "Signal"],
]

// friendly source label: preserves native appName, and extracts known web services when sent by a browser
function sourceOf(n) {
    var raw = String((n && n.appName) || "").trim()
    if (!raw) return "SYSTEM"
    if (BROWSERS.test(plain(raw))) {
        var text = plain([(n && n.summary) || "", (n && n.body) || ""].join(" "))
        for (var i = 0; i < WEB_SOURCES.length; i++) {
            var re = new RegExp("\\b" + WEB_SOURCES[i][0] + "(?:\\.com)?\\b")
            if (re.test(text)) return WEB_SOURCES[i][1]
        }
    }
    return raw
}
function sourceKey(n) { return plain(sourceOf(n)) }
function inSource(n, key) { return !key || sourceKey(n) === key }

// unique sources ordered by first appearance (newest first), with counts
function sources(list) {
    var order = [], map = {}, arr = Array.isArray(list) ? list : []
    for (var i = 0; i < arr.length; i++) {
        var label = sourceOf(arr[i]), key = plain(label)
        if (!map[key]) { map[key] = { key: key, label: label, count: 0 }; order.push(map[key]) }
        map[key].count++
    }
    return order
}
