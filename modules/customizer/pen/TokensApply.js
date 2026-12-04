.pragma library
.import "../../../services/state/StateValidator.js" as V

// TokensApply — checks an edited tokens JSON before anything is written. Returns { error } or { writes: [{ file, path,
// value }] }: one write per top-level key, each checked by StateValidator (the same checks ShellState.set runs), so a
// bad key anywhere rejects the whole edit and nothing is half-applied.
var domains = ["layout", "geometry", "theme"]

function plan(text, domain) {
    if (String(text).length > 524288) return { error: "[!] JSON is larger than 512 KB" }
    var data
    try { data = JSON.parse(text) } catch (e) { return { error: "[!] " + e.message } }
    if (data === null || typeof data !== "object" || Array.isArray(data)) return { error: "[!] expected a JSON object" }
    var byFile = {}
    if (domain === "all") {
        for (var k in data) {
            if (!Object.prototype.hasOwnProperty.call(data, k)) continue
            if (domains.indexOf(k) < 0) return { error: "[!] unknown top-level key '" + k + "' (expected " + domains.join("|") + ")" }
            if (data[k] === null || typeof data[k] !== "object" || Array.isArray(data[k])) return { error: "[!] " + k + " must be an object" }
            byFile[k] = data[k]
        }
    } else if (domains.indexOf(domain) >= 0) byFile[domain] = data
    else return { error: "[!] unknown domain '" + domain + "'" }

    var writes = []
    for (var file in byFile) {
        var obj = byFile[file]
        for (var key in obj) {
            if (!Object.prototype.hasOwnProperty.call(obj, key) || key === "version") continue
            var err = V.checkPath(file, key) || V.checkValue(file, key, obj[key])
            if (err) return { error: "[!] " + file + ": " + err.replace(/^ERR: /, "") }
            writes.push({ file: file, path: key, value: obj[key] })
        }
    }
    if (writes.length === 0) return { error: "[!] nothing to apply" }
    return { writes: writes }
}
