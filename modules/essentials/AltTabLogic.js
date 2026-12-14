.pragma library

// AltTabLogic — MRU ordering, workspace filtering & cyclic stepping for AltTabSwitcher.

function buildList(clients, currentWorkspaceId, currentWsOnly) {
    var list = Array.isArray(clients) ? clients : []
    var out = []
    var curWs = Number(currentWorkspaceId)
    for (var i = 0; i < list.length; i++) {
        var c = list[i]
        if (!c || !c.mapped || c.hidden || !c.address) continue
        var wsObj = c.workspace || {}
        var wsId = Number(wsObj.id)
        if (currentWsOnly && isFinite(curWs) && curWs > 0 && wsId !== curWs) continue
        out.push({
            address: String(c.address),
            cls: String(c.class || c.initialClass || "window"),
            title: String(c.title || c.initialTitle || c.class || "Window"),
            wsId: isFinite(wsId) ? wsId : 0,
            wsName: String(wsObj.name || (isFinite(wsId) ? wsId : "?")),
            focusHistoryID: typeof c.focusHistoryID === "number" ? c.focusHistoryID : (9000 + i),
            pid: Number(c.pid) || 0,
            floating: Boolean(c.floating)
        })
    }
    out.sort(function (a, b) { return a.focusHistoryID - b.focusHistoryID })
    return out
}

function nextIndex(cur, delta, len) {
    if (!(len > 0)) return -1
    var d = delta || 1
    var base = cur >= 0 && cur < len ? cur : 0
    return ((base + d) % len + len) % len
}

function initialIndex(len) {
    if (!(len > 0)) return -1
    return len > 1 ? 1 : 0
}
