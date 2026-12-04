pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "wallpaper/WallTransition.js" as WT
import "wallpaper/WallOutputs.js" as WO

// WallpaperService — lists wallpapers, extracts a 5-colour swatch for the selected one, and applies.
//   dir:      ~/Pictures/Wallpapers (recursive; jpg/jpeg/png/webp) — tools/wall-probe.sh scan
//   apply():  tools/apply-wallpaper.sh: awww img (layout.wallTransition; shader ones via modules/WallpaperTransition.qml), remembered in ~/.local/state/chameleon/wallpaper,
//             + preset-aware `matugen image --source-color-index 0 -m dark -t <scheme>` when installed.
//   swatch:   ImageMagick, 5 dominant colours of the selected file (debounced; one process at a time)
//   sortMode: "name" | "newest" | "color" (persisted in ~/.local/state/chameleon/wallpaper-sort)
//   colour:   tools/wall-index.sh fills ~/.cache/chameleon/wallpapers.tsv in the background (incremental, 4
//             parallel decodes); COLOR = hue order for coloured images, then greys dark → light, unindexed last
Singleton {
    id: root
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
    property bool scanning: false
    property bool indexing: false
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
        if (lister.running) return
        scanning = quiet !== true
        lister.command = [root.toolDir + "/wall-probe.sh", "scan", root.dir]
        lister.running = true
    }
    Timer { interval: 2200; running: true; onTriggered: root.scan(true) }

    Process {
        id: lister
        stdout: StdioCollector {
            onStreamFinished: {
                if (text !== root._scanSnapshot) {
                    root._scanSnapshot = text
                    root.entries = text.split("\n").filter(s => s.length).map(l => {
                        const i = l.indexOf("\t")
                        return { t: Number(l.slice(0, i)), p: l.slice(i + 1) }
                    })
                    root.index()
                    root.makeThumbs()
                }
                root.scanning = false
            }
        }
    }

    // filmstrip thumbnails (tools/wall-thumbs.sh): cards load these instead of the full-size originals; "" = none yet
    readonly property string thumbDir: home + "/.cache/chameleon/thumbs"
    property int thumbsRev: 0                          // bumps when a thumbnail run finishes (cards retry a missing one)
    property var _thumbCache: ({})
    function thumbFor(path) {
        if (!path || path === "horizon") return ""
        let url = _thumbCache[path]
        if (!url) { url = "file://" + thumbDir + "/" + Qt.md5(path) + ".jpg"; _thumbCache[path] = url }
        return url
    }
    function makeThumbs() {
        if (thumbs.running) return
        thumbs.command = [root.toolDir + "/wall-thumbs.sh", root.dir]
        thumbs.running = true
    }
    Process { id: thumbs; onExited: root.thumbsRev++ }

    function index() {
        if (indexer.running) return
        indexing = true
        indexer.command = [root.toolDir + "/wall-index.sh", root.dir]
        indexer.running = true
    }

    Process {
        id: indexer
        stdout: SplitParser { onRead: line => { const m = line.match(/^(\d+)\/(\d+)$/); if (m) { root.indexDone = Number(m[1]); root.indexTotal = Number(m[2]) } } }
        onExited: { root.indexing = false; colorCache.reload() }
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
            const m = {}
            for (const l of raw.split("\n")) { const f = l.split("\t"); if (f.length >= 5) m[f[0]] = [Number(f[2]), Number(f[3]), Number(f[4])] }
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
                root.current = (l[1] || "").trim()
                const srt = (l[2] || "").trim()
                if (["name", "newest", "color"].indexOf(srt) !== -1) root.sortMode = srt
                if (root.current) root.measureLuminance(root.current)
                if (root.hasMatugen && root.current && ShellState.theme.source === "matugen") {
                    matugenTimer.restart()
                }
            }
        }
    }

    function runMatugen(path, schemeOverride) {
        if (!root.hasMatugen || !path) return
        const scheme = schemeOverride || root.activeScheme
        root.lastScheme = scheme
        matugenProc.running = false
        matugenProc.command = ["matugen", "image", path, "--source-color-index", "0", "-m", "dark", "-t", scheme]
        matugenProc.running = true
    }

    Process { id: matugenProc }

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
    function requestSwatch(path) { _want = path; swatchTimer.restart() }
    Timer { id: swatchTimer; interval: 220; onTriggered: if (!swatchProc.running && root._want && root._want !== root.swatchFor) { swatchProc.target = root._want; swatchProc.running = true } }
    Process {
        id: swatchProc
        property string target: ""
        command: ["magick", "-define", "jpeg:size=200x200", target, "-delete", "1--1", "-resize", "96x96", "-colors", "5", "-unique-colors", "txt:-"]
        stdout: StdioCollector {
            onStreamFinished: {
                const cols = (text.match(/#[0-9A-Fa-f]{6}/g) || []).slice(0, 5)
                root.swatch = cols; root.swatchFor = swatchProc.target
                if (root._want !== root.swatchFor) swatchTimer.restart()
            }
        }
    }

    function measureLuminance(path) {
        if (!path) return
        lumaProc.running = false
        lumaProc.command = ["magick", path, "-delete", "1--1", "-resize", "64x64!", "-colorspace", "Gray", "-format", "%[fx:mean]", "info:"]
        lumaProc.running = true
    }
    Process {
        id: lumaProc
        stdout: StdioCollector {
            onStreamFinished: {
                const v = parseFloat(text.trim())
                if (!isNaN(v)) root.bgLuminance = Math.max(0, Math.min(1, v))
            }
        }
    }

    // switch effect (layout.wallTransition): awww draws the native ones; a shader one is staged here for
    // modules/WallpaperTransition.qml, which calls commit() once it covers the screen with the old picture
    readonly property string transition: WT.normalize(ShellState.layout.wallTransition)
    readonly property int transitionMs: Theme.animMs(Number(ShellState.layout.wallTransitionMs) || 700)
    property var shaderJob: null            // { id, from, to, kind, committed, done } while a shader switch plays
    property int _shaderSeq: 0

    function apply(path) {
        if (!path) return
        const from = current
        const kind = WT.resolve(root.transition, Math.random())        // RANDOM: any effect, shader ones too
        const shader = WT.isShader(kind) && !Theme.reducedMotion && from && from !== path
        current = path
        measureLuminance(path)
        if (shader) {
            root.shaderJob = { id: ++root._shaderSeq, from: from, to: String(path), kind: kind, done: {} }
            shaderFailsafe.restart()
        } else commit(path, WT.awwwType(kind, Theme.reducedMotion), WT.awwwPos(kind))
    }
    function commit(path, type, pos) {
        const scheme = root.activeScheme
        root.lastScheme = scheme
        Quickshell.execDetached([root.toolDir + "/apply-wallpaper.sh", String(path), String(scheme), root.hasMatugen ? "1" : "0",
                                 type || "none", pos || "center", WT.durationSec(root.transitionMs)])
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
        if (allDone) { shaderFailsafe.stop(); root.shaderJob = null }
        else root.shaderJob = Object.assign({}, job, { done: done })
    }
    Timer {
        id: shaderFailsafe
        interval: Math.max(1500, root.transitionMs + 5000)
        onTriggered: root.shaderJob = null
    }

    // chameleon-kmv: a hotplugged output starts on awww's empty surface; paint the current picture on it only
    property list<string> _outputs: []      // a snapshot, not a binding: it must lag the screen list until the sync
    Component.onCompleted: root._outputs = Quickshell.screens.map(s => s.name)
    function _syncOutputs() {
        const names = Quickshell.screens.map(s => s.name)
        const fresh = WO.newOutputs(root._outputs, names)
        root._outputs = names
        if (fresh.length && root.current)
            Quickshell.execDetached([root.toolDir + "/wall-output.sh", root.current, fresh.join(",")])
    }
    Connections {
        target: Quickshell
        function onScreensChanged() { outputSync.restart() }
    }
    Timer { id: outputSync; interval: 400; onTriggered: root._syncOutputs() }
    // every screen's layer calls this once it shows the old picture; awww swaps once
    function commitShader() {
        if (!root.shaderJob || root.shaderJob.committed) return
        root.shaderJob = Object.assign({}, root.shaderJob, { committed: true })
        commit(root.shaderJob.to, "none", "center")
    }
}
