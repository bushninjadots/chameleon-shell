.pragma library
// HerdrParse — pure functions for HerdrService. No QML state.
// Inputs: `hc events --json` snapshot line, `herdr-app ls` JSON, `herdr-app status` JSON, `hc read` text.

const RANK = { needs: 0, fault: 0, working: 1, done: 2, idle: 3 }
const HOUR = 3600000
const DAY = 24 * HOUR

// hc agent status → monitor state. blocked = a person is needed (permission/question).
function classify(status) {
    const s = status && status.state
    if (s === "blocked") return "needs"
    if (s === "error") return "fault"
    if (s === "working") return "working"
    if (s === "done") return "done"
    if (s === "idle") return "idle"
    return ""
}

// First line of `hc events --json` → { address: agent } for live agent terminals only.
function snapshot(line) {
    let o
    try { o = JSON.parse(line) } catch (e) { return null }
    if (!o || !Array.isArray(o.terminals)) return null
    const out = {}
    for (const t of o.terminals) {
        if (!t || t.state !== "live") continue
        const st = classify(t.status)
        if (!st) continue
        const lb = t.labels || {}
        out[t.address] = {
            address: t.address, app: (t.status && t.status.app) || "", state: st,
            sinceMs: Number(t.status_ms) || 0, parent: t.parent || "",
            turn: Number(t.turn) || 0, name: t.name || "", cwd: t.cwd || "",
            space: lb["herdr.space"] || "", where: lb.where || ""
        }
    }
    return out
}

// `hc events --json` delta line → true when it may change agent state (titles are spinner noise).
function isStateEvent(line) {
    if (line.indexOf("\"terminals\"") >= 0) return false
    const m = line.match(/"type"\s*:\s*"([a-z_]+)"/)
    return !!m && m[1] !== "title"
}

// `herdr-app ls` → { spaces: [{id,name,machine}], where: { terminal: {pane, space, tab} } }
function layout(text) {
    let o
    try { o = JSON.parse(text) } catch (e) { return null }
    const spaces = [], where = {}
    for (const sp of (o && o.spaces) || []) {
        spaces.push({ id: sp.id, name: sp.name || "", machine: sp.machine || "" })
        for (const tb of sp.tabs || [])
            for (const tm of tb.terminals || []) {
                where[tm.terminal] = { pane: tm.pane || "", space: sp.id, tab: tb.name || "" }
                for (const sub of tm.sub_agents || [])
                    if (!where[sub]) where[sub] = { pane: tm.pane || "", space: sp.id, tab: tb.name || "", helperOf: tm.terminal }
            }
    }
    return { spaces: spaces, where: where }
}

function focus(text) {
    try { const o = JSON.parse(text); return { agent: o.agent || "", space: o.space || "", pane: o.focused_pane || "" } }
    catch (e) { return { agent: "", space: "", pane: "" } }
}

function byUrgency(now) {
    return (a, b) => (RANK[a.state] - RANK[b.state]) || ((now - b.sinceMs) - (now - a.sinceMs))
}

// Combine agents + layout → the reactive model the UI binds to.
function model(agents, lay, now, seenAtMs) {
    const L = lay || { spaces: [], where: {} }
    const spaces = {}
    for (const sp of L.spaces) spaces[sp.id] = { id: sp.id, name: sp.name, machine: sp.machine || "local", agents: [] }
    let needs = 0, oldest = 0, working = 0, unseen = 0
    for (const k in agents) {
        const a = agents[k], w = L.where[k] || {}
        const sid = w.space || a.space
        if (!sid) continue
        if (!spaces[sid]) spaces[sid] = { id: sid, name: a.where.split(" / ")[0] || sid, machine: "local", agents: [] }
        const item = { address: a.address, app: a.app, state: a.state, sinceMs: a.sinceMs,
                       waitS: Math.max(0, Math.round((now - a.sinceMs) / 1000)),
                       parent: a.parent || w.helperOf || "", pane: w.pane || "", spaceId: sid, tab: w.tab || "" }
        spaces[sid].agents.push(item)
        if (a.state === "needs" || a.state === "fault") { needs++; oldest = Math.max(oldest, item.waitS) }
        else if (a.state === "working") working++
        else if (a.state === "done" && a.sinceMs > seenAtMs) unseen++
    }
    const list = []
    for (const id in spaces) {
        const s = spaces[id]
        if (!s.agents.length) continue
        s.agents.sort(byUrgency(now))
        s.top = s.agents[0]
        list.push(s)
    }
    list.sort((a, b) => byUrgency(now)(a.top, b.top))
    const machines = []
    for (const s of list) if (machines.indexOf(s.machine) < 0) machines.push(s.machine)
    return { workspaces: list, needsYouCount: needs, oldestWaitSeconds: oldest,
             workingCount: working, unseenFinishedCount: unseen, machines: machines }
}

// New needs/done transitions between two agent maps → banner events, most urgent first.
function transitions(prev, cur) {
    const out = []
    for (const k in cur) {
        const was = prev && prev[k] ? prev[k].state : ""
        const now = cur[k].state
        if (now !== was && (now === "needs" || now === "fault" || now === "done"))
            out.push({ address: k, state: now })
    }
    out.sort((a, b) => RANK[a.state] - RANK[b.state])
    return out
}

function bannerText(ev) {
    const verb = ev.state === "done" ? "done" : ev.state === "fault" ? "error" : "needs input"
    return (ev.address + ": " + verb).slice(0, 18)
}

// ── history: { agents: { addr: { parent, spans: [[start, end, state]] } }, you: [[start, end, addr]] }
function emptyHistory() { return { agents: {}, you: [] } }

function extend(spans, now, value, gapMs) {
    const last = spans.length ? spans[spans.length - 1] : null
    if (last && last[2] === value && now - last[1] <= gapMs) last[1] = now
    else spans.push([now, now, value])
}

// Returns true when a state changed (caller persists only then).
function record(h, agents, youAgent, now, tickMs) {
    let changed = false
    const gap = tickMs * 3
    for (const k in agents) {
        const a = agents[k]
        const e = h.agents[k] || (h.agents[k] = { parent: a.parent || "", spans: [] })
        const before = e.spans.length ? e.spans[e.spans.length - 1][2] : ""
        if (before !== a.state) changed = true
        extend(e.spans, now, a.state, gap)
    }
    if (youAgent) extend(h.you, now, youAgent, gap)
    const cut = now - DAY
    for (const k in h.agents) {
        const sp = h.agents[k].spans.filter(s => s[1] >= cut)
        if (sp.length) h.agents[k].spans = sp; else delete h.agents[k]
    }
    h.you = h.you.filter(s => s[1] >= cut)
    return changed
}

// 12 × 5-minute buckets for the last hour: "needs" > "working" > "quiet".
function buckets(h, now) {
    const out = []
    for (let i = 0; i < 12; i++) {
        const b0 = now - HOUR + i * 300000, b1 = b0 + 300000
        let v = "quiet"
        for (const k in h.agents)
            for (const s of h.agents[k].spans) {
                if (s[1] < b0 || s[0] > b1) continue
                if (s[2] === "needs" || s[2] === "fault") v = "needs"
                else if (s[2] === "working" && v !== "needs") v = "working"
            }
        out.push(v)
    }
    return out
}

// Trace lanes for a window: YOU first, parents sorted by needs time, helpers right under their parent.
function lanes(h, now, windowMs) {
    const t0 = now - windowMs
    const fx = t => Math.max(0, Math.min(1, (t - t0) / windowMs))
    const you = h.you.filter(s => s[1] >= t0).map(s => ({ x0: fx(s[0]), x1: fx(s[1]), agent: s[2] }))
    const rows = []
    for (const k in h.agents) {
        const e = h.agents[k]
        const segs = e.spans.filter(s => s[1] >= t0).map(s => ({ x0: fx(s[0]), x1: fx(s[1]), state: s[2] }))
        if (!segs.length) continue
        let needMs = 0
        for (const s of e.spans) if (s[2] === "needs" || s[2] === "fault") needMs += s[1] - s[0]
        const watched = []
        for (const y of you) if (y.agent === k)
            for (const s of segs) {
                const a = Math.max(s.x0, y.x0), b = Math.min(s.x1, y.x1)
                if (b > a) watched.push({ x0: a, x1: b })
            }
        rows.push({ address: k, parent: e.parent && h.agents[e.parent] ? e.parent : "", needMs: needMs, segments: segs, watched: watched })
    }
    const parents = rows.filter(r => !r.parent).sort((a, b) => b.needMs - a.needMs)
    const out = []
    for (const p of parents) {
        out.push(Object.assign({ depth: 0 }, p))
        for (const c of rows) if (c.parent === p.address) out.push(Object.assign({ depth: 1 }, c))
    }
    return { you: you, lanes: out }
}

// `hc read` screen → readable paragraphs: drop box borders, prompts, tool chrome and status bars; rejoin hard wraps.
function cleanRead(text, maxChars) {
    const junk = /^(❯|\$ |> |[│┃|]\s*$)|esc to interrupt|auto mode|shift\+tab|context ·|% context|⏵|Tip: |ctrl\+[a-z] to|↑\/↓ |esc to cancel|tab amend|^\s*[─━═╌┄-]{6,}\s*$/i
    const chrome = /^\s*(●|⎿|✢|✻|✶|·|∗|\*)\s/
    const paras = []
    let cur = ""
    for (let raw of String(text || "").split("\n")) {
        let l = raw.replace(/[╭╮╰╯│┃┏┓┗┛]/g, "").replace(/\s+$/, "")
        if (junk.test(l.trim())) { if (cur) { paras.push(cur); cur = "" } continue }
        l = l.replace(chrome, "").trim()
        if (!l) { if (cur) { paras.push(cur); cur = "" } continue }
        cur = cur ? cur + " " + l : l
    }
    if (cur) paras.push(cur)
    const keep = []
    let n = 0
    for (let i = paras.length - 1; i >= 0 && n < (maxChars || 600); i--) { keep.unshift(paras[i]); n += paras[i].length }
    return keep
}

function fmtWait(s) {
    if (s < 60) return s + "s"
    if (s < 3600) return String(Math.floor(s / 60)).padStart(2, "0") + "m"
    return Math.floor(s / 3600) + "h"
}
