.pragma library

function decodeUrlPath(value, home) {
    let path = String(value || "").trim()
    if (/^file:\/\//i.test(path)) {
        const local = path.match(/^file:\/\/(?:localhost)?(\/.*)$/i)
        if (!local) return ""
        try { path = decodeURIComponent(local[1]) } catch (_) { return "" }
    } else if (/^[a-z][a-z0-9+.-]*:/i.test(path)) return ""
    return path.replace(/^~(?=\/|$)/, home)
}

// "wall 2" before "wall 10", as a person counts
function naturalCompare(a, b) {
    const x = a.toLowerCase().match(/\d+|\D+/g) || [], y = b.toLowerCase().match(/\d+|\D+/g) || []
    for (let i = 0; i < Math.min(x.length, y.length); i++) {
        if (x[i] === y[i]) continue
        const m = Number(x[i]), n = Number(y[i])
        if (m === m && n === n && m !== n) return m - n
        return x[i].localeCompare(y[i]) || a.localeCompare(b)
    }
    return x.length - y.length || a.localeCompare(b)
}

function classify(entry, minW, minH, portraitOk) {
    if (entry.pending) return "pending"
    if (entry.w <= 0 || entry.h <= 0) return "invalid"
    if (!portraitOk && entry.h > entry.w) return "portrait"
    if (entry.w >= minW && entry.h >= minH) return "pass"
    return entry.w * 4 >= minW && entry.h * 4 >= minH ? "upscalable" : "small"
}

function reorderQueue(queue, path, delta) {
    const next = Array.isArray(queue) ? queue.slice() : []
    const from = next.indexOf(path)
    const to = from + (Number(delta) < 0 ? -1 : 1)
    if (from < 0 || to < 0 || to >= next.length) return next
    const item = next[from]
    next.splice(from, 1)
    next.splice(to, 0, item)
    return next
}

// Normalize Wallpaper Studio job completion and FailedToStart fallback state.
function finish(action, pendingOutput, command, exitCode, failedToStart, reason) {
    if (!action) return null
    const success = !failedToStart && exitCode === 0
    const argv = Array.isArray(command) ? command : []
    const executable = argv.length ? String(argv[0]).split("/").pop() : "external command"
    return {
        action: action,
        failedToStart: failedToStart,
        progress: success ? 1 : 0,
        statusError: failedToStart || exitCode !== 0,
        statusLine: failedToStart ? "Tool not found or failed to start: " + executable : success ? "" : String(reason || ""),
        output: success ? String(pendingOutput || "") : "",
        rescan: success && (action === "save" || action === "gallery" || action === "check" || action === "index")
    }
}
