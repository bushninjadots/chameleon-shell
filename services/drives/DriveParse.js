.pragma library

// DriveParse — pure lsblk parser & arrival diff for removable/USB filesystems.

var SYSTEM_MOUNTS = { "/": true, "/boot": true, "/boot/efi": true, "/efi": true, "/home": true, "/var": true, "/usr": true, "/opt": true }

function formatBytes(bytes) {
    var b = Number(bytes) || 0
    if (b <= 0) return "0 B"
    var units = ["B", "KB", "MB", "GB", "TB"]
    var u = 0
    while (b >= 1000 && u < units.length - 1) { b /= 1000; u++ }
    return (u === 0 || b >= 100 ? Math.round(b) : b.toFixed(b >= 10 ? 1 : 2)) + " " + units[u]
}

function isSystemMount(mp) {
    var m = String(mp || "").trim()
    if (!m) return false
    return Boolean(SYSTEM_MOUNTS[m] || m.indexOf("/var/") === 0 || m.indexOf("/snap/") === 0)
}

function isTrueFlag(v) {
    return v === true || v === 1 || v === "1" || v === "true"
}

function parseDrives(lsblkJson) {
    var out = []
    if (!lsblkJson) return out
    var obj
    try { obj = typeof lsblkJson === "string" ? JSON.parse(lsblkJson) : lsblkJson }
    catch (e) { return out }
    var roots = obj && Array.isArray(obj.blockdevices) ? obj.blockdevices : []

    function visit(dev, inheritedRem, inheritedTran, parentModel, parentPath) {
        if (!dev) return
        var tran = String(dev.tran || inheritedTran || "").toLowerCase()
        var rem = isTrueFlag(dev.rm) || isTrueFlag(dev.hotplug) || tran === "usb" || inheritedRem
        var model = String(dev.model || parentModel || "").trim()
        var topPath = parentPath || String(dev.path || (dev.name ? "/dev/" + dev.name : ""))
        var children = Array.isArray(dev.children) ? dev.children : []
        if (children.length > 0) {
            for (var i = 0; i < children.length; i++) visit(children[i], rem, tran, model, topPath)
            return
        }
        var fstype = String(dev.fstype || "").trim()
        var mp = String(dev.mountpoint || "").trim()
        if (!rem || !fstype || fstype === "swap" || isSystemMount(mp)) return
        var devPath = String(dev.path || (dev.name ? "/dev/" + dev.name : ""))
        if (!devPath) return
        var label = String(dev.label || "").trim() || model || String(dev.name || devPath)
        out.push({
            name: String(dev.name || ""),
            devPath: devPath,
            parentDev: topPath || devPath,
            label: label,
            model: model,
            fstype: fstype.toUpperCase(),
            sizeBytes: Number(dev.size) || 0,
            sizeText: formatBytes(dev.size),
            mountPoint: mp,
            mounted: mp !== "",
            tran: tran || "usb"
        })
    }

    for (var i = 0; i < roots.length; i++) visit(roots[i], false, "", "", "")
    out.sort(function (a, b) { return a.label.localeCompare(b.label) })
    return out
}

function diffArrivals(prevList, nextList) {
    var seen = {}
    var prev = prevList || []
    var next = nextList || []
    for (var i = 0; i < prev.length; i++) if (prev[i] && prev[i].devPath) seen[prev[i].devPath] = true
    var arrived = []
    for (var j = 0; j < next.length; j++) if (next[j] && next[j].devPath && !seen[next[j].devPath]) arrived.push(next[j])
    return arrived
}
