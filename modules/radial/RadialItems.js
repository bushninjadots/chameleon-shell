.pragma library
// RadialItems — pure item builders for RadialHub (search hits + per-quadrant mode items). No QML state:
// RadialHub passes the live services in `c`, so property reads still register as binding dependencies.

function fuzzyScore(q, text) {
    const a = q.toLowerCase(), b = String(text || "").toLowerCase()
    if (!a || !b) return 0
    if (b === a) return 200
    if (b.indexOf(a) === 0) return 120
    if (b.indexOf(a) !== -1) return 80
    let qi = 0, score = 0
    for (let i = 0; i < b.length && qi < a.length; i++) {
        if (b[i] === a[qi]) { qi++; score += 10 }
    }
    return qi === a.length ? score : 0
}

// q: trimmed query · c: { apps, usage, folders, repos }
function search(q, c) {
    const hits = []
    const apps = c.apps || []
    for (let i = 0; i < apps.length; i++) {
        const app = apps[i]
        if (!app || app.noDisplay) continue
        const s = Math.max(fuzzyScore(q, app.name), fuzzyScore(q, app.genericName), fuzzyScore(q, app.id), fuzzyScore(q, app.comment))
        if (s > 0) {
            const u = ((c.usage || {})[app.id] || {}).count || 0
            hits.push({ kind: "app", label: (app.name || "").toUpperCase(), sub: "APP", score: s + Math.min(40, u * 4), entry: app })
        }
    }
    const flds = c.folders || []
    for (let i = 0; i < flds.length; i++) {
        const s = fuzzyScore(q, flds[i].name + " " + flds[i].path)
        if (s > 0) hits.push({ kind: "folder", label: flds[i].name.toUpperCase(), sub: "DIR", score: s + 15, path: flds[i].expandedPath })
    }
    const rps = c.repos || []
    for (let i = 0; i < rps.length; i++) {
        const s = fuzzyScore(q, rps[i].slug + " " + rps[i].name)
        if (s > 0) hits.push({ kind: "repo", label: rps[i].name.toUpperCase(), sub: "GIT", score: s + 20, repo: rps[i] })
    }
    const cmds = [
        { id: "cfg", label: "SYS.CFG", sub: "SETTINGS" },
        { id: "hypr", label: "HYPR ENGINE", sub: "LAYOUTS & FX" },
        { id: "edit", label: "LIVE BAR EDITOR", sub: "LAYOUT" },
        { id: "wall", label: "WALLPAPERS", sub: "SWITCHER" },
        { id: "lock", label: "LOCK SCREEN", sub: "SESSION" },
        { id: "reload", label: "RELOAD HYPRLAND", sub: "COMPOSITOR" }
    ]
    for (let i = 0; i < cmds.length; i++) {
        const s = fuzzyScore(q, cmds[i].label + " " + cmds[i].sub)
        if (s > 0) hits.push({ kind: "cmd", label: cmds[i].label, sub: cmds[i].sub, score: s + 10, cmdId: cmds[i].id })
    }
    hits.sort((a, b) => b.score - a.score)
    return hits.slice(0, 6)
    }

// m: quadrant mode · c: { repos, player, audio, wall, folders, selectedIndex, hypr, net, notif }
function forMode(m, c) {
    if (m === "projects-github") {
    const out = []
    const rps = c.repos || []
    for (let i = 0; i < Math.min(2, rps.length); i++) {
        const r = rps[i]
        const tag = (r.branch || "main") + (r.dirtyCount > 0 ? " ~" + r.dirtyCount + " DIRTY" : " CLEAN") + (r.unpushedCount > 0 ? " ↑" + r.unpushedCount : "") + (r.openPRs > 0 ? " PR:" + r.openPRs : "")
        out.push({ kind: "repo", glyph: "⎇", label: r.name.toUpperCase() + "/", sub: tag, ciStatus: r.ciStatus || "success", alert: r.ciStatus === "failure", nominal: r.ciStatus === "success", repo: r })
    }
    const primaryRepo = rps.length > 0 ? rps[0] : null
    if (primaryRepo) {
        out.push({ kind: "cmd", glyph: "⚡", label: "BUILD // CHECK", sub: primaryRepo.name.toUpperCase(), cmdId: "git-term", repo: primaryRepo })
        out.push({ kind: "cmd", glyph: "↓", label: "GIT PULL", sub: primaryRepo.branch || "MAIN", cmdId: "git-pull", repo: primaryRepo })
        out.push({ kind: "cmd", glyph: "↗", label: "GITHUB WEB", sub: primaryRepo.slug || "PULL_REQUESTS", cmdId: "git-web", repo: primaryRepo })
    }
    out.push({ kind: "cmd", glyph: "↻", label: "RELOAD HYPR", sub: "COMPOSITOR", cmdId: "reload" })
    return out.slice(0, 6)
    }
    if (m === "music") {
    const p = c.player
    return [
        { kind: "music", glyph: "⏮", label: "PREV TRACK", sub: "SKIP BACK", action: "prev" },
        { kind: "music", glyph: p && p.isPlaying ? "⏸" : "▶", label: p && p.isPlaying ? "PAUSE" : "PLAY", sub: p ? (p.trackArtist || p.trackTitle || "MEDIA").slice(0, 20).toUpperCase() : "NO PLAYER", nominal: Boolean(p && p.isPlaying), action: "toggle" },
        { kind: "music", glyph: "⏭", label: "NEXT TRACK", sub: "SKIP AHEAD", action: "next" },
        { kind: "music", glyph: c.audio.muted ? "🔇" : "🔊", label: c.audio.muted ? "UNMUTE" : "MUTE AUDIO", sub: "VOL " + Math.round(c.audio.volume * 100) + "%", alert: c.audio.muted, action: "mute" },
        { kind: "music", glyph: "＋", label: "VOLUME +5%", sub: "AUDIO SINK", action: "vol-up" },
        { kind: "music", glyph: "－", label: "VOLUME −5%", sub: "AUDIO SINK", action: "vol-down" }
    ]
    }
    if (m === "wallpapers-theme") {
    const files = c.wall.files || []
    if (files.length === 0) return [{ kind: "cmd", label: "WALLPAPERS", sub: "OPEN FILMSTRIP", cmdId: "wall" }]
    const curIdx = Math.max(0, files.indexOf(c.wall.current))
    const out = []
    const max = Math.min(5, files.length)
    for (let i = 0; i < max; i++) {
        const p = files[(curIdx + i) % files.length]
        const nm = p.split("/").pop().replace(/\.[^.]+$/, "").toUpperCase()
        out.push({ kind: "wallpaper", label: nm.slice(0, 18), sub: p === c.wall.current ? "ACTIVE WALL" : "APPLY + MATUGEN", nominal: p === c.wall.current, path: p })
    }
    out.push({ kind: "cmd", glyph: "▦", label: "ALL WALLS", sub: "OPEN FILMSTRIP", cmdId: "wall" })
    return out
    }
    if (m === "folders") {
    const out = []
    const flds = c.folders || []
    for (let i = 0; i < Math.min(4, flds.length); i++) {
        const f = flds[i]
        out.push({ kind: "folder", glyph: "▤", label: f.name.toUpperCase(), sub: (f.recent || []).length + " ITEMS", path: f.expandedPath, folder: f })
    }
    const selF = flds[Math.min(c.selectedIndex, Math.max(0, flds.length - 1))]
    if (selF && selF.recent) {
        for (let j = 0; j < Math.min(2, selF.recent.length); j++) {
            const rf = selF.recent[j]
            out.push({ kind: "file", glyph: "▪", label: rf.name.slice(0, 18).toUpperCase(), sub: rf.isDir ? "DIR" : "RECENT", path: rf.path })
        }
    }
    return out.slice(0, 6)
    }
    const layTag = c.hypr.currentLayout === "scrolling" ? ("SCROLL // " + c.hypr.columnWidth.toFixed(2)) : c.hypr.currentLayout.toUpperCase()
    return [
    { kind: "qs", glyph: "◈", label: c.net.wifiOn ? "WIFI ON" : "WIFI OFF", sub: c.net.ssid || "WIRELESS", nominal: c.net.wifiOn, action: "wifi" },
    { kind: "qs", glyph: "ᛒ", label: c.net.btOn ? "BT ON" : "BT OFF", sub: "BLUETOOTH", nominal: c.net.btOn, action: "bt" },
    { kind: "qs", glyph: "⊘", label: c.notif.dnd ? "DND ON" : "DND OFF", sub: "NOTIFICATIONS", alert: c.notif.dnd, action: "dnd" },
    { kind: "qs", glyph: "⊞", label: "LAYOUT: " + (c.hypr.currentLayout === "scrolling" ? "SCROLL" : c.hypr.currentLayout.toUpperCase()), sub: layTag, nominal: c.hypr.currentLayout === "scrolling", action: "cycle-layout" },
    { kind: "qs", glyph: "⚙", label: "DIAL & HYPR CFG", sub: "CUSTOMIZER", action: "radial-cfg" },
    { kind: "qs", glyph: "⏻", label: "LOCK SESSION", sub: "HYPRLOCK", action: "lock" }
    ]
}
