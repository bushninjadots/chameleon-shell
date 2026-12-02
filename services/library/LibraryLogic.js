.pragma library

// LibraryLogic — pure URL allowlists, legal loan/store deep links, reader argv builders, and search/filter math
// for the safe library companion (chameleon-d1s). No credentials, no shadow libraries, no HTML scraping, HTTPS only.

var ALLOWED_HOSTS = [
    "gutendex.com",
    "gutenberg.org",
    "standardebooks.org",
    "openlibrary.org",
    "archive.org",
    "books.google.com",
    "libbyapp.com",
    "hoopladigital.com",
    "yourcloudlibrary.com",
    "cloudlibrary.com",
    "amazon.com",
    "play.google.com",
    "kobo.com",
    "bookshop.org",
    "everand.com",
    "perlego.com",
    "oreilly.com"
]

var DOWNLOAD_HOSTS = [
    "gutenberg.org",
    "standardebooks.org",
    "gutendex.com"
]

var LOCAL_EXTS = ["epub", "pdf", "mobi", "azw3", "fb2", "cbz"]

var READER_ORDER = ["foliate", "readest", "calibre", "xdg-open"]

var READER_META = {
    foliate: { id: "foliate", label: "FOLIATE", cmd: "foliate" },
    readest: { id: "readest", label: "READEST", cmd: "readest" },
    calibre: { id: "calibre", label: "CALIBRE", cmd: "ebook-viewer" },
    "xdg-open": { id: "xdg-open", label: "SYSTEM", cmd: "xdg-open" }
}

var SOURCE_LABELS = {
    local: "LOCAL",
    gutenberg: "GUTENBERG",
    standardebooks: "STD.EBOOKS",
    openlibrary: "OPENLIB",
    archive: "ARCHIVE"
}

function sourceLabel(src) {
    return SOURCE_LABELS[src] || String(src || "ONLINE").toUpperCase()
}

function readerLabel(id) {
    return READER_META[id] ? READER_META[id].label : String(id || "SYSTEM").toUpperCase()
}

function parseHost(url) {
    if (typeof url !== "string") return ""
    var s = url.trim()
    if (!s || /[\x00-\x1f\x7f\s<>\\]/.test(s)) return ""
    if (s.indexOf("https://") !== 0) return ""
    var rest = s.slice(8)
    var slash = rest.indexOf("/")
    var query = rest.indexOf("?")
    var hash = rest.indexOf("#")
    var end = rest.length
    if (slash >= 0 && slash < end) end = slash
    if (query >= 0 && query < end) end = query
    if (hash >= 0 && hash < end) end = hash
    var auth = rest.slice(0, end)
    if (!auth || auth.indexOf("@") >= 0) return ""
    var tail = rest.slice(end).toLowerCase()
    if (tail.indexOf("..") >= 0 || tail.indexOf("%2e%2e") >= 0) return ""
    var colon = auth.indexOf(":")
    var host = (colon >= 0 ? auth.slice(0, colon) : auth).toLowerCase()
    if (!host || host.indexOf("..") >= 0 || !/^[a-z0-9.-]+$/.test(host)) return ""
    if (host.charAt(0) === "." || host.charAt(host.length - 1) === ".") return ""
    return host
}

function hostMatches(host, allowlist) {
    if (!host || !allowlist) return false
    for (var i = 0; i < allowlist.length; i++) {
        var root = allowlist[i]
        if (host === root) return true
        if (host.length > root.length && host.slice(-(root.length + 1)) === "." + root) return true
    }
    return false
}

function isAllowedUrl(url) {
    var host = parseHost(url)
    return host !== "" && hostMatches(host, ALLOWED_HOSTS)
}

function isPublicDomainDownloadUrl(url) {
    if (typeof url !== "string") return false
    var host = parseHost(url)
    if (!host || !hostMatches(host, DOWNLOAD_HOSTS)) return false
    var slash = url.indexOf("/", 8)
    return slash > 8 && slash < url.length - 1
}

function safeSlug(title, author) {
    var raw = (String(author || "") + "-" + String(title || "book")).toLowerCase()
    var clean = raw.replace(/[^a-z0-9]+/g, "-").replace(/^-+|-+$/g, "")
    return (clean || "book").slice(0, 72)
}

function formatBytes(bytes) {
    var n = Number(bytes) || 0
    if (n <= 0) return ""
    if (n < 1024) return n + " B"
    if (n < 1048576) return Math.round(n / 1024) + " KB"
    return (n / 1048576).toFixed(1) + " MB"
}

function _searchTerms(book) {
    if (!book) return ""
    var parts = []
    if (book.title) parts.push(String(book.title))
    if (book.author && book.author !== "Unknown Author") parts.push(String(book.author))
    return encodeURIComponent(parts.join(" ").trim() || "books")
}

function legalLinks(book) {
    if (!book) return { loans: [], stores: [] }
    var q = _searchTerms(book)
    var isbn = book.isbn ? encodeURIComponent(String(book.isbn)) : q
    var loans = [
        { id: "libby", label: "Libby", url: "https://libbyapp.com/search/query-" + q + "/page-1" },
        { id: "hoopla", label: "Hoopla", url: "https://www.hoopladigital.com/search?q=" + q + "&scope=everything&type=direct" },
        { id: "cloudlibrary", label: "CloudLibrary", url: "https://ebook.yourcloudlibrary.com/search?q=" + q }
    ]
    if (book.borrowUrl && isAllowedUrl(book.borrowUrl)) {
        loans.unshift({ id: "archive", label: "Archive Loan", url: book.borrowUrl })
    }
    var stores = [
        { id: "bookshop", label: "Bookshop", url: "https://bookshop.org/beta-search?keywords=" + q },
        { id: "kobo", label: "Kobo", url: "https://www.kobo.com/us/en/search?query=" + q },
        { id: "playbooks", label: "Play Books", url: "https://play.google.com/store/search?q=" + q + "&c=books" },
        { id: "kindle", label: "Kindle", url: "https://www.amazon.com/s?k=" + isbn + "&i=digital-text" },
        { id: "everand", label: "Everand", url: "https://www.everand.com/search?query=" + q },
        { id: "perlego", label: "Perlego", url: "https://www.perlego.com/search?query=" + q },
        { id: "oreilly", label: "O'Reilly", url: "https://www.oreilly.com/search/?q=" + q }
    ]
    return {
        loans: loans.filter(function (l) { return isAllowedUrl(l.url) }),
        stores: stores.filter(function (s) { return isAllowedUrl(s.url) })
    }
}

function readerCommand(readerId, filePath) {
    if (typeof filePath !== "string" || !filePath || filePath.indexOf("\0") >= 0) return []
    var id = READER_META[readerId] ? readerId : "xdg-open"
    return [READER_META[id].cmd, filePath]
}

function pickDefaultReader(readers, preferred) {
    var list = Array.isArray(readers) ? readers : []
    if (preferred && preferred !== "auto" && list.indexOf(preferred) >= 0) return preferred
    for (var i = 0; i < READER_ORDER.length; i++) {
        if (list.indexOf(READER_ORDER[i]) >= 0) return READER_ORDER[i]
    }
    return "xdg-open"
}

function availableReaders(readers) {
    var list = Array.isArray(readers) ? readers : []
    var out = []
    for (var i = 0; i < READER_ORDER.length; i++) {
        var id = READER_ORDER[i]
        if (list.indexOf(id) >= 0 || id === "xdg-open") out.push(READER_META[id])
    }
    return out
}

function _normKey(book) {
    var t = String((book && book.title) || "").toLowerCase().replace(/[^a-z0-9]+/g, " ").trim()
    var a = String((book && book.author) || "").toLowerCase().replace(/[^a-z0-9]+/g, " ").trim()
    return t + "|" + a
}

function bookKey(book) {
    if (!book) return ""
    return String(book.id || book.path || book.detailUrl || _normKey(book))
}

function _matchesQuery(book, q) {
    if (!q) return true
    var hay = [book.title, book.author, book.format, book.source, book.isbn, book.summary].join(" ").toLowerCase()
    var tokens = q.toLowerCase().trim().split(/\s+/)
    for (var i = 0; i < tokens.length; i++) {
        if (tokens[i] && hay.indexOf(tokens[i]) < 0) return false
    }
    return true
}

function mergeAndFilter(localBooks, onlineBooks, readLaterList, opts) {
    var o = opts || {}
    var tab = o.tab || "local"
    var q = String(o.query || "").trim()
    var src = o.sourceFilter || "all"
    var fmt = o.formatFilter || "all"

    var savedMap = {}
    var saved = Array.isArray(readLaterList) ? readLaterList : []
    for (var s = 0; s < saved.length; s++) savedMap[bookKey(saved[s])] = true

    var pool = []
    if (tab === "local") pool = Array.isArray(localBooks) ? localBooks.slice() : []
    else if (tab === "saved") pool = saved.slice()
    else pool = Array.isArray(onlineBooks) ? onlineBooks.slice() : []

    var seen = {}
    var localKeys = {}
    if (tab === "online" && Array.isArray(localBooks)) {
        for (var l = 0; l < localBooks.length; l++) localKeys[_normKey(localBooks[l])] = true
    }

    var out = []
    for (var i = 0; i < pool.length; i++) {
        var b = pool[i]
        if (!b) continue
        var k = bookKey(b)
        var nk = _normKey(b)
        if (seen[k]) continue
        seen[k] = true
        if (src !== "all" && (b.source || "local") !== src) continue
        if (fmt === "other") {
            var bf = String(b.format || "").toLowerCase()
            if (bf === "epub" || bf === "pdf") continue
        } else if (fmt !== "all" && String(b.format || "").toLowerCase() !== fmt) {
            continue
        }
        if (tab !== "online" && !_matchesQuery(b, q)) continue
        var copy = Object.assign({}, b)
        copy.isSaved = Boolean(savedMap[k])
        copy.ownedLocally = Boolean(localKeys[nk]) || b.source === "local"
        out.push(copy)
    }
    return out
}
