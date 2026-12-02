pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "library/LibraryLogic.js" as Logic

// LibraryService — local ~/Books index, public-domain search (Gutenberg/Standard Ebooks/Open Library/Archive),
// and strictly allowlisted HTTPS loan/store launchers. Zero credentials, zero scraping, argv-only Processes.
Singleton {
    id: root
    property int users: 0
    readonly property bool active: users > 0

    readonly property string dataRoot: (Quickshell.env("XDG_DATA_HOME") || (Quickshell.env("HOME") + "/.local/share")) + "/chameleon/library"
    property string booksDir: Quickshell.env("CHAMELEON_BOOKS_DIR") || (Quickshell.env("HOME") + "/Books")
    property string preferredReader: "auto"
    property var localBooks: []
    property var onlineBooks: []
    property var readLater: []
    property var readers: []
    property bool scanning: false
    property bool searching: false
    property bool downloading: false
    property string error: ""
    property string statusMessage: ""
    property string lastQuery: ""
    property string lastSource: "all"
    property bool dryRunExec: false
    property var lastExecCmd: []
    property bool _scannedOnce: false
    property bool _readLaterLoaded: false

    readonly property string activeReader: Logic.pickDefaultReader(readers, preferredReader)
    readonly property var readerChoices: Logic.availableReaders(readers)

    onUsersChanged: {
        if (users > 0 && !_scannedOnce) {
            _scannedOnce = true
            refreshLocal(false)
        }
    }

    function refreshLocal(force) {
        if (scanProc.running) return
        scanning = true
        error = ""
        const argv = ["python3", "-I", Quickshell.shellDir + "/tools/library-scan.py", "--dir", root.booksDir]
        if (force) argv.push("--force")
        else argv.push("--read-cache")
        scanProc.command = argv
        scanProc.running = true
    }

    function searchOnline(query, source) {
        const q = String(query || "").trim()
        const src = String(source || "all")
        lastQuery = q
        lastSource = src
        if (!q) { onlineBooks = []; error = ""; return }
        if (searchProc.running) searchProc.running = false
        searching = true
        error = ""
        searchProc.command = ["python3", "-I", Quickshell.shellDir + "/tools/library-fetch.py", "search", src, q]
        searchProc.running = true
    }

    function downloadBook(book) {
        if (!book || !book.downloadUrl) { error = "No downloadable public-domain file"; return false }
        if (!Logic.isPublicDomainDownloadUrl(book.downloadUrl)) {
            error = "Blocked non-public-domain or untrusted download host"
            return false
        }
        if (dlProc.running) return false
        downloading = true
        error = ""
        statusMessage = qsTr("Downloading %1…").arg(book.title || "book")
        dlProc.command = ["python3", "-I", Quickshell.shellDir + "/tools/library-fetch.py",
                          "download", book.downloadUrl, root.booksDir, Logic.safeSlug(book.title, book.author)]
        dlProc.running = true
        return true
    }

    function openBook(book, readerOverride) {
        if (!book || !book.path) { error = "Book has no local path"; return false }
        const rid = readerOverride || activeReader
        const argv = Logic.readerCommand(rid, book.path)
        if (!argv.length) { error = "Invalid reader or file path"; return false }
        lastExecCmd = argv
        error = ""
        statusMessage = qsTr("Opening in %1").arg(rid)
        if (!dryRunExec) Quickshell.execDetached(argv)
        return true
    }

    function openExternal(url) {
        if (!Logic.isAllowedUrl(url)) {
            error = "Blocked non-HTTPS or unlisted URL"
            return false
        }
        const argv = ["xdg-open", String(url)]
        lastExecCmd = argv
        error = ""
        if (!dryRunExec) Quickshell.execDetached(argv)
        return true
    }

    function isReadLater(book) {
        const k = Logic.bookKey(book)
        return k !== "" && readLater.some(b => Logic.bookKey(b) === k)
    }

    function toggleReadLater(book) {
        if (!book) return
        const k = Logic.bookKey(book)
        if (!k) return
        const idx = readLater.findIndex(b => Logic.bookKey(b) === k)
        const next = readLater.slice()
        if (idx >= 0) next.splice(idx, 1)
        else next.unshift({
            id: book.id || k, source: book.source || "local", title: book.title || "",
            author: book.author || "", format: book.format || "", path: book.path || "",
            isbn: book.isbn || "", summary: book.summary || "", coverPath: book.coverPath || "",
            coverUrl: book.coverUrl || "", publicDomain: Boolean(book.publicDomain),
            detailUrl: book.detailUrl || "", downloadUrl: book.downloadUrl || "", borrowUrl: book.borrowUrl || ""
        })
        readLater = next
        if (_readLaterLoaded) saveTimer.restart()
    }

    Process {
        id: scanProc
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const j = JSON.parse(text || "{}")
                    if (Array.isArray(j.books)) root.localBooks = j.books
                    if (Array.isArray(j.readers)) root.readers = j.readers
                    if (j.error) root.error = String(j.error)
                } catch (e) { root.error = "Local library index unreadable" }
            }
        }
        onExited: code => {
            root.scanning = false
            if (code !== 0 && !root.error) root.error = "library-scan failed (" + code + ")"
        }
    }

    Process {
        id: searchProc
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const j = JSON.parse(text || "{}")
                    root.onlineBooks = Array.isArray(j.books) ? j.books : []
                    if (Array.isArray(j.errors) && j.errors.length && root.onlineBooks.length === 0)
                        root.error = j.errors[0]
                } catch (e) { root.error = "Catalog search response invalid" }
            }
        }
        onExited: code => {
            root.searching = false
            if (code !== 0 && !root.error) root.error = "Online catalog search failed (" + code + ")"
        }
    }

    Process {
        id: dlProc
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const j = JSON.parse(text || "{}")
                    if (j.ok) {
                        root.statusMessage = qsTr("Saved to %1").arg(j.path || root.booksDir)
                        root.refreshLocal(true)
                    } else {
                        root.error = String(j.error || "Download failed")
                    }
                } catch (e) { root.error = "Download response invalid" }
            }
        }
        onExited: code => {
            root.downloading = false
            if (code !== 0 && !root.error) root.error = "Download failed (" + code + ")"
        }
    }

    Timer {
        id: saveTimer
        interval: 200
        onTriggered: readLaterFile.setText(JSON.stringify({ version: 1, books: root.readLater }, null, 2) + "\n")
    }

    FileView {
        id: readLaterFile
        path: root.dataRoot + "/read-later.json"
        preload: true
        printErrors: false
        atomicWrites: true
        onLoaded: {
            try {
                const j = JSON.parse(text() || "{}")
                if (Array.isArray(j.books)) root.readLater = j.books
            } catch (e) {}
            root._readLaterLoaded = true
        }
        onLoadFailed: root._readLaterLoaded = true
    }
}
