.pragma library

// AppDockLogic — pure pinned + running window merge and parabolic hover magnification math.

function normKey(s) {
    return String(s || "").trim().toLowerCase().replace(/\.desktop$/, "")
}

function classMatchesApp(cls, appId) {
    var c = normKey(cls), a = normKey(appId)
    if (!c || !a) return false
    if (c === a) return true
    var tailA = a.split(".").pop()
    var tailC = c.split(".").pop()
    return c.indexOf(a) === 0 || a.indexOf(c) === 0 || (tailA && tailA === tailC)
}

function mergeItems(pinnedIds, clients, showRunning) {
    var pins = Array.isArray(pinnedIds) ? pinnedIds : []
    var winList = Array.isArray(clients) ? clients : []
    var mapped = winList.filter(function (c) { return c && c.mapped && !c.hidden && c.address })
    mapped.sort(function (a, b) { return (a.focusHistoryID || 9999) - (b.focusHistoryID || 9999) })

    var usedAddr = {}
    var items = []

    for (var i = 0; i < pins.length; i++) {
        var pid = String(pins[i] || "").trim()
        if (!pid) continue
        var wins = []
        var focused = false
        for (var j = 0; j < mapped.length; j++) {
            var w = mapped[j]
            var cls = w.class || w.initialClass || ""
            if (classMatchesApp(cls, pid)) {
                usedAddr[w.address] = true
                wins.push(w)
                if (w.focusHistoryID === 0) focused = true
            }
        }
        items.push({ appId: pid, cls: wins.length ? (wins[0].class || pid) : pid, pinned: true, windows: wins, running: wins.length > 0, focused: focused })
    }

    if (showRunning !== false) {
        var groups = {}, order = []
        for (var k = 0; k < mapped.length; k++) {
            var rw = mapped[k]
            if (usedAddr[rw.address]) continue
            var rcls = String(rw.class || rw.initialClass || "").trim()
            if (!rcls) continue
            var gk = normKey(rcls)
            if (!groups[gk]) { groups[gk] = { appId: rcls, cls: rcls, pinned: false, windows: [], running: true, focused: false }; order.push(gk) }
            groups[gk].windows.push(rw)
            if (rw.focusHistoryID === 0) groups[gk].focused = true
        }
        for (var g = 0; g < order.length; g++) items.push(groups[order[g]])
    }
    return items
}

function magnifyScale(idx, hoverIdx, enabled) {
    if (!enabled || hoverIdx < 0 || idx < 0) return 1.0
    var d = Math.abs(idx - hoverIdx)
    if (d === 0) return 1.32
    if (d === 1) return 1.16
    if (d === 2) return 1.06
    return 1.0
}
