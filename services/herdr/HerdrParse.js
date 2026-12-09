.pragma library

const RANK = { needs: 0, fault: 0, working: 1, done: 2, idle: 3 }
const STATES = { blocked: "needs", error: "fault", working: "working", done: "done", idle: "idle" }

function parse(text) {
    try { return JSON.parse(text) } catch (e) { return null }
}

function appName(app) {
    const name = String(app || "agent")
    return name === "claude-code" ? "Claude Code" : name.charAt(0).toUpperCase() + name.slice(1)
}

function machineName(machine) { return machine || "local" }
// the local machine's id is "" (the same as "all"), so its filter is the token "@local"
const LOCAL = "@local"
function machineKey(machine) { return machine ? machine : LOCAL }
function matchesMachine(filter, machine) { return !filter || filter === machineKey(machine) }

function snapshot(line) {
    const obj = parse(line)
    if (!obj || !Array.isArray(obj.terminals)) return null
    const out = Object.create(null)
    for (const t of obj.terminals) {
        if (!t || t.state !== "live" || typeof t.address !== "string" || !t.address || !t.status) continue
        const state = STATES[t.status.state]
        if (typeof state !== "string") continue
        const labels = t.labels || {}, address = t.address
        const machine = address.includes("/") ? address.split("/")[0] : ""
        const cwd = String(t.cwd || "")
        const spaceName = String(labels.where || "").split(" / ")[0].trim()
            || cwd.split("/").filter(Boolean).pop() || String(labels["herdr.space"] || address)
        const rawSpaceId = String(labels["herdr.space"] || spaceName)
        const parent = String(t.parent || "")
        const app = String(t.status.app || "agent")
        const rawStatusMs = Number(t.status_ms)
        const sinceMs = Number.isFinite(rawStatusMs) ? Math.max(0, rawStatusMs) : 0
        let title = String(t.title || "").trim() || String(t.name || "").trim()
        const suffix = " | " + spaceName
        if (title.endsWith(suffix)) title = title.slice(0, -suffix.length).trim()
        out[address] = {
            address, machine, app, appName: appName(app), title, summary: String(labels["herdr.summary"] || ""), cwd,
            state, sinceMs, waitS: 0, ageText: "", parent, isChild: Boolean(parent), pane: "",
            spaceId: machine ? machine + "/" + rawSpaceId : rawSpaceId, rawSpaceId, spaceName, tab: ""
        }
    }
    return out
}

function offlineMachines(text) {
    const o = parse(text)
    return o && Array.isArray(o.machines)
        ? o.machines.filter(m => m && m.state !== "connected" && m.name).map(m => String(m.name)) : null
}

function isStateEvent(line) {
    const event = parse(line)
    return Boolean(event && typeof event.type === "string" && event.type !== "title" && !Array.isArray(event.terminals))
}

function layout(text) {
    const o = parse(text)
    if (!o || !Array.isArray(o.spaces)) return null
    const spaces = [], where = Object.create(null)
    for (const sp of o.spaces) {
        if (!sp || !sp.id) continue
        spaces.push({ id: sp.id, name: sp.name || "", machine: sp.machine || "" })
        for (const tb of sp.tabs || []) {
            for (const tm of tb.terminals || []) {
                const entry = { pane: tm.pane || "", space: sp.id, tab: tb.name || "", machine: sp.machine || "" }
                where[tm.terminal] = entry
                for (const sub of tm.sub_agents || [])
                    if (!where[sub]) where[sub] = Object.assign({ helperOf: tm.terminal }, entry)
            }
        }
    }
    return { spaces, where }
}

function focus(text) {
    const o = parse(text) || {}
    return { agent: o.agent || "", space: o.space || "", pane: o.focused_pane || "" }
}

function compare(a, b) {
    return RANK[a.state] - RANK[b.state]
        || (RANK[a.state] === 0 ? a.sinceMs - b.sinceMs : b.sinceMs - a.sinceMs)
        || a.address.localeCompare(b.address)
}

function effectiveFilter(machineIDs, filter) {
    return filter && machineIDs.length && !machineIDs.map(machineKey).includes(filter) ? "" : filter || ""
}

function enrich(agents, lay, now) {
    const spaceNames = new Map((lay ? lay.spaces : []).filter(s => !s.machine).map(s => [s.id, s.name]))
    const out = Object.create(null)
    for (const a of Object.values(agents)) {
        const match = (lay && lay.where[a.address]) || {}
        const rawSpaceId = a.machine ? a.rawSpaceId : match.space || a.rawSpaceId
        const parent = a.parent || ((match.machine || "") === a.machine ? match.helperOf || "" : "")
        out[a.address] = Object.assign({}, a, {
            rawSpaceId, spaceId: a.machine ? a.machine + "/" + rawSpaceId : rawSpaceId,
            spaceName: (!a.machine && spaceNames.get(rawSpaceId)) || a.spaceName,
            pane: match.pane || "", tab: match.tab || "", parent, isChild: Boolean(parent),
            waitS: a.sinceMs > 0 ? Math.max(0, Math.floor((now - a.sinceMs) / 1000)) : 0,
            ageText: fmtAge(a.sinceMs, now)
        })
    }
    return out
}

function model(agents, lay, now, seenAtMs, machineFilter, showIdle) {
    const enriched = enrich(agents, lay, now)
    const list = Object.values(enriched)
    const machineIDs = Array.from(new Set(list.map(a => a.machine))).sort()
    const filter = effectiveFilter(machineIDs, machineFilter)
    const grouped = new Map()
    const result = { agents: enriched, machineIDs, machines: machineIDs.map(machineName), machineGroups: [],
        allWorkspaces: [], workspaces: [], needsYouCount: 0, oldestWaitSeconds: 0,
        workingCount: 0, doneCount: 0, unseenFinishedCount: 0, idleSpacesCount: 0 }
    for (const a of list) {
        if (!matchesMachine(filter, a.machine)) continue
        if (RANK[a.state] === 0) {
            result.needsYouCount++
            result.oldestWaitSeconds = Math.max(result.oldestWaitSeconds, a.waitS)
        } else if (a.state === "working") result.workingCount++
        else if (a.state === "done") {
            result.doneCount++
            if (!a.isChild && a.sinceMs > seenAtMs) result.unseenFinishedCount++
        }
        if (!grouped.has(a.spaceId)) grouped.set(a.spaceId, [])
        grouped.get(a.spaceId).push(a)
    }
    const byMachine = new Map()
    for (const [id, rows] of grouped) {
        rows.sort(compare)
        const top = rows[0], machine = top.machine
        const summary = top.summary || (rows.find(a => a.summary) || {}).summary || ""
        const workspace = { id, rawSpaceId: top.rawSpaceId, machine, machineName: machineName(machine),
            name: top.spaceName, cwd: top.cwd, summary, state: top.state, top, agents: rows }
        if (!byMachine.has(machine)) byMachine.set(machine, [])
        byMachine.get(machine).push(workspace)
    }
    for (const id of machineIDs) {
        const all = byMachine.get(id)
        if (!all) continue
        all.sort((a, b) => compare(a.top, b.top))
        const workspaces = showIdle ? all : all.filter(w => w.state !== "idle")
        result.idleSpacesCount += all.filter(w => w.state === "idle").length
        result.machineGroups.push({ id, name: machineName(id), workspaces, hiddenIdleCount: all.length - workspaces.length })
        result.workspaces.push(...workspaces)
        result.allWorkspaces.push(...all)
    }
    return result
}

function queue(agents, acked) {
    const seen = acked || {}
    return Object.values(agents || {}).filter(a => {
        if (a.state !== "needs" && a.state !== "fault") return false
        // An acknowledgement hides this waiting episode, but not a later needs/fault state for the same terminal.
        return !(Number(seen[a.address]) >= Number(a.sinceMs || 0))
    }).sort((a, b) => (a.state === b.state ? 0 : a.state === "needs" ? -1 : 1)
        || Number(b.waitS || 0) - Number(a.waitS || 0)
        || String(a.spaceName || "").localeCompare(String(b.spaceName || ""))
        || String(a.address || "").localeCompare(String(b.address || "")))
        .map(a => ({ address: a.address, rawSpaceId: a.rawSpaceId, spaceId: a.spaceId, spaceName: a.spaceName,
            app: a.appName || a.app, summary: a.summary, state: a.state, waitS: a.waitS, ageText: a.ageText, isChild: a.isChild }))
}

function transitions(prev, cur) {
    return Object.values(cur).filter(a => !a.isChild && (RANK[a.state] === 0 || a.state === "done")
        && (!prev || !prev[a.address] || prev[a.address].state !== a.state)).sort(compare)
}

function announcementFor(events) {
    const a = events[0]
    if (!a) return null
    const verb = a.state === "done" ? "finished" : a.state === "fault" ? "hit an error" : "needs you"
    const short = a.state === "done" ? "done" : a.state === "fault" ? "error" : "needs input"
    return { state: a.state, text: (a.spaceName || a.address) + " " + verb
        + (events.length > 1 ? " and " + (events.length - 1) + " more" : ""),
        shortText: (a.address + ": " + short).slice(0, 18) }
}

function cleanRead(text, keep) {
    const chrome = ["auto mode on", "to manage", "for shortcuts", "bypass permissions", "/restart to apply",
        "esc to interrupt", "Ask Codex", "/clear to save", " default · ", "context left", "Compacted while idle",
        "still running in background", "Skills restored", "Referenced file", "ctrl+o to expand", "ctrl+r to expand",
        "Auto-update failed", "shift+tab"]
    const tool = /^[A-Z][A-Za-z]+(\(.*|\s+\d+ (lines?|files?).*)$/
    const listItem = /^(- |\d+[.)] )/
    let timer
    try { timer = new RegExp("^[A-Z]\\p{L}+ for \\d", "u") }
    catch (e) { timer = /^[A-Z][a-z]+ for \d/ }
    const blocks = []
    let current = "", skipping = false
    function close() {
        const block = current.trim()
        if (Array.from(block).length >= 16 && !timer.test(block)) blocks.push(block)
        current = ""
    }
    for (const raw of String(text || "").split("\n")) {
        const stripped = raw.replace(/\x1b\[[0-?]*[ -/]*[@-~]|\x1b/g, "")
        let line = stripped.replace(/[\u2500-\u259f]/g, "").trim()
        if (!line) { close(); skipping = false; continue }
        if (chrome.some(fragment => line.includes(fragment))) continue
        if (/^[●⏺•※]/.test(line)) {
            close()
            skipping = false
            line = line.slice(1).trim().replace(/^recap:\s*/i, "Recap: ")
            if (tool.test(line)) { skipping = true; continue }
        } else if (/^[⎿└∟❯›>⏵✻✶✳✢✽*?]/.test(stripped.trim()) || /^[⎿∟❯›>⏵✻✶✳✢✽*?]/.test(line)
                   || /^[╭╰]/.test(stripped.trim())) {
            close()
            skipping = true
        }
        if (skipping || !line) continue
        line = line.replace(/\s+/g, " ")
        if (listItem.test(line)) current += (current ? "\n" : "") + "–  " + line.replace(listItem, "")
        else current += (current ? " " : "") + line
    }
    close()
    return blocks.slice(-(keep || 2))
}

function fmtAge(ms, now) {
    if (!(ms > 0)) return ""
    const s = Math.max(0, ((now === undefined ? Date.now() : now) - ms) / 1000)
    return s < 60 ? "now" : s < 3600 ? Math.floor(s / 60) + "m"
        : s < 86400 ? Math.floor(s / 3600) + "h" : Math.floor(s / 86400) + "d"
}

function fmtWait(s) {
    if (s < 60) return s + "s"
    if (s < 3600) return String(Math.floor(s / 60)).padStart(2, "0") + "m"
    return Math.floor(s / 3600) + "h"
}
