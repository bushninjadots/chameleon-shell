.pragma library

// FileUrl — a file path as an address an Image can open. A bare "file://" + path breaks on names with #, ? or %.
function of(path) {
    var s = String(path || "")
    if (!s || s.indexOf("file://") === 0) return s
    return "file://" + s.replace(/%/g, "%25").replace(/#/g, "%23").replace(/\?/g, "%3F")
}
