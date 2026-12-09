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
