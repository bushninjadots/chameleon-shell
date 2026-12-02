.pragma library

// SysInfoParse — turns `fastfetch --format json` output (tools/sysinfo.sh json) into fastfetch-style rows
// for the Bento SYSTEM card. Pure; checked by tools/sysinfo-check.mjs.

function _find(list, type) {
    for (var i = 0; i < list.length; i++) if (list[i] && list[i].type === type) return list[i].result
    return null
}

function bytes(n) {
    var v = Number(n) || 0
    if (v >= 1099511627776) return (v / 1099511627776).toFixed(1) + " TiB"
    if (v >= 1073741824) return (v / 1073741824).toFixed(1) + " GiB"
    return Math.round(v / 1048576) + " MiB"
}

function uptime(ms) {
    var m = Math.max(0, Math.floor((Number(ms) || 0) / 60000))
    var d = Math.floor(m / 1440), h = Math.floor((m % 1440) / 60), mm = m % 60
    return (d > 0 ? d + "d " : "") + (d > 0 || h > 0 ? h + "h " : "") + mm + "m"
}

// -> { ok, bootMs, rows: [{ key, value }] } ; bootMs lets the card keep UPTIME live without re-running fastfetch
function parse(text, shellPath) {
    var list
    try { list = JSON.parse(String(text || "")) } catch (e) { return { ok: false, bootMs: 0, rows: [] } }
    if (!Array.isArray(list)) return { ok: false, bootMs: 0, rows: [] }
    var rows = []
    function add(key, value) { if (value !== undefined && value !== null && String(value).trim() !== "") rows.push({ key: key, value: String(value).trim() }) }

    var os = _find(list, "OS")
    var kernel = _find(list, "Kernel")
    if (os) add("OS", (os.prettyName || os.name || "") + (kernel && kernel.architecture ? " " + kernel.architecture : ""))
    var host = _find(list, "Host")
    if (host) add("HOST", host.name || host.family || "")
    if (kernel) add("KERNEL", kernel.release || "")
    var up = _find(list, "Uptime")
    var bootMs = up && up.bootTime ? Date.parse(up.bootTime) || 0 : 0
    if (up) add("UPTIME", uptime(up.uptime))
    var pk = _find(list, "Packages")
    if (pk) {
        var parts = []
        for (var k in pk) if (k !== "all" && Number(pk[k]) > 0) parts.push(pk[k] + " (" + k + ")")
        add("PACKAGES", parts.length ? parts.join(", ") : pk.all)
    }
    var sh = String(shellPath || "").split("/").pop()
    add("SHELL", sh)
    var wm = _find(list, "WM")
    if (wm) add("WM", (wm.prettyName || wm.processName || "") + (wm.version ? " " + wm.version : ""))
    var disp = _find(list, "Display")
    if (Array.isArray(disp) && disp.length) {
        add("DISPLAY", disp.map(function (d) {
            var o = d && d.output ? d.output : {}
            var hz = Math.round(Number(o.refreshRate) || 0)
            return (o.width || "?") + "x" + (o.height || "?") + (hz ? " @" + hz + "Hz" : "")
        }).join(", "))
    }
    var cpu = _find(list, "CPU")
    if (cpu) {
        var threads = cpu.cores && cpu.cores.logical ? " (" + cpu.cores.logical + ")" : ""
        var ghz = cpu.frequency && cpu.frequency.max ? " @ " + (cpu.frequency.max / 1000).toFixed(2) + " GHz" : ""
        add("CPU", (cpu.cpu || "") + threads + ghz)
    }
    var gpu = _find(list, "GPU")
    if (Array.isArray(gpu)) gpu.forEach(function (g) {
        if (g) add("GPU", ((g.vendor ? g.vendor + " " : "") + (g.name || "")) + (g.type ? " [" + g.type + "]" : ""))
    })
    var mem = _find(list, "Memory")
    if (mem && mem.total) add("MEMORY", bytes(mem.used) + " / " + bytes(mem.total) + " (" + Math.round(mem.used / mem.total * 100) + "%)")
    var disk = _find(list, "Disk")
    if (Array.isArray(disk)) {
        var root = disk.filter(function (d) { return d && d.mountpoint === "/" })[0]
        if (root && root.bytes && root.bytes.total) {
            var used = root.bytes.total - root.bytes.free
            add("DISK (/)", bytes(used) + " / " + bytes(root.bytes.total) + " (" + Math.round(used / root.bytes.total * 100) + "%)"
                + (root.filesystem ? " - " + root.filesystem : ""))
        }
    }
    return { ok: rows.length > 0, bootMs: bootMs, rows: rows }
}

// fastfetch's logo text: drop trailing blank lines and the common left margin
function logo(text) {
    var lines = String(text || "").replace(/\x1b\[[0-9;]*m/g, "").split("\n")
    while (lines.length && !lines[lines.length - 1].trim()) lines.pop()
    while (lines.length && !lines[0].trim()) lines.shift()
    var pad = Infinity
    lines.forEach(function (l) { if (l.trim()) pad = Math.min(pad, l.match(/^ */)[0].length) })
    if (!isFinite(pad)) pad = 0
    return lines.map(function (l) { return l.slice(pad).replace(/\s+$/, "") }).join("\n")
}
