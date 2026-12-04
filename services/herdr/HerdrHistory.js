.pragma library

const KEEP_MS = 86400000
const VALID = ["needs", "fault", "working", "done", "idle"]

function emptyHistory(nowMs) {
    return { version: 2, since: nowMs || Date.now(), meta: Object.create(null), spans: Object.create(null), you: [] }
}

function fallbackMeta(id) {
    return { space: id, spaceID: id, machine: id.includes("/") ? id.split("/")[0] : "",
        title: id, app: "agent", parent: "" }
}

function normalizeOnLoad(data, fileMtimeMs, nowMs) {
    const source = data || {}, h = emptyHistory(nowMs)
    const stopped = Math.min(nowMs, fileMtimeMs || nowMs)
    let earliest = nowMs
    const legacy = source.version !== 2
    const spans = legacy ? source.agents || source.spans : source.spans
    for (const [id, entry] of Object.entries(spans || {})) {
        const list = Array.isArray(entry) ? entry : entry && entry.spans
        if (!Array.isArray(list)) continue
        const normalized = []
        for (const raw of list.filter(Boolean)) {
            const state = Array.isArray(raw) ? raw[2] : raw.state
            const start = Number(Array.isArray(raw) ? raw[0] : raw.start)
            const end = Array.isArray(raw) ? raw[1] : raw.end
            if (!VALID.includes(state) || !Number.isFinite(start) || start <= 0 || start > nowMs) continue
            normalized.push({ state, start, end: Math.max(start, Math.min(nowMs, end == null ? stopped : Number(end) || start)) })
        }
        const merged = []
        for (const span of normalized.sort((a, b) => a.start - b.start)) {
            const last = merged[merged.length - 1]
            if (last && last.state === span.state && last.end >= span.start) last.end = Math.max(last.end, span.end)
            else {
                if (last && last.end > span.start) last.end = span.start
                merged.push(span)
            }
        }
        if (!merged.length) continue
        h.spans[id] = merged
        h.meta[id] = Object.assign(fallbackMeta(id), legacy ? { parent: entry.parent || "" } : {}, (source.meta || {})[id])
        earliest = Math.min(earliest, merged[0].start)
    }
    for (const raw of Array.isArray(source.you) ? source.you : []) {
        if (!raw) continue
        const old = Array.isArray(raw)
        const start = Number(old ? raw[0] : raw.start), end = old ? raw[1] : raw.end
        const id = old ? raw[2] : raw.spaceID
        if (!id || !(start > 0 && start <= nowMs)) continue
        const meta = old ? h.meta[id] : null
        h.you.push({ spaceID: meta ? meta.spaceID : id, space: (meta ? meta.space : raw.space) || "Herdr",
            start, end: Math.max(start, Math.min(nowMs, end == null ? stopped : Number(end) || start)) })
        earliest = Math.min(earliest, start)
    }
    h.you.sort((a, b) => a.start - b.start)
    // Old focus spans may overlap after migration. Keep each instant assigned to one space.
    for (let i = 1; i < h.you.length; i++) h.you[i - 1].end = Math.min(h.you[i - 1].end, h.you[i].start)
    h.since = Number(source.since) > 0 ? Math.min(nowMs, Number(source.since)) : earliest
    prune(h, nowMs)
    return h
}

function prune(h, nowMs) {
    const cutoff = nowMs - KEEP_MS
    for (const id of Object.keys(h.spans)) {
        const list = h.spans[id].filter(s => s.end == null || s.end > cutoff)
        if (list.length) h.spans[id] = list
        else { delete h.spans[id]; delete h.meta[id] }
    }
    h.you = h.you.filter(s => s.end == null || s.end > cutoff)
}

function recordAgents(h, agents, nowMs) {
    let changed = false
    for (const [id, a] of Object.entries(agents)) {
        if (!VALID.includes(a.state)) continue
        h.meta[id] = { space: a.spaceName || fallbackMeta(id).space, spaceID: a.spaceId || id,
            machine: a.machine || "", title: a.title || id, app: a.app || "agent", parent: a.parent || "" }
        const spans = h.spans[id] || (h.spans[id] = [])
        const last = spans[spans.length - 1]
        const since = Math.min(nowMs, a.sinceMs > 0 ? a.sinceMs : nowMs)
        if (last && last.state === a.state) {
            if (last.end != null) { last.end = null; changed = true }
            continue
        }
        const at = Math.min(nowMs, Math.max(nowMs - KEEP_MS, since, last ? last.end ?? last.start : 0))
        if (last && last.end == null) last.end = at
        spans.push({ state: a.state, start: at, end: null })
        changed = true
    }
    for (const [id, spans] of Object.entries(h.spans)) {
        const last = spans[spans.length - 1]
        if (last && last.end == null && !Object.prototype.hasOwnProperty.call(agents, id)) {
            last.end = Math.max(last.start, nowMs)
            changed = true
        }
    }
    prune(h, nowMs)
    if (!changed && nowMs - (h._checkpoint || 0) <= 20000) return false
    Object.defineProperty(h, "_checkpoint", { value: nowMs, writable: true, configurable: true })
    return true
}

function recordYou(h, spaceId, spaceName, nowMs) {
    const last = h.you[h.you.length - 1]
    if (last && last.end == null) {
        if (last.spaceID === (spaceId || "")) return false
        nowMs = Math.max(last.start, nowMs)
        last.end = nowMs
    } else if (!spaceId) return false
    if (spaceId) h.you.push({ spaceID: spaceId, space: spaceName || "Herdr", start: nowMs, end: null })
    return true
}

function fmtDuration(s) {
    if (s < 60) return "under 1m"
    const minutes = Math.floor(s / 60) % 60
    if (s < 3600) return minutes + "m"
    return Math.floor(s / 3600) + "h" + (minutes ? " " + minutes + "m" : "")
}

function clock(ms) {
    const date = new Date(ms)
    return String(date.getHours()).padStart(2, "0") + ":" + String(date.getMinutes()).padStart(2, "0")
}

function waiting(state) { return state === "needs" || state === "fault" }

function traceTicks(start, end, range) {
    const minutes = range <= 3600 ? 15 : range <= 21600 ? 60 : 360
    const date = new Date(start)
    const local = date.getHours() * 60 + date.getMinutes()
    date.setHours(0, Math.floor(local / minutes) * minutes, 0, 0)
    const ticks = []
    for (let at = date.getTime(); at <= end; at += minutes * 60000)
        if (at >= start) ticks.push({ frac: (at - start) / (end - start), label: clock(at) })
    return ticks
}

function buildTrace(h, rangeSec, nowMs, machineFilter, limit) {
    const range = Number.isFinite(rangeSec) && rangeSec > 0 ? rangeSec : 3600
    const end = nowMs, start = end - range * 1000
    const fraction = ms => (ms - start) / (end - start)
    const clip = s => [Math.max(start, s.start), Math.min(end, s.end ?? end)]
    const focus = h.you.map(s => ({ s, bounds: clip(s) })).filter(y => y.bounds[1] > y.bounds[0])
    const you = focus.map(({ s, bounds }) => ({
        x0: fraction(bounds[0]), x1: fraction(bounds[1]), space: s.space, spaceID: s.spaceID,
        when: clock(bounds[0]) + "–" + clock(bounds[1]) + " · " + fmtDuration((bounds[1] - bounds[0]) / 1000)
    }))
    const all = []
    for (const [id, spans] of Object.entries(h.spans)) {
        const meta = h.meta[id] || fallbackMeta(id)
        if (!spans.length || (machineFilter && (machineFilter === "@local" ? meta.machine !== "" : meta.machine !== machineFilter))) continue
        const last = spans[spans.length - 1], current = last.end == null ? last.state : null
        const attention = focus.filter(y => y.s.spaceID === meta.spaceID).map(y => y.bounds)
        const segments = [], yours = attention.map(([a, b]) => ({ x0: fraction(a), x1: fraction(b) }))
        let waited = 0, ran = 0, attended = 0
        for (const s of spans) {
            const [a, b] = clip(s)
            if (b <= a) continue
            const lengthSec = (b - a) / 1000
            segments.push({ x0: fraction(a), x1: fraction(b), state: s.state, lengthSec,
                when: clock(a) + "–" + (s.end == null && b >= end ? "now" : clock(b)) + " · " + fmtDuration(lengthSec) })
            if (s.state === "working") ran += lengthSec
            if (!waiting(s.state)) continue
            waited += lengthSec
            for (const [y0, y1] of attention) attended += Math.max(0, Math.min(b, y1) - Math.max(a, y0)) / 1000
        }
        if (!(waiting(current) || current === "working" || waited || ran
                || spans.some(s => s.start >= start && s.start <= end && s.state !== "idle"))) continue
        const rank = waiting(current) ? 0 : waited > 0 ? 1 : current === "working" ? 2 : 3
        all.push({ rank, metric: rank < 2 ? waited : rank === 2 ? ran : last.start, lane: {
            id, meta, segments, yours, waited, unattended: Math.max(0, waited - attended), ran,
            unattendedText: fmtDuration(Math.max(0, waited - attended)),
            waitedText: fmtDuration(waited), ranText: fmtDuration(ran), current, isChild: Boolean(meta.parent), depth: 0
        } })
    }
    const ids = new Set(all.map(row => row.lane.id))
    // Keep orphans visible. A helper is nested only when its parent is a top-level lane.
    const tops = all.filter(({ lane }) => !ids.has(lane.meta.parent))
        .sort((a, b) => a.rank - b.rank || b.metric - a.metric || a.lane.id.localeCompare(b.lane.id))
    const max = limit === undefined ? 12 : Math.max(0, limit)
    const lanes = []
    for (const { lane } of tops.slice(0, max)) {
        lanes.push(lane)
        const children = all.filter(row => row.lane.meta.parent === lane.id).map(row => row.lane)
            .sort((a, b) => (a.segments[0]?.x0 ?? 1) - (b.segments[0]?.x0 ?? 1) || a.id.localeCompare(b.id))
        for (const child of children.slice(0, 4)) lanes.push(Object.assign({}, child, { depth: 1 }))
    }
    const waitedTotal = all.reduce((sum, row) => sum + row.lane.waited, 0)
    return { start, end, you, lanes, hidden: Math.max(0, tops.length - max), waitedTotal,
        waitedTotalText: fmtDuration(waitedTotal), waitingAgents: all.filter(row => row.lane.waited > 0).length,
        recordingSince: h.since, recordingSinceText: h.since > start ? clock(h.since) : "", ticks: traceTicks(start, end, range) }
}

function miniLanes(h, nowMs, machineFilter) {
    return buildTrace(h, 3600, nowMs, machineFilter, 8).lanes.filter(l => !l.isChild).slice(0, 4)
        .map(l => ({ id: l.id, segments: l.segments.filter(s => waiting(s.state) || s.state === "working")
            .map(s => ({ x0: s.x0, x1: s.x1, state: s.state })) }))
}

function buckets(h, now) {
    const out = Array(12).fill("quiet"), start = now - 3600000
    for (const spans of Object.values(h.spans)) for (const s of spans) {
        if (!waiting(s.state) && s.state !== "working") continue
        const lo = Math.floor((Math.max(start, s.start) - start) / 300000)
        const hi = Math.ceil((Math.min(now, s.end ?? now) - start) / 300000)
        for (let i = lo; i < hi; i++)
            if (waiting(s.state) || out[i] === "quiet") out[i] = waiting(s.state) ? "needs" : "working"
    }
    return out
}
