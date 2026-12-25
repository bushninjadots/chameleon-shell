.pragma library

// NotifTarget — which window or app a notification belongs to (services/notify/NotifJump.qml). Pure: tools/notif-target-check.mjs.

function norm(s) { return String(s || "").trim().toLowerCase().replace(/\.desktop$/, "").replace(/[\s_]+/g, "-") }

// every name the sender may be known by; `entry` is its desktop entry, when there is one
function names(note, entry) {
    var out = [], add = function (v) { var k = norm(v); if (k && out.indexOf(k) < 0) out.push(k) }
    add(note.desktopEntry); add(note.appName)
    if (entry) { add(entry.id); add(entry.startupClass); add(entry.name) }
    return out
}

// the sender's windows, last used first: by process when the sender told it, otherwise by exact name
function windows(clients, note, entry) {
    var list = (clients || []).filter(function (c) { return c && c.address && c.mapped !== false })
    var pid = Number(note.pid) || 0, all = names(note, entry)
    var hit = pid > 1 ? list.filter(function (c) { return c.pid === pid }) : []
    if (!hit.length) hit = list.filter(function (c) { return all.indexOf(norm(c.class)) >= 0 || all.indexOf(norm(c.initialClass)) >= 0 })
    return hit.sort(function (a, b) { return (a.focusHistoryID || 0) - (b.focusHistoryID || 0) })
}

// the installed app that sent it: exact id, window class or name only, because a wrong guess would start another program
function entryFor(entries, note) {
    var keys = [norm(note.desktopEntry), norm(note.appName)].filter(Boolean)
    for (var k = 0; k < keys.length; k++) for (var id in entries) {
        var e = entries[id]
        if (e && !e.noDisplay && (norm(e.id) === keys[k] || norm(e.startupClass) === keys[k] || norm(e.name) === keys[k])) return e
    }
    return null
}

// buttons that take you to the app; every other one ("Mark read", "Snooze", "Next") leaves you where you are
function opens(id, label) {
    return id === "default" || /^(open|show|view|see|go to|reply|answer|join|abrir|mostrar|ver|responder|contestar|unirse)(?![a-z])/i.test(String(label || "").trim())
}
