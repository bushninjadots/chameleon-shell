.pragma library

// ProcessParse — pure TSV process parser, filter, sorter, and memory formatter.
// Rows come from tools/proc-identity.py: pid ppid cpu mem rss_kb state name args identity (cpu = % of the whole machine).

// ending one of these ends the desktop session: never offered END / KILL
var SESSION = ["Hyprland", "systemd", "dbus-broker", "dbus-daemon", "uwsm", "greetd", "sddm"]
function sessionCritical(name) { return SESSION.indexOf(String(name || "")) >= 0 }

function parseProcesses(tsvText) {
    var out = []
    var lines = String(tsvText || "").split("\n")
    for (var i = 0; i < lines.length; i++) {
        var raw = lines[i].trim()
        if (!raw) continue
        var cols = raw.split("\t")
        if (cols.length < 7) continue
        if (!/^[1-9][0-9]{0,9}$/.test(cols[0])) continue
        var pid = Number(cols[0])
        if (pid > 2147483647) continue
        var rssKb = parseInt(cols[4], 10) || 0
        var comm = String(cols[6] || "").trim()
        var last = cols.length >= 9 ? cols[cols.length - 1] : ""
        var identity = /^[0-9]+$/.test(last) ? last : ""
        var args = String((cols.length >= 9 ? cols.slice(7, -1) : cols.slice(7)).join("\t") || "").trim()
        out.push({
            pid: pid,
            identity: identity,
            ppid: parseInt(cols[1], 10) || 0,
            cpu: parseFloat(cols[2]) || 0,
            mem: parseFloat(cols[3]) || 0,
            rssMiB: rssKb / 1024.0,
            stat: String(cols[5] || "").trim(),
            comm: comm,
            cmdline: args || comm,
            critical: sessionCritical(comm)
        })
    }
    return out
}

function filterAndSort(list, query, sortBy) {
    var src = list || []
    var q = String(query || "").trim().toLowerCase()
    var out = q
        ? src.filter(function (p) {
            return p.comm.toLowerCase().indexOf(q) >= 0
                || p.cmdline.toLowerCase().indexOf(q) >= 0
                || String(p.pid).indexOf(q) >= 0
        })
        : src.slice()
    var key = sortBy || "cpu"
    out.sort(function (a, b) {
        if (key === "mem") return (b.rssMiB - a.rssMiB) || (b.cpu - a.cpu)
        if (key === "name") return a.comm.localeCompare(b.comm) || (b.cpu - a.cpu)
        if (key === "pid") return a.pid - b.pid
        return (b.cpu - a.cpu) || (b.rssMiB - a.rssMiB)
    })
    return out
}

function canKill(pid, selfPid) {
    if (typeof pid !== "number" && (typeof pid !== "string" || !/^[1-9][0-9]{0,9}$/.test(pid))) return false
    var n = Number(pid)
    var me = Number(selfPid) || 0
    return isFinite(n) && Math.floor(n) === n && n > 1 && n <= 2147483647 && isFinite(me) && Math.floor(me) === me && me > 1 && me <= 2147483647 && n !== me
}

function formatMiB(mib) {
    var m = Number(mib) || 0
    if (m >= 1024) return (m / 1024.0).toFixed(1) + " GB"
    return Math.max(0, Math.round(m)) + " MB"
}
