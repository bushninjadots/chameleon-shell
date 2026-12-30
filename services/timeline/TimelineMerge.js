.pragma library

// TimelineMerge — pure aggregator normalizing notifications, clipboard, captures, notes, and Herdr history.

function fmtAge(ts, now) {
    var t = Number(ts) || 0
    if (t <= 0) return ""
    var s = Math.max(0, Math.floor(((now !== undefined ? now : Date.now()) - t) / 1000))
    if (s < 60) return "now"
    if (s < 3600) return Math.floor(s / 60) + "m"
    if (s < 86400) return Math.floor(s / 3600) + "h"
    return Math.floor(s / 86400) + "d"
}

function merge(sources, filterKind, query, now) {
    var src = sources || {}
    var fk = String(filterKind || "all")
    var q = String(query || "").trim().toLowerCase()
    var tNow = now !== undefined ? Number(now) : Date.now()
    var out = []

    if (fk === "all" || fk === "notif") {
        var notifs = Array.isArray(src.notifications) ? src.notifications : []
        for (var i = 0; i < notifs.length; i++) {
            var n = notifs[i]
            if (!n) continue
            out.push({
                id: "notif:" + (n.id !== undefined ? n.id : i),
                kind: "notif",
                badge: "NOTIF",
                ts: Number(n.timestamp) || 0,
                title: String(n.summary || n.appName || "Notification"),
                body: String((n.appName ? n.appName + " · " : "") + (n.body || "")),
                path: "",
                payload: n
            })
        }
    }

    if (fk === "all" || fk === "clip") {
        var clips = Array.isArray(src.clipboard) ? src.clipboard : []
        for (var c = 0; c < clips.length; c++) {
            var cl = clips[c]
            if (!cl) continue
            out.push({
                id: "clip:" + (cl.id !== undefined ? cl.id : c),
                kind: "clip",
                badge: cl.isImage ? "IMG" : "CLIP",
                ts: Math.max(0, tNow - (c + 1) * 1000),   // cliphist preserves recency order without epoch ms
                title: String(cl.text || ""),
                body: cl.isImage ? String(cl.imgMeta || "Copied picture") : "Copied text",
                path: "",
                payload: cl
            })
        }
    }

    if (fk === "all" || fk === "shot") {
        var caps = Array.isArray(src.captures) ? src.captures : []
        for (var s = 0; s < caps.length; s++) {
            var cp = caps[s]
            if (!cp || !cp.path) continue
            out.push({
                id: "shot:" + cp.path,
                kind: "shot",
                badge: cp.kind === "rec" ? "REC" : "SHOT",
                ts: Number(cp.tsMs) || 0,
                title: String(cp.name || cp.path),
                body: String(cp.path).replace(/^\/home\/[^/]+/, "~"),
                path: String(cp.path),
                payload: cp
            })
        }
    }

    if (fk === "all" || fk === "note") {
        var notes = Array.isArray(src.notes) ? src.notes : []
        for (var ni = 0; ni < notes.length; ni++) {
            var nt = notes[ni]
            if (!nt || !nt.text) continue
            out.push({
                id: "note:" + (nt.id || ni),
                kind: "note",
                badge: nt.kind === "todo" ? (nt.done ? "DONE" : "TODO") : "NOTE",
                ts: Number(nt.doneAt || nt.updatedAt || nt.createdAt) || 0,
                title: String(nt.text),
                body: String(nt.day || (nt.kind === "todo" ? "Task" : "Note")),
                path: "",
                payload: nt
            })
        }
    }

    if (fk === "all" || fk === "agent") {
        var agents = Array.isArray(src.agents) ? src.agents : []
        for (var ai = 0; ai < agents.length; ai++) {
            var ag = agents[ai]
            if (!ag) continue
            out.push({
                id: "agent:" + (ag.address || ai),
                kind: "agent",
                badge: String(ag.state || "AGENT").toUpperCase(),
                ts: Number(ag.sinceMs) || 0,
                title: String((ag.spaceName || ag.address || "Agent") + " · " + (ag.appName || ag.app || "")),
                body: String(ag.title || ag.state || ""),
                path: "",
                payload: ag
            })
        }
    }

    if (q) {
        out = out.filter(function (e) {
            return e.title.toLowerCase().indexOf(q) >= 0
                || e.body.toLowerCase().indexOf(q) >= 0
                || e.badge.toLowerCase().indexOf(q) >= 0
        })
    }

    out.sort(function (a, b) { return b.ts - a.ts })
    return out.slice(0, 120)
}
