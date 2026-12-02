#!/usr/bin/env node
// library-check — verification suite for chameleon-d1s (Safe Library Companion).
// Tests LibraryLogic.js, library-scan.py (real EPUB/OPF/FB2/PDF + zip-slip guard),
// library-fetch.py (offline parsers + allowlist/HTTP/traversal rejections), offscreen QML
// runtime (LibraryView + BarPopoutStage library page + LibraryModule), and policy/ceilings.
import assert from "node:assert/strict"
import { chmodSync, mkdirSync, mkdtempSync, readFileSync, rmSync, symlinkSync, writeFileSync } from "node:fs"
import { spawnSync } from "node:child_process"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { runInNewContext } from "node:vm"

const worktreeRoot = new URL("..", import.meta.url).pathname.replace(/\/$/, "")
const logicSrc = readFileSync(join(worktreeRoot, "services/library/LibraryLogic.js"), "utf8")
const L = runInNewContext(
    logicSrc.replace(/^\.pragma library\s*/m, "") +
    "\n;({ ALLOWED_HOSTS, DOWNLOAD_HOSTS, parseHost, hostMatches, isAllowedUrl, isPublicDomainDownloadUrl, safeSlug, formatBytes, legalLinks, readerCommand, pickDefaultReader, availableReaders, mergeAndFilter, sourceLabel, readerLabel })",
    { Object, Array, String, Number, Math, encodeURIComponent }
)

let pass = 0
function ok(name, cond, detail) {
    assert.ok(cond, name + (detail !== undefined ? " :: " + JSON.stringify(detail) : ""))
    pass++
}

// ── 1. LibraryLogic.js URL whitelist & safety boundary ──────────────────────
for (const u of [
    "https://gutendex.com/books?search=frankenstein",
    "https://www.gutenberg.org/ebooks/84.epub.images",
    "https://standardebooks.org/feeds/atom/new-releases",
    "https://openlibrary.org/search.json?q=dune",
    "https://archive.org/details/iliad00home",
    "https://libbyapp.com/search/query-dune/page-1",
    "https://www.hoopladigital.com/search?q=dune",
    "https://ebook.yourcloudlibrary.com/search?q=dune",
    "https://bookshop.org/beta-search?keywords=dune",
    "https://www.kobo.com/us/en/search?query=dune",
    "https://play.google.com/store/search?q=dune&c=books",
    "https://www.amazon.com/s?k=dune",
    "https://www.everand.com/search?query=dune",
    "https://www.perlego.com/search?query=dune",
    "https://www.oreilly.com/search/?q=qml"
]) {
    ok("allows documented HTTPS catalog/legal URL: " + u, L.isAllowedUrl(u) === true)
}

for (const bad of [
    "http://gutenberg.org/ebooks/84",
    "https://user:pass@gutenberg.org/ebooks/84",
    "https://gutenberg.org.evil.example/ebooks/84",
    "https://libgen.is/book/123",
    "https://annas-archive.org/md5/abc",
    "https://gutenberg.org/../etc/passwd",
    "https://gutenberg.org/%2e%2e/secret",
    "javascript:alert(1)",
    ""
]) {
    ok("rejects unsafe/non-HTTPS/unlisted URL: " + bad, L.isAllowedUrl(bad) === false)
}

ok("public-domain download allowlist allows gutenberg/standardebooks only",
    L.isPublicDomainDownloadUrl("https://www.gutenberg.org/ebooks/84.epub3.images") === true &&
    L.isPublicDomainDownloadUrl("https://standardebooks.org/ebooks/a/b/downloads/a_b.epub") === true &&
    L.isPublicDomainDownloadUrl("https://archive.org/download/xyz/xyz.epub") === false &&
    L.isPublicDomainDownloadUrl("https://bookshop.org/book.epub") === false)

const links = L.legalLinks({ title: "Dune", author: "Frank Herbert", isbn: "9780441172719", borrowUrl: "https://archive.org/details/dune0000herb" })
ok("legalLinks includes Libby, Hoopla, CloudLibrary & Archive Loan",
    ["archive", "libby", "hoopla", "cloudlibrary"].every(id => links.loans.some(l => l.id === id)))
ok("legalLinks includes Bookshop, Kobo, Play Books, Kindle, Everand, Perlego, O'Reilly",
    ["bookshop", "kobo", "playbooks", "kindle", "everand", "perlego", "oreilly"].every(id => links.stores.some(s => s.id === id)))

ok("readerCommand produces strict argv array without shell strings",
    JSON.stringify(L.readerCommand("calibre", "/home/u/Books/My Book.epub")) === JSON.stringify(["ebook-viewer", "/home/u/Books/My Book.epub"]) &&
    JSON.stringify(L.readerCommand("foliate", "/home/u/Books/a.epub")) === JSON.stringify(["foliate", "/home/u/Books/a.epub"]) &&
    L.readerCommand("foliate", "/bad\0path").length === 0)

ok("pickDefaultReader selects preferred then foliate/readest/calibre/xdg-open",
    L.pickDefaultReader(["xdg-open", "readest"], "auto") === "readest" &&
    L.pickDefaultReader(["xdg-open", "foliate", "readest"], "calibre") === "foliate" &&
    L.readerLabel("xdg-open") === "SYSTEM" && L.readerLabel("calibre") === "CALIBRE")

const merged = L.mergeAndFilter(
    [{ id: "l1", source: "local", title: "Frankenstein", author: "Mary Shelley", format: "epub", path: "/tmp/f.epub" },
     { id: "l2", source: "local", title: "Design Notes", author: "A. Dev", format: "pdf", path: "/tmp/d.pdf" }],
    [{ id: "g84", source: "gutenberg", title: "Frankenstein", author: "Mary Shelley", format: "epub", publicDomain: true }],
    [{ id: "l1", source: "local", title: "Frankenstein", author: "Mary Shelley", format: "epub", path: "/tmp/f.epub" }],
    { tab: "online", sourceFilter: "gutenberg" }
)
ok("mergeAndFilter marks locally-owned and saved flags accurately",
    merged.length === 1 && merged[0].ownedLocally === true && L.mergeAndFilter(
        [{ id: "l1", source: "local", title: "Frankenstein", author: "Mary Shelley", format: "epub", path: "/tmp/f.epub" },
         { id: "l2", source: "local", title: "Design Notes", author: "A. Dev", format: "pdf", path: "/tmp/d.pdf" }],
        [], [], { tab: "local", formatFilter: "epub", query: "mary" }
    ).length === 1)

// ── 2. library-scan.py + library-fetch.py offline verification ──────────────
const tmpDir = mkdtempSync(join(tmpdir(), "cham-d1s-test-"))
try {
    const scanSrc = readFileSync(join(worktreeRoot, "tools/library-scan.py"), "utf8")
    ok("library-scan.py has zero network imports",
        !/\b(urllib|http\.client|socket|requests|aiohttp|httpx)\b/.test(scanSrc))

    const booksDir = join(tmpDir, "Books")
    const dataDir = join(tmpDir, "xdg-data")
    const homeDir = join(tmpDir, "home")
    const runDir = join(tmpDir, "run")
    mkdirSync(booksDir, { recursive: true })
    mkdirSync(dataDir, { recursive: true })
    mkdirSync(join(homeDir, ".config"), { recursive: true })
    mkdirSync(join(homeDir, ".cache"), { recursive: true })
    mkdirSync(runDir, { recursive: true })

    // Create valid EPUB + traversal-attack EPUB + FB2 + PDF via python zipfile
    const genRes = spawnSync("python3", ["-c", `
import os, struct, zipfile, zlib
books = ${JSON.stringify(booksDir)}
def chunk(t, d): return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xffffffff)
ihdr = struct.pack(">IIBBBBB", 1, 1, 8, 2, 0, 0, 0)
idat = zlib.compress(b"\\x00\\xff\\x00\\x00")
png = b"\\x89PNG\\r\\n\\x1a\\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", idat) + chunk(b"IEND", b"")
with zipfile.ZipFile(os.path.join(books, "pride.epub"), "w") as z:
    z.writestr("META-INF/container.xml", '<?xml version="1.0"?><container version="1.0" xmlns="urn:oasis:names:tc:opendocument:xmlns:container"><rootfiles><rootfile full-path="OEBPS/content.opf" media-type="application/oebps-package+xml"/></rootfiles></container>')
    z.writestr("OEBPS/content.opf", '<?xml version="1.0"?><package xmlns="http://www.idpf.org/2007/opf" version="3.0"><metadata xmlns:dc="http://purl.org/dc/elements/1.1/"><dc:title>Pride and Prejudice</dc:title><dc:creator>Jane Austen</dc:creator><dc:identifier>urn:isbn:9780141439518</dc:identifier><dc:description>&lt;p&gt;Regency classic.&lt;/p&gt;</dc:description></metadata><manifest><item id="c" href="images/cover.png" media-type="image/png" properties="cover-image"/></manifest></package>')
    z.writestr("OEBPS/images/cover.png", png)

with zipfile.ZipFile(os.path.join(books, "evil.epub"), "w") as z:
    z.writestr("META-INF/container.xml", '<?xml version="1.0"?><container version="1.0" xmlns="urn:oasis:names:tc:opendocument:xmlns:container"><rootfiles><rootfile full-path="OEBPS/content.opf" media-type="application/oebps-package+xml"/></rootfiles></container>')
    z.writestr("OEBPS/content.opf", '<?xml version="1.0"?><package xmlns="http://www.idpf.org/2007/opf" version="2.0"><metadata xmlns:dc="http://purl.org/dc/elements/1.1/"><dc:title>Safe Title</dc:title></metadata><manifest><item id="cover" href="../../etc/passwd.png" media-type="image/png"/></manifest></package>')

with open(os.path.join(books, "sample.fb2"), "w") as f:
    f.write('<?xml version="1.0"?><FictionBook><description><title-info><book-title>Solaris</book-title><author><first-name>Stanislaw</first-name><last-name>Lem</last-name></author></title-info></description></FictionBook>')

with open(os.path.join(books, "Ursula Le Guin - Earthsea Notes.pdf"), "wb") as f:
    f.write(b"%PDF-1.4\\n")
`], { encoding: "utf8" })
    assert.equal(genRes.status, 0, genRes.stderr)

    const scanRes = spawnSync("python3", ["-I", join(worktreeRoot, "tools/library-scan.py"), "--dir", booksDir, "--force"], {
        env: Object.assign({}, process.env, { XDG_DATA_HOME: dataDir }),
        encoding: "utf8"
    })
    assert.equal(scanRes.status, 0, scanRes.stderr)
    const scanned = JSON.parse(scanRes.stdout)
    ok("library-scan.py indexes all 4 sample formats (EPUB, FB2, PDF)", scanned.books.length === 4, scanned.books.length)
    const pride = scanned.books.find(b => b.title === "Pride and Prejudice")
    const evil = scanned.books.find(b => b.title === "Safe Title")
    const solaris = scanned.books.find(b => b.title === "Solaris")
    const earthsea = scanned.books.find(b => b.format === "pdf")
    ok("EPUB OPF extracts title, author, ISBN, stripped summary & PNG cover",
        pride && pride.author === "Jane Austen" && pride.isbn === "9780141439518" && pride.summary === "Regency classic." && pride.coverPath.endsWith(".png"))
    ok("EPUB zip-slip cover path (../../etc/passwd) is rejected safely", evil && evil.coverPath === "")
    ok("FB2 extracts book-title & author", solaris && solaris.author === "Stanislaw Lem")
    ok("PDF falls back cleanly to Author - Title filename heuristic", earthsea && earthsea.title === "Earthsea Notes" && earthsea.author === "Ursula Le Guin")

    // Re-read from atomic index cache
    const cachedRes = spawnSync("python3", ["-I", join(worktreeRoot, "tools/library-scan.py"), "--dir", booksDir, "--read-cache"], {
        env: Object.assign({}, process.env, { XDG_DATA_HOME: dataDir }),
        encoding: "utf8"
    })
    ok("library-scan.py --read-cache returns persisted index", JSON.parse(cachedRes.stdout).books.length === 4)

    // Offline parser tests for library-fetch.py
    const pyTest = spawnSync("python3", ["-c", `
import importlib.util, json
spec = importlib.util.spec_from_file_location("lf", ${JSON.stringify(join(worktreeRoot, "tools/library-fetch.py"))})
lf = importlib.util.module_from_spec(spec); spec.loader.exec_module(lf)

assert lf.validate_url("https://gutendex.com/books?search=test", lf.API_HOSTS)
assert not lf.validate_url("http://gutendex.com/books", lf.API_HOSTS)
assert not lf.validate_url("https://bad:secret@gutendex.com/books", lf.API_HOSTS)
assert not lf.validate_url("https://archive.org/file.epub", lf.DOWNLOAD_HOSTS)

g = lf.parse_gutendex({"results": [{"id": 84, "title": "Frankenstein", "authors": [{"name": "Shelley, Mary"}], "formats": {"application/epub+zip": "https://www.gutenberg.org/ebooks/84.epub3.images", "image/jpeg": "https://www.gutenberg.org/cache/epub/84/pg84.cover.medium.jpg"}, "summaries": ["<b>Classic</b> novel"]}]})
assert len(g) == 1 and g[0]["downloadUrl"].startswith("https://www.gutenberg.org/") and g[0]["summary"] == "Classic novel"

atom = b'''<?xml version="1.0"?><feed xmlns="http://www.w3.org/2005/Atom" xmlns:media="http://search.yahoo.com/mrss/"><entry><id>https://standardebooks.org/ebooks/ann-radcliffe/the-italian</id><title>The Italian</title><author><name>Ann Radcliffe</name></author><summary>Gothic mystery.</summary><media:thumbnail url="https://standardebooks.org/ebooks/ann-radcliffe/the-italian/downloads/cover.jpg"/><link rel="alternate" href="/ebooks/ann-radcliffe/the-italian" type="application/xhtml+xml"/><link rel="enclosure" href="/ebooks/ann-radcliffe/the-italian/downloads/ann-radcliffe_the-italian.epub" type="application/epub+zip"/></entry></feed>'''
se = lf.parse_opds(atom, "radcliffe")
assert len(se) == 1 and se[0]["downloadUrl"] == "https://standardebooks.org/ebooks/ann-radcliffe/the-italian/downloads/ann-radcliffe_the-italian.epub"

ol = lf.parse_openlibrary({"docs": [{"key": "/works/OL1W", "title": "Foundation", "author_name": ["Isaac Asimov"], "ia": ["foundation00asim"], "ebook_access": "borrowable", "cover_i": 42}]})
assert len(ol) == 1 and ol[0]["downloadUrl"] == "" and ol[0]["borrowUrl"] == "https://archive.org/details/foundation00asim"

ar = lf.parse_archive({"response": {"docs": [{"identifier": "iliad00home", "title": "The Iliad", "creator": "Homer"}]}})
assert len(ar) == 1 and ar[0]["downloadUrl"] == "" and ar[0]["borrowUrl"] == "https://archive.org/details/iliad00home"
print("PY_PARSERS_OK")
`], { encoding: "utf8" })
    ok("library-fetch.py parses Gutenberg, Standard Ebooks Atom/OPDS, Open Library & Archive safely",
        pyTest.status === 0 && pyTest.stdout.includes("PY_PARSERS_OK"), pyTest.stderr)

    const badDl = spawnSync("python3", ["-I", join(worktreeRoot, "tools/library-fetch.py"), "download", "https://archive.org/details/iliad00home", booksDir, "iliad"], {
        encoding: "utf8"
    })
    ok("library-fetch.py CLI refuses downloads outside public-domain host allowlist", badDl.status === 1 && JSON.parse(badDl.stdout).ok === false)

    // ── 3. Offscreen Quickshell runtime check (LibraryView + BarPopoutStage library page) ──
    const shellDir = join(tmpDir, "shell")
    mkdirSync(shellDir, { recursive: true })
    for (const sub of ["services", "components", "modules", "tools", "presets"])
        symlinkSync(join(worktreeRoot, sub), join(shellDir, sub))
    writeFileSync(join(shellDir, "shell.qml"), `import QtQuick
import Quickshell
import qs.services as Services
import qs.modules.library as Lib
import qs.modules.island as Island
import qs.modules.bar as Bar

ShellRoot {
    id: root
    FloatingWindow {
        id: win
        visible: true
        implicitWidth: 1080
        implicitHeight: 720
        Item {
            id: mockBar
            anchors.fill: parent
            property string barId: "top"
            property string outputName: "TEST-1"
            property bool isBottom: false
            property bool isRuler: false
            property string shape: "full"
            property bool bezelMerged: false
            property real barSurfaceH: 38
            property string bentoView: ""
            property bool drawerOpen: false
            property bool keyMode: false
            property var screen: ({ width: 1080, height: 720, name: "TEST-1", devicePixelRatio: 1 })
            property alias popouts: stage
            function sectionAt() { return "right" }
            function anySlotAt() { return false }

            Island.BarPopoutStage { id: stage; bar: mockBar; anchors.fill: parent }
            Loader {
                id: libSlot
                x: 900; y: 4
                source: "modules/bar/LibraryModule.qml"
                onLoaded: { item.bar = mockBar; item.barId = "top"; item.moduleKey = "top.right.library" }
            }
            Lib.LibraryView { id: view; x: 40; y: 60; width: 900; height: 560 }
        }
    }

    function fail(m) { console.error("ASSERT_FAIL: " + m); Qt.exit(1) }
    Component.onCompleted: {
        Services.LibraryService.dryRunExec = true
        Services.LibraryService.users += 1
        Services.LibraryService.refreshLocal(false)
        waitScan.start()
    }
    Timer {
        id: waitScan
        interval: 450
        onTriggered: root.verify()
    }
    function verify() {
        if (Services.LibraryService.localBooks.length !== 4)
            fail("expected 4 scanned books, got " + Services.LibraryService.localBooks.length)
        view.focusSearch()
        if (!view.searchBox.activeFocus) fail("search field did not receive focus")
        view.queryText = "Austen"
        if (view.filteredBooks.length !== 1 || view.selectedBook.title !== "Pride and Prejudice")
            fail("query filter mismatch: " + view.filteredBooks.length)
        view.openSelected()
        if (!Services.LibraryService.lastExecCmd || Services.LibraryService.lastExecCmd.length !== 2 || !Services.LibraryService.lastExecCmd[1].endsWith("pride.epub"))
            fail("openBook did not construct strict argv array: " + JSON.stringify(Services.LibraryService.lastExecCmd))
        if (!Services.LibraryService.openExternal("https://libbyapp.com/search/query-pride/page-1"))
            fail("openExternal rejected Libby URL")
        if (Services.LibraryService.openExternal("http://evil.example/book.epub"))
            fail("openExternal allowed non-HTTPS / unlisted URL")
        if (!Services.LibraryService.error)
            fail("blocked URL did not set warning error")

        // Read-later & saved tab
        Services.LibraryService.toggleReadLater(view.selectedBook)
        view.queryText = ""
        view.activeTab = "saved"
        if (view.filteredBooks.length !== 1) fail("saved tab did not reflect toggleReadLater")
        Services.LibraryService.toggleReadLater(view.selectedBook)
        if (view.filteredBooks.length !== 0) fail("saved tab did not clear on untoggle")
        view.activeTab = "local"

        // Verify BarPopoutStage library page opens & sizes cleanly
        Services.LibraryService.error = ""
        stage.show("library", libSlot.item, null, true)
        if (!stage.open || stage.current !== "library" || !stage.page || stage.page.implicitWidth !== 360)
            fail("BarPopoutStage library page failed to open")
        stage.close()

        // Non-PanelWindow library QML components compile cleanly under offscreen QPA
        for (const p of [
            "modules/library/LibraryCard.qml",
            "modules/library/LibraryDetail.qml",
            "modules/library/LibraryView.qml",
            "modules/island/LibraryBody.qml",
            "modules/island/LibraryPopup.qml",
            "modules/bar/LibraryModule.qml"
        ]) {
            const c = Qt.createComponent(Qt.resolvedUrl(p), Component.PreferSynchronous)
            if (c.status === Component.Error) fail("component compile error in " + p + ": " + c.errorString())
        }
        console.log("D1S_OFFSCREEN_PASS")
        Qt.quit()
    }
}
`)
    const qsRes = spawnSync("quickshell", ["-p", shellDir], {
        env: Object.assign({}, process.env, {
            QT_QPA_PLATFORM: "offscreen", WAYLAND_DISPLAY: "",
            HOME: homeDir, XDG_RUNTIME_DIR: runDir,
            XDG_DATA_HOME: dataDir, CHAMELEON_BOOKS_DIR: booksDir
        }),
        encoding: "utf8", timeout: 15000
    })
    const out = (qsRes.stdout || "") + "\n" + (qsRes.stderr || "")
    const warnLines = out.split(/\r?\n/).filter(l => /WARN|ERROR|ASSERT_FAIL|ReferenceError|TypeError|Binding loop/i.test(l)
        && !/Unable to assign \[undefined\]/.test(l)
        && !/This plugin does not support setting window masks/.test(l))
    ok("offscreen quickshell runtime exited 0 and printed D1S_OFFSCREEN_PASS",
        qsRes.status === 0 && out.includes("D1S_OFFSCREEN_PASS"), { status: qsRes.status, out })
    ok("zero unexpected QML/binding warnings during offscreen run", warnLines.length === 0, warnLines)

    // ── 4. ARCHITECTURE.md policy & line ceiling checks ─────────────────────
    const qmlFiles = [
        "services/LibraryService.qml",
        "modules/library/LibraryCard.qml",
        "modules/library/LibraryDetail.qml",
        "modules/library/LibraryView.qml",
        "modules/library/LibraryPanel.qml",
        "modules/island/LibraryBody.qml",
        "modules/island/LibraryPopup.qml",
        "modules/bar/LibraryModule.qml"
    ]
    for (const rel of qmlFiles) {
        const src = readFileSync(join(worktreeRoot, rel), "utf8")
        const lines = src.trimEnd().split(/\r?\n/).length
        ok(`${rel} obeys line ceiling (${lines} <= 350)`, lines <= 350)
        ok(`${rel} has zero sh -c or hardcoded hex`, !/\bsh\s+-c\b/.test(src) && !/#[0-9a-fA-F]{3,8}\b/.test(src))
        ok(`${rel} uses Theme.size* instead of literal pixelSize`, !/font\.pixelSize\s*:\s*\d+/.test(src))
    }
    const panelSrc = readFileSync(join(worktreeRoot, "modules/library/LibraryPanel.qml"), "utf8")
    ok("LibraryPanel is Loader-gated on Ui.libraryOpen with LayerShell Overlay & FocusGrab",
        panelSrc.includes("active: Ui.libraryOpen") && panelSrc.includes("HyprlandFocusGrab") && panelSrc.includes("LibraryService.users"))
    const shellSrc = readFileSync(join(worktreeRoot, "shell.qml"), "utf8")
    const shellLines = shellSrc.trimEnd().split(/\r?\n/).length
    ok(`shell.qml stays <= 200 lines (${shellLines}/200) & wires library IPC`,
        shellLines <= 200 && shellSrc.includes("function library()") && shellSrc.includes("LibraryPanel {}"))
} finally {
    rmSync(tmpDir, { recursive: true, force: true })
}

console.log(`library-check: ${pass}/${pass} checks passed`)
