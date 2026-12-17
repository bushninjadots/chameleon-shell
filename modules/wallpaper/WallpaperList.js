.pragma library
.import "InkplateEngine.js" as IE

// WallpaperList — builds the InkplateStage list entries for local and Wallhaven sources.
// Local entries are cached by path so filtering/searching and re-sorting 3,500 wallpapers does not
// rebuild every title, search key and thumbnail URL on each keystroke.

function localEntries(list, cache, thumbFor, q, starOnly, stars) {
    const out = []
    for (let i = 0; i < list.length; i++) {
        const path = String(list[i] || "")
        if (starOnly && stars.indexOf(path) === -1) continue
        let e = cache[path]
        if (!e) {
            const title = IE.displayName(path)
            e = { entry: path, path: path, title: title, key: (title + " " + path).toLowerCase(),
                  thumb: thumbFor(path), isRemote: false }
            cache[path] = e
        }
        if (!q || e.key.indexOf(q) !== -1) out.push(e)
    }
    return out
}

function remoteEntries(list, q) {
    const out = []
    for (let i = 0; i < list.length; i++) {
        const it = list[i]
        const path = String(it.localPath || it.thumbs?.large || it.id || "")
        const title = String(it.id || "Wallhaven")
        if (q && (title + " " + path).toLowerCase().indexOf(q) === -1) continue
        out.push({ entry: it, path: path, title: title,
                   thumb: String(it.thumb || it.thumbs?.small || it.thumbs?.original || ""), isRemote: true })
    }
    return out
}
