.pragma library
.import "StateDiff.js" as SD
.import "StateHelpers.js" as H

// EditJournal — the SYS.CFG session undo (ShellState.beginEditSession / revertSession). Pure: each change to a domain
// becomes one entry of leaf paths with their old and new values; revert walks the entries newest first and puts a
// path back only while it still holds what that entry wrote, so a value changed from outside the session (IPC, or
// after the entry) is kept. Capped at MAX path records: the oldest entries roll off, the latest stay undoable.

var MAX = 500

function _at(o, path) {
    for (const p of path) { if (o === null || typeof o !== "object" || Array.isArray(o)) return undefined; o = o[p] }
    return o
}
function _put(o, path, v) {
    for (let i = 0; i < path.length - 1; i++) {
        if (o[path[i]] === null || typeof o[path[i]] !== "object" || Array.isArray(o[path[i]])) o[path[i]] = {}
        o = o[path[i]]
    }
    if (v === undefined) delete o[path[path.length - 1]]; else o[path[path.length - 1]] = v
}
function _same(a, b) { return a === b || JSON.stringify(a) === JSON.stringify(b) }
function _copy(v) { return v === undefined ? undefined : H.clone(v) }   // leaf values only (the library clone)

function size(journal) { let n = 0; for (const e of journal) n += e.changes.length; return n }

// returns the new journal (the input is not modified)
function record(journal, file, before, after) {
    const changes = []
    for (const path of SD.changedPaths(before, after)) {
        if (path.length === 0) continue   // whole-domain swaps (first load) are not edits
        changes.push({ path: path, old: _copy(_at(before, path)), now: _copy(_at(after, path)) })
    }
    if (!changes.length) return journal
    const next = journal.concat([{ file: file, changes: changes }])
    while (next.length > 1 && size(next) > MAX) next.shift()
    return next
}

// domains: CLONES of the live domains, edited in place. Returns the files that changed.
function revert(journal, domains) {
    const touched = {}
    for (let i = journal.length - 1; i >= 0; i--) {
        const e = journal[i], d = domains[e.file]
        if (!d) continue
        for (const c of e.changes) {
            if (!_same(_at(d, c.path), c.now)) continue
            _put(d, c.path, c.old)
            touched[e.file] = true
        }
    }
    return Object.keys(touched)
}


// Persistent history uses the same conflict-aware leaf operations as session undo.
function applyEntry(entry, domain, reverse) {
    const applied = []
    for (const c of entry.changes) {
        const expected = reverse ? c.now : c.old
        if (!_same(_at(domain, c.path), expected)) continue
        _put(domain, c.path, _copy(reverse ? c.old : c.now))
        applied.push(c)
    }
    return { file: entry.file, changes: applied }
}

function trimHistory(stack) {
    const out = stack.slice(-MAX)
    while (out.length && (size(out) > MAX || JSON.stringify(out).length > 256000)) out.shift()
    return out
}

function decodeHistory(raw, domains) {
    const empty = { undo: [], redo: [] }
    if (typeof raw !== "string" || raw.length > 600000) return empty
    try {
        const data = JSON.parse(raw)
        if (!data || data.version !== 1) return empty
        function safeValue(v, depth) {
            if (depth > 16) return false
            if (v === null || typeof v !== "object") return true
            return Object.keys(v).every(k => !["__proto__", "constructor", "prototype"].includes(k) && safeValue(v[k], depth + 1))
        }
        function clean(stack) {
            if (!Array.isArray(stack)) return []
            return trimHistory(stack.filter(e => e && domains.includes(e.file) && Array.isArray(e.changes) && e.changes.length &&
                e.changes.every(c => c && Array.isArray(c.path) && c.path.length > 0 && c.path.length <= 16 &&
                    c.path.every(k => typeof k === "string" && k.length > 0 && k.length <= 512 && !["__proto__", "constructor", "prototype"].includes(k)) &&
                    safeValue(c.old, 0) && safeValue(c.now, 0))))
        }
        return { undo: clean(data.undo), redo: clean(data.redo) }
    } catch (e) { return empty }
}
