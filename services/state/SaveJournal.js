.pragma library

// SaveJournal — one change that touches several settings files (a preset, a setup, a reset) lands whole or not at all.
// StateStore writes the new text of every file here first (state/pending-save.json), then the files, then empties it.
// If the shell dies in between, the next start finds the journal and finishes the job.
// The document: { id, files: { <domain>: { was: [hash, …], text } } }; was = what the file may still hold from before.

// the journal for one more round of files; `left` names the ones from earlier rounds that are not on disk yet
function add(doc, batch, disk, left, hash) {
    var files = {}, old = (doc && doc.files) || {}
    for (var k in old) if (left[k]) files[k] = old[k]
    for (var f in batch) {
        var was = files[f] ? files[f].was.slice() : [], now = hash(clean(disk[f]))
        if (was.indexOf(now) < 0) was.push(now)
        files[f] = { was: was, text: batch[f] }
    }
    return { id: ((doc && doc.id) || 0) + 1, files: files }
}

// What the next start has to write: { doc, left: { <domain>: text } }, or null when there is nothing to finish. A file that
// holds neither its old nor its new text was changed by someone else since (a restored snapshot, an editor): then the
// journal is out of date and nothing is touched.
function recover(text, disk, known, hash) {
    var doc = null
    try { doc = JSON.parse(text) } catch (e) { return null }
    if (!doc || typeof doc !== "object" || !doc.files || typeof doc.files !== "object") return null
    var left = {}, some = false
    for (var f of Object.keys(doc.files)) {
        var e = doc.files[f]
        if (known.indexOf(f) < 0 || !e || typeof e.text !== "string" || !Array.isArray(e.was)) return null
        var now = clean(disk[f])
        if (now === clean(e.text)) continue
        if (e.was.indexOf(hash(now)) < 0) return null
        left[f] = e.text; some = true
    }
    return some ? { doc: { id: Number(doc.id) || 0, files: doc.files }, left: left } : null
}

// FileView may suppress a save event when setText receives its current text after a failed write.
// Alternate between the intended JSON and the same JSON with one extra trailing newline to force a retry.
function retryText(current, next) { return String(current) === String(next) ? String(next) + "\n" : String(next) }

function clean(text) { return String(text || "").trim() }
