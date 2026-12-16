pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "wallpaper/WallTransition.js" as WT
import "wallpaper/WallOutputs.js" as WO
import "wallpaper"
// WallpaperService — scans wallpapers, applies transitions, extracts swatches, and indexes colours.
Singleton {
    id: root
    signal studioApplyFinished(string path, string scheme, string output, string requestId, bool wallpaperOk, string matugenResult)
    readonly property string home: Quickshell.env("HOME")
    readonly property string dir: home + "/Pictures/Wallpapers"
    readonly property string toolDir: Quickshell.shellDir + "/tools"
    property string sortMode: "name"
    property int colorChoice: -1
    // Sample colours for wallpaper matching, independent of the current UI palette.
    readonly property var colorSamples: [
        { name: "Red", hue: 0 }, { name: "Orange", hue: 1 / 12 },
        { name: "Yellow", hue: 1 / 6 }, { name: "Green", hue: 1 / 3 },
        { name: "Cyan", hue: 1 / 2 }, { name: "Blue", hue: 2 / 3 },
        { name: "Purple", hue: 3 / 4 }, { name: "Pink", hue: 11 / 12 },
        { name: "Neutrals", hue: -1 }
    ]
    property var entries: []
    property string _scanSnapshot: ""
    property var hsl: ({})
    property string _lastTsv: ""
    property bool scanning: false; property bool scanPending: false; property bool refreshPending: false
    property string scanError: ""
    property bool indexing: false; property bool indexPending: false
    property int indexDone: 0
    property int indexTotal: 0
    function colorKey(c, sample) {
        if (!c) return 4
        const neutral = c[1] < 0.12 || c[2] < 0.08 || c[2] > 0.92
        if (sample?.hue === -1) return neutral ? c[2] : 1 + c[1]
        if (neutral) return 2 + c[2] * 0.5
        if (sample) {
            const distance = Math.abs(c[0] - sample.hue)
            return Math.min(distance, 1 - distance)
        }
        return c[0] + c[2] * 0.001
    }
    readonly property var files: {
        if (sortMode === "color") {
            const sample = colorSamples[colorChoice]
            return entries.map(e => [colorKey(hsl[e.p], sample), e.p]).sort((a, b) => a[0] - b[0]).map(x => x[1])
        }
        const e = entries.slice()
        if (sortMode === "newest") e.sort((a, b) => b.t - a.t)
        else e.sort((a, b) => a.p < b.p ? -1 : a.p > b.p ? 1 : 0)
        return e.map(x => x.p)
    }
    function setSort(m) {
        sortMode = m
        Quickshell.execDetached([root.toolDir + "/wall-probe.sh", "sort", String(m)])
        if (m === "color") index()
    }
    function randomPath() { return files.length ? files[Math.floor(Math.random() * files.length)] : "" }
    function applyRandom() { apply(randomPath()) }
    property string current: ""
    property alias skwdUnavailable: backend.skwdUnavailable
    readonly property alias skwdActive: backend.skwdActive
    WallpaperApply {
        id: backend
        home: root.home
        toolDir: root.toolDir
        currentPath: root.current
        skwdSelected: Quickshell.env("CHAMELEON_NATIVE_WALLPAPER") !== "1" && ShellState.layout.wallpaperPicker !== "chameleon"
        onExternalSelected: path => root.commit(path, "none", "center", {}, "skwd")
        onApplied: (path, scheme, output) => {
            root.current = path
            if (!output) root._shownWallpaper = path
            root.measureLuminance(path)
        }
        onFinished: (path, scheme, output, requestId, wallpaperOk, matugenResult) => {
            if (wallpaperOk && matugenResult === "ok") root.lastScheme = scheme
            root.studioApplyFinished(path, scheme, output, requestId, wallpaperOk, matugenResult)
        }
    }
    property var swatch: []
    property string swatchFor: ""
    property bool hasMatugen: false
    property string lastScheme: ""
    property real bgLuminance: 0.15
    readonly property string activeScheme: {
        const ov = (ShellState.theme || {}).matugenScheme
        if (ov && ov !== "auto") return String(ov)
        const sat = ((ShellState.theme || {}).hsl || {}).saturation || 0
        if (sat <= -0.9) return "scheme-monochrome"
        const b = ShellState.bar("top") || {}
        const shape = b.shape || "islands"
        const hud = ShellState.barValue("top", "hud") || "off"
        const chamfer = ShellState.barValue("top", "chamferSize") || 0
        if (shape === "notch" || hud === "max" || chamfer >= 10) return "scheme-fidelity"
        return "scheme-tonal-spot"
    }
    function scan(quiet) {
        if (lister.running) { if (quiet !== true) { root.scanPending = true; root.scanning = true } return }
        scanning = quiet !== true
        lister.payload = ""
        lister.command = [root.toolDir + "/wall-probe.sh", "scan", root.dir]
        lister.running = true
    }
    function refresh() { root.refreshPending = true; root.scan(false) }
    // no idle poll: picker hosts scan while visible; one startup scan fills the first open.
    Process {
        id: lister
        property string payload: ""
        stdout: StdioCollector { onStreamFinished: lister.payload = text }
        onExited: (code, status) => {
            if (code === 0 && status === 0) {
                const records = []
                for (const line of payload.split("\n")) {
                    if (!line.length) continue
                    const i = line.indexOf("\t")
                    const stamp = Number(line.slice(0, i))
                    const path = line.slice(i + 1)
                    if (i <= 0 || !Number.isFinite(stamp) || !path.startsWith("/")) continue
                    records.push({ t: stamp, p: path })
                }
                root.scanError = ""
                const changed = payload !== root._scanSnapshot
                if (changed) {
                    root._scanSnapshot = payload
                    root.entries = records
                    if (root.sortMode === "color") root.index()
                }
                if ((changed || root.refreshPending) && !root.scanPending) root.makeThumbs()
            } else {
                // A failed or interrupted scan is not an empty wallpaper collection.
                root.scanError = qsTr("Wallpaper scan failed (%1)").arg(code)
            }
            const again = root.scanPending
            root.scanPending = false
            root.scanning = again
            if (again) Qt.callLater(() => root.scan(false))
            else root.refreshPending = false
        }
    }
    // filmstrip thumbnails (tools/wall-thumbs.sh): cards load these instead of the full-size originals; "" = none yet
    readonly property string thumbDir: home + "/.cache/chameleon/thumbs"
    property int thumbsRev: 0                          // bumps when a thumbnail run finishes (cards retry a missing one)
    property bool thumbPending: false
    property var _thumbCache: ({})
    function thumbFor(path) {
        if (!path || path === "horizon") return ""
        let url = _thumbCache[path]
        if (!url) { url = "file://" + thumbDir + "/" + Qt.md5(path) + ".jpg"; _thumbCache[path] = url }
        return url
    }
    function makeThumbs() {
        if (thumbs.running) { root.thumbPending = true; return }
        thumbs.command = [root.toolDir + "/wall-thumbs.sh", root.dir]
        thumbs.running = true
    }
    Process { id: thumbs; onExited: { root.thumbsRev++; if (root.thumbPending) { root.thumbPending = false; Qt.callLater(() => root.makeThumbs()) } } }
    function index() { if (indexer.running) { root.indexPending = true; return } root.indexPending = false; indexing = true; indexer.command = [root.toolDir + "/wall-index.sh", root.dir]; indexer.running = true }
    Process {
        id: indexer
        stdout: SplitParser { onRead: line => { const m = line.match(/^(\d+)\/(\d+)$/); if (m) { root.indexDone = Number(m[1]); root.indexTotal = Number(m[2]) } } }
        onExited: { root.indexing = false; colorCache.reload(); if (root.indexPending) Qt.callLater(() => root.index()) }
    }
    Timer { interval: 4000; repeat: true; running: root.indexing; onTriggered: colorCache.reload() }
    FileView {
        id: colorCache
        path: root.home + "/.cache/chameleon/wallpapers.tsv"
        printErrors: false
        onLoaded: {
            const raw = text()
            if (raw === root._lastTsv) return
            root._lastTsv = raw
            const m = Object.create(null)
            for (const l of raw.split("\n")) { const f = l.split("\t"); const v = f.slice(2,5).map(Number); if (f.length >= 5 && v.every(n => Number.isFinite(n) && n >= 0 && n <= 1)) m[f[0]] = v }
            root.hsl = m
        }
    }
    Process {
        running: true
        command: [root.toolDir + "/wall-probe.sh", "init"]
        stdout: StdioCollector {
            onStreamFinished: {
                const l = text.split("\n")
                root.hasMatugen = l[0] === "yes"
                if (!root.current) root.current = (l[1] || "").trim()
                if (!root._shownWallpaper) root._shownWallpaper = root.current
                const srt = (l[2] || "").trim()
                if (["name", "newest", "color"].indexOf(srt) !== -1) root.sortMode = srt
                if (root.current) root.measureLuminance(root.current)
                if (root.hasMatugen && root.current && ShellState.theme.source === "matugen") {
                    matugenTimer.restart()
                }
            }
        }
    }
    property var palettePending: null
    property string paletteError: ""
    function runMatugen(path, schemeOverride) {
        if (!root.hasMatugen || !path) return
        const scheme = schemeOverride || root.activeScheme
        if (matugenProc.running && matugenProc.job?.path === path && matugenProc.job?.scheme === scheme) return
        palettePending = { path: path, scheme: scheme }
        pumpPalette()
    }
    function pumpPalette() {
        if (matugenProc.running || matugenProc.job || !palettePending) return
        const job = palettePending
        palettePending = null
        if (job.path !== current || ShellState.theme.source !== "matugen") return
        matugenProc.job = job
        matugenProc.command = ["bash", root.toolDir + "/matugen-refresh.sh", job.path, job.scheme]
        matugenProc.running = true
    }
    Process {
        id: matugenProc
        property var job: null
        onExited: code => {
            const finished = job
            job = null
            if (finished && finished.path === root.current && finished.scheme === root.activeScheme) {
                if (code === 0) { root.lastScheme = finished.scheme; root.paletteError = "" }
                else root.paletteError = qsTr("Palette generation failed or was superseded (%1)").arg(code)
            }
            Qt.callLater(root.pumpPalette)
        }
    }
    Timer {
        id: matugenTimer
        interval: 250
        repeat: false
        onTriggered: {
            if (root.hasMatugen && root.current && ShellState.theme.source === "matugen") {
                root.runMatugen(root.current, root.activeScheme)
            }
        }
    }
    onActiveSchemeChanged: {
        if (hasMatugen && current && ShellState.theme.source === "matugen" && activeScheme !== lastScheme) {
            matugenTimer.restart()
        }
    }
    Connections {
        target: ShellState
        function onThemeChanged() {
            if (!root.hasMatugen || !root.current || ShellState.theme.source !== "matugen") return
            if (!Theme.matugenData || root.activeScheme !== root.lastScheme) matugenTimer.restart()
        }
    }
    property string _want: ""
    function requestSwatch(path) { if (_want === path && (swatchProc.running || swatchFor === path)) return; _want = path; swatchTimer.restart() }
    Timer { id: swatchTimer; interval: 220; onTriggered: if (!swatchProc.running && root._want && root._want !== root.swatchFor) { swatchProc.target = root._want; swatchProc.running = true } }
    Process {
        id: swatchProc
        onExited: if (root._want && root._want !== target) swatchTimer.restart()
        property string target: ""
        command: ["magick", "-define", "jpeg:size=200x200", target, "-delete", "1--1", "-resize", "96x96", "-depth", "8", "-colors", "5", "-unique-colors", "txt:-"]
        stdout: StdioCollector {
            onStreamFinished: {
                const cols = (text.match(/#[0-9A-Fa-f]{6}(?:[0-9A-Fa-f]{2})?\b/g) || []).slice(0, 5).map(s => "#" + s.slice(1, 7))
                if (root._want === swatchProc.target) { root.swatch = cols; root.swatchFor = swatchProc.target }
            }
        }
    }
    property string lumaPending: ""
    function measureLuminance(path) {
        if (!path) return
        lumaPending = path
        pumpLuma()
    }
    function pumpLuma() {
        if (lumaProc.running || !lumaPending) return
        lumaProc.target = lumaPending; lumaPending = ""
        lumaProc.command = ["magick", lumaProc.target, "-delete", "1--1", "-resize", "64x64!", "-colorspace", "Gray", "-format", "%[fx:mean]", "info:"]
        lumaProc.running = true
    }
    Process {
        id: lumaProc
        property string target: ""
        onExited: Qt.callLater(root.pumpLuma)
        stdout: StdioCollector {
            onStreamFinished: {
                const v = parseFloat(text.trim())
                if (lumaProc.target === root.current && !isNaN(v)) root.bgLuminance = Math.max(0, Math.min(1, v))
            }
        }
    }
    // switch effect (layout.wallTransition): awww draws the native ones; a shader one is staged here for
    // modules/WallpaperTransition.qml, which calls commit() once it covers the screen with the old picture
    readonly property string transition: WT.normalize(ShellState.layout.wallTransition)
    readonly property int transitionMs: Theme.animMs(Number(ShellState.layout.wallTransitionMs) || 700)
    property var shaderJob: null            // { id, from, to, kind, committed, done } while a shader switch plays
    property int _shaderSeq: 0
    property var _shaderOpts: null
    property string _shownWallpaper: ""
    property int _committedJobId: 0
    function apply(path, opts) {
        if (!path) return
        const from = root._shownWallpaper || current
        const o = opts || ({})
        const output = (o.output && o.output !== "All outputs") ? String(o.output) : ""
        const kind = WT.resolve(root.transition, Math.random())        // RANDOM: any effect, shader ones too
        const sameShown = Boolean(from && from === String(path))
        const shader = !root.skwdActive && !output && WT.isShader(kind) && !Theme.reducedMotion && from && !sameShown
        if (shader) {
            root._shaderOpts = o
            root.shaderJob = { id: ++root._shaderSeq, from: from, to: String(path), kind: kind, dir: Number(o.dir) || 0, durationMs: root.transitionMs, preview: false, fit: o.fit || "Fill", done: {} }
            shaderFailsafe.restart()
        } else {
            root._shaderOpts = null
            if (root.shaderJob) root.shaderJob = null
            commit(path, sameShown ? "none" : WT.awwwType(kind, Theme.reducedMotion), WT.awwwPos(kind), o)
        }
    }
    function commit(path, type, pos, opts, source) {
        const owner = source || (root.skwdActive ? "skwd-apply" : "native")
        backend.enqueue(path, activeScheme, hasMatugen, type, pos, WT.durationSec(transitionMs), opts || {}, owner)
    }
    Process { id: previewProc }
    function _awwwPreview(path, opts, instant) {
        const o = opts || ({})
        const resize = o.fit === "Fit" ? "fit" : "crop"
        const output = (o.output && o.output !== "All outputs") ? String(o.output) : ""
        const args = ["awww", "img", String(path), "--resize", resize, "--transition-type", (instant || Theme.reducedMotion) ? "none" : "simple"]
        if (!instant && !Theme.reducedMotion) args.push("--transition-duration", "0.22", "--transition-fps", "60")
        if (output && /^[A-Za-z0-9_.-]+(,[A-Za-z0-9_.-]+)*$/.test(output)) args.push("-o", output)
        previewProc.running = false; previewProc.command = args; previewProc.running = true
    }
    function preview(path, opts) {
        const p = String(path || "")
        if (!p || /\.(gif|apng|mp4|m4v|webm|mkv|mov|avi|ogv|wmv|flv)$/i.test(p)) return
        const o = opts || ({})
        const from = root._shownWallpaper || current
        const output = (o.output && o.output !== "All outputs") ? String(o.output) : ""
        if (!output) root._shownWallpaper = p
        if (!output && o.useInk !== false && !Theme.reducedMotion && from && from !== p) {
            root._shaderOpts = o
            root.shaderJob = { id: ++root._shaderSeq, from: from, to: p, kind: "ink", dir: Number(o.dir) || 0, durationMs: Theme.animMs(420), preview: true, fit: o.fit || "Fill", done: {} }
            shaderFailsafe.restart()
        } else {
            root._shaderOpts = null
            if (root.shaderJob && root.shaderJob.preview) root.shaderJob = null
            _awwwPreview(p, o, false)
        }
    }
    // Each screen reports once. The old version let the first screen finish null the shared job and destroy
    // every other screen's layer mid-animation; the failsafe covers a layer that never reports.
    function finishShader(screenName, jobId) {
        const job = root.shaderJob
        if (!job || (jobId !== undefined && job.id !== jobId)) return
        const done = Object.assign({}, job.done || {})
        done[String(screenName)] = true
        const names = Quickshell.screens.map(s => s.name)
        const allDone = names.length > 0 && names.every(n => done[n] === true)
        if (allDone) { if (!job.preview) root.commitShader(job.id, "fade"); shaderFailsafe.stop(); root.shaderJob = null }
        else root.shaderJob = Object.assign({}, job, { done: done })
    }
    Timer {
        id: shaderFailsafe
        interval: Math.max(1500, root.transitionMs + 5000)
        onTriggered: {
            const job = root.shaderJob
            if (job && !job.preview) root.commitShader(job.id, "fade")
            root.shaderJob = null
        }
    }
    // chameleon-kmv: a hotplugged output starts on awww's empty surface; paint the current picture on it only
    property list<string> _outputs: []      // a snapshot, not a binding: it must lag the screen list until the sync
    Component.onCompleted: { root._outputs = Quickshell.screens.map(s => s.name); root.scan(true) }
    function _syncOutputs() {
        const names = Quickshell.screens.map(s => s.name)
        const fresh = WO.newOutputs(root._outputs, names)
        root._outputs = names
        if (fresh.length && root.current && !root.skwdActive)
            Quickshell.execDetached([root.toolDir + "/wall-output.sh", root.current, fresh.join(",")])
    }
    Connections {
        target: Quickshell
        function onScreensChanged() { outputSync.restart() }
    }
    Timer { id: outputSync; interval: 400; onTriggered: root._syncOutputs() }
    // every screen's layer calls this once it shows the old picture; awww swaps once
    function commitShader(jobId, fallbackType) {
        const job = root.shaderJob
        if (!job || (jobId !== undefined && job.id !== jobId) || root._committedJobId === job.id) return
        root._committedJobId = job.id
        if (job.preview) _awwwPreview(job.to, root._shaderOpts, true)
        else commit(job.to, fallbackType || "none", "center", root._shaderOpts)
    }
}
