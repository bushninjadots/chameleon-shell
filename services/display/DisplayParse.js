.pragma library

// DisplayParse — pure Hyprland monitor JSON parser, mode formatting & extend/mirror/internal/external specs.

function isInternalName(name) {
    return /^(eDP|LVDS|DSI)/i.test(String(name || ""))
}

function parseModeStr(raw) {
    var m = String(raw || "").match(/^(\d+)x(\d+)@([\d.]+)Hz/i)
    if (!m) return null
    var w = parseInt(m[1], 10), h = parseInt(m[2], 10), hz = parseFloat(m[3])
    if (!(w > 0 && h > 0 && hz > 0)) return null
    return { w: w, h: h, hz: hz, key: w + "x" + h + "@" + Math.round(hz), spec: w + "x" + h + "@" + hz.toFixed(2), label: w + "x" + h + " · " + Math.round(hz) + "Hz" }
}

function parseMonitors(jsonText) {
    var out = []
    if (!jsonText) return out
    var arr
    try { arr = typeof jsonText === "string" ? JSON.parse(jsonText) : jsonText }
    catch (e) { return out }
    if (!Array.isArray(arr)) return out

    for (var i = 0; i < arr.length; i++) {
        var m = arr[i]
        if (!m || !m.name) continue
        var seen = {}, modes = []
        var rawModes = Array.isArray(m.availableModes) ? m.availableModes : []
        for (var j = 0; j < rawModes.length; j++) {
            var pm = parseModeStr(rawModes[j])
            if (!pm || seen[pm.key]) continue
            seen[pm.key] = true
            modes.push(pm)
        }
        modes.sort(function (a, b) { return (b.w * b.h - a.w * a.h) || (b.hz - a.hz) })
        if (modes.length > 8) modes = modes.slice(0, 8)
        var hz = Number(m.refreshRate) || 60
        var mirror = m.mirrorOf && m.mirrorOf !== "none" ? String(m.mirrorOf) : ""
        out.push({
            id: Number(m.id) || 0,
            name: String(m.name),
            model: String(m.model || m.description || m.name),
            width: Number(m.width) || 1920,
            height: Number(m.height) || 1080,
            refreshRate: hz,
            scale: Number(m.scale) || 1,
            x: Number(m.x) || 0,
            y: Number(m.y) || 0,
            disabled: Boolean(m.disabled),
            focused: Boolean(m.focused),
            mirrorTarget: mirror,
            isInternal: isInternalName(m.name),
            currentSpec: (Number(m.width) || 1920) + "x" + (Number(m.height) || 1080) + "@" + hz.toFixed(2),
            modes: modes
        })
    }
    return out
}

function snapshotSpecs(monitors) {
    var list = monitors || []
    var specs = []
    for (var i = 0; i < list.length; i++) {
        var m = list[i]
        if (!m || !m.name) continue
        if (m.disabled) specs.push(m.name + ",disable")
        else {
            var s = m.name + "," + m.width + "x" + m.height + "@" + m.refreshRate.toFixed(2) + "," + m.x + "x" + m.y + "," + m.scale
            if (m.mirrorTarget) s += ",mirror," + m.mirrorTarget
            specs.push(s)
        }
    }
    return specs
}

function modeSpec(mon, specStr, scale, enabled) {
    if (!mon || !mon.name) return ""
    if (enabled === false) return mon.name + ",disable"
    var res = specStr || mon.currentSpec || "preferred"
    var sc = Number(scale) > 0 ? Number(scale) : (mon.scale || 1)
    return mon.name + "," + res + ",auto," + sc
}

function presetSpecs(monitors, preset) {
    var list = monitors || []
    if (!list.length) return []
    var internal = list.filter(function (m) { return m.isInternal })
    var external = list.filter(function (m) { return !m.isInternal })
    var primary = internal[0] || list[0]
    var out = []

    if (preset === "extend") {
        var curX = 0
        for (var i = 0; i < list.length; i++) {
            var m = list[i]
            var sc = m.scale || 1
            out.push(m.name + ",preferred," + curX + "x0," + sc)
            curX += Math.round((m.width || 1920) / sc)
        }
        return out
    }
    if (preset === "mirror") {
        if (list.length < 2) return []
        out.push(primary.name + ",preferred,0x0," + (primary.scale || 1))
        for (var j = 0; j < list.length; j++) {
            if (list[j].name !== primary.name) out.push(list[j].name + ",preferred,auto,1,mirror," + primary.name)
        }
        return out
    }
    if (preset === "internal") {
        if (!internal.length) return []
        for (var k = 0; k < list.length; k++) {
            out.push(list[k].isInternal ? (list[k].name + ",preferred,auto," + (list[k].scale || 1)) : (list[k].name + ",disable"))
        }
        return out
    }
    if (preset === "external") {
        if (!external.length) return []
        for (var n = 0; n < list.length; n++) {
            out.push(list[n].isInternal ? (list[n].name + ",disable") : (list[n].name + ",preferred,auto," + (list[n].scale || 1)))
        }
        return out
    }
    return []
}
