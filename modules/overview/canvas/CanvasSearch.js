.pragma library

// CanvasSearch — what the overview's search finds: workspaces, windows, apps and the overview's own actions, ranked.

const MAX = 12

function _commands() {
    return [
        { cmdId: "edit", primary: "Show workspaces in one row", secondary: "Ctrl+E" },
        { cmdId: "hud", primary: "Show controls and system readings", secondary: "Ctrl+H" },
        { cmdId: "fold", primary: "Dim the other workspaces", secondary: "Ctrl+F" },
        { cmdId: "lens", primary: "Lens: read text or a QR code on the screen", secondary: "" },
        { cmdId: "shot-region", primary: "Screenshot of an area", secondary: "" },
        { cmdId: "shot-output", primary: "Screenshot of the whole screen", secondary: "" }
    ]
}

// 100 starts with it, 80 starts a word, 60 contains it, 30 has the letters in order
function scoreText(hay, q) {
    if (!q) return 1
    const h = String(hay || "").toLowerCase()
    const at = h.indexOf(q)
    if (at === 0) return 100
    if (at > 0) return " -_./".indexOf(h.charAt(at - 1)) >= 0 ? 80 : 60
    let qi = 0
    for (let hi = 0; hi < h.length && qi < q.length; hi++) if (h.charAt(hi) === q.charAt(qi)) qi++
    return h && qi === q.length ? 30 : 0
}
// descriptions are long enough to hold any few letters in order, so they only match on the text itself
function _scoreNote(hay, q) { const s = scoreText(hay, q); return s < 60 && q ? 0 : s * 0.8 }

function _entry(fields) {
    return Object.assign({ kind: "", primary: "", secondary: "", badge: "", wsId: -1, addr: "", cls: "", appId: "", icon: "", cmdId: "" }, fields)
}

function filterMatches(wsList, clients, apps, query, tab) {
    const q = String(query || "").trim().toLowerCase()
    const t = String(tab || "ALL").toUpperCase()
    const scored = []
    const add = (score, prio, recency, fields) => { if (score > 0) scored.push({ s: score, p: prio, r: recency, item: _entry(fields) }) }
    const wins = (clients || []).filter(c => c && c.mapped !== false && c.workspace && c.workspace.id > 0)

    // workspaces by name or number; the unfiltered lists leave them out, their cards are already on screen
    if (t === "ALL" && q) (wsList || []).forEach((w, i) => {
        if (!w || w.isNew) return
        const id = String(w.id), named = w.name && String(w.name) !== id
        const count = wins.filter(c => c.workspace.id === w.id).length
        const exact = q === id || q === "ws" + id || q === "workspace " + id
        const byName = named ? scoreText(w.name, q) : 0
        const byWord = q.length > 1 && ("workspace " + id).indexOf(q) === 0 ? 90 : 0
        add(exact ? 110 : Math.max(byName, byWord), 4, i, {
            kind: "ws", wsId: w.id, badge: id,
            primary: named ? "Workspace " + id + " · " + w.name : "Workspace " + id,
            secondary: count === 0 ? "Empty" : count === 1 ? "1 window" : count + " windows"
        })
    })

    if (t === "ALL" || t === "WIN") wins.forEach(c => {
        const cls = String(c["class"] || ""), title = String(c.title || cls || "Window")
        add(q ? Math.max(scoreText(cls, q), scoreText(title, q), scoreText("ws" + c.workspace.id, q)) : 1, 3,
            typeof c.focusHistoryID === "number" ? c.focusHistoryID : 999,
            { kind: "win", primary: title, secondary: cls + " · workspace " + c.workspace.id, badge: String(c.workspace.id),
              wsId: c.workspace.id, addr: String(c.address || ""), cls: cls })
    })

    if (t === "ALL" || t === "APPS") (apps || []).forEach((a, i) => {
        if (!a || !a.id) return
        const name = String(a.name || a.id), comment = String(a.comment || a.genericName || "")
        add(q ? Math.max(scoreText(name, q), scoreText(a.id, q), _scoreNote(comment, q)) : 1, 2, i,
            { kind: "app", primary: name, secondary: comment, badge: "App", appId: String(a.id), icon: String(a.icon || "") })
    })

    if (t === "ALL" || t === "CMD") _commands().forEach((c, i) => {
        // ranked below a window or app that matches as well
        add(q ? Math.max(scoreText(c.cmdId, q), scoreText(c.primary, q)) * 0.75 : 1, 1, i,
            { kind: "cmd", primary: c.primary, secondary: c.secondary, badge: "›", cmdId: c.cmdId })
    })

    scored.sort((a, b) => b.s - a.s || b.p - a.p || a.r - b.r)
    return scored.slice(0, MAX).map(e => e.item)
}
