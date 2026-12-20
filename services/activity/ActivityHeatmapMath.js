.pragma library
// ActivityHeatmapMath — pure helpers for GitActivityService / SystemActivityService and their heatmaps.
// No Qt, no I/O: tools/dev-activity-check.mjs runs every function here in node:vm.

// local calendar day of a Date (or of now) as "YYYY-MM-DD"
function _isDate(d) { return d !== null && typeof d === "object" && typeof d.getFullYear === "function" }

function dateKey(d) {
    const x = _isDate(d) ? d : new Date()
    const p = n => (n < 10 ? "0" : "") + n
    return x.getFullYear() + "-" + p(x.getMonth() + 1) + "-" + p(x.getDate())
}

function _addDays(d, n) { const x = new Date(d.getFullYear(), d.getMonth(), d.getDate()); x.setDate(x.getDate() + n); return x }

// the grid's dates only change at midnight: cache them per (end day, weeks) so the per-minute merges don't rebuild
// 140 Date objects and date strings each time (QV4 pays ~5 ms for that). Cells are copied out, never shared.
var _gridCache = { key: "", dates: null }
function _gridDates(numWeeks, end) {
    const weeks = Math.max(1, numWeeks | 0)
    const key = dateKey(end) + "|" + weeks
    if (_gridCache.key === key) return _gridCache.dates
    const today = dateKey(end)
    const start = _addDays(end, -end.getDay() - (weeks - 1) * 7)
    const dates = []
    for (let i = 0; i < weeks * 7; i++) { const k = dateKey(_addDays(start, i)); dates.push({ date: k, future: k > today }) }
    _gridCache = { key: key, dates: dates }
    return dates
}

// numWeeks*7 cells, column 0 starting on a Sunday, ending on the Saturday of endDate's week:
// [{date, value, future}] with value = Number(dayMap[date]) || 0 (an object's .count is read too)
function buildGrid(dayMap, numWeeks, endDate) {
    const end = _isDate(endDate) ? endDate : new Date()
    const dates = _gridDates(numWeeks, end)
    const out = []
    for (let i = 0; i < dates.length; i++) {
        const key = dates[i].date
        const raw = dayMap ? dayMap[key] : 0
        const value = Number(raw !== null && typeof raw === "object" ? raw.count : raw) || 0
        out.push({ date: key, value: value, future: dates[i].future })
    }
    return out
}

// 0 for nothing, else 1..4 by share of the busiest day
function levelForCount(val, maxVal) {
    const v = Number(val) || 0, m = Number(maxVal) || 0
    if (v <= 0 || m <= 0) return 0
    return Math.max(1, Math.min(4, Math.ceil(4 * v / m)))
}

function _value(d) {
    if (d === null || typeof d !== "object") return Number(d) || 0
    for (const k of ["count", "score", "activeMin"]) if (d[k] !== undefined) return Number(d[k]) || 0
    return 0
}

// days: [{date, count|score|activeMin}] in date order, future cells allowed (skipped). {current, best}:
// a day counts when its value > 0; today still at 0 doesn't break the current streak.
function computeStreaks(days) {
    const list = (days || []).filter(d => !d.future)
    let best = 0, run = 0
    for (const d of list) { run = _value(d) > 0 ? run + 1 : 0; best = Math.max(best, run) }
    let current = 0, i = list.length - 1
    if (i >= 0 && _value(list[i]) <= 0) i--
    while (i >= 0 && _value(list[i]) > 0) { current++; i-- }
    return { current: current, best: best }
}

// one heatmap from the service's own history, the boot-log seed and local git commits.
// persistedDays: {date: {activeMin, codingMin}}; seedBoots: {date: minutes up}; localGitDays: {date: commits}.
// The seed fills only days with no recorded history. mode "coding" scores codingMin, else activeMin;
// each commit adds 15. → [{date, activeMin, codingMin, commits, score, level, future}]
function mergeSystemDays(persistedDays, seedBoots, localGitDays, numWeeks, mode, endDate) {
    const grid = buildGrid(null, numWeeks, endDate)
    const own = persistedDays || {}, seed = seedBoots || {}, git = localGitDays || {}
    const cells = grid.map(c => {
        const p = own[c.date]
        const activeMin = p ? (Number(p.activeMin) || 0) : Math.round(Number(seed[c.date]) || 0)
        const codingMin = p ? (Number(p.codingMin) || 0) : 0
        const commits = Number(git[c.date]) || 0
        const score = (mode === "coding" ? codingMin : activeMin) + commits * 15
        return { date: c.date, activeMin: activeMin, codingMin: codingMin, commits: commits, score: c.future ? 0 : score, level: 0, future: c.future }
    })
    const max = cells.reduce((m, c) => Math.max(m, c.score), 0)
    for (const c of cells) c.level = levelForCount(c.score, max)
    return cells
}

// 135 → "2h 15m", 42 → "42m", 120 → "2h"
function formatMinutes(mins) {
    const m = Math.max(0, Math.round(Number(mins) || 0))
    if (m < 60) return m + "m"
    return Math.floor(m / 60) + "h" + (m % 60 ? " " + (m % 60) + "m" : "")
}
