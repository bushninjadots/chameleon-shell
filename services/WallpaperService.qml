pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// WallpaperService — lists wallpapers, extracts a 5-colour swatch for the selected one, and applies.
//   dir:      ~/Pictures/Wallpapers (recursive; jpg/jpeg/png/webp)
//   apply():  awww img (wipe transition), remembered in ~/.local/state/chameleon/wallpaper,
//             + preset-aware `matugen image --source-color-index 0 -m dark -t <scheme>` when installed.
//   swatch:   ImageMagick, 5 dominant colours of the selected file (debounced; one process at a time)
//   sortMode: "name" | "newest" | "color" (persisted in ~/.local/state/chameleon/wallpaper-sort)
//   colour:   tools/wall-index.sh fills ~/.cache/chameleon/wallpapers.tsv in the background (incremental, 4
//             parallel decodes); COLOR = hue order for coloured images, then greys dark → light, unindexed last
Singleton {
    id: root
    readonly property string home: Quickshell.env("HOME")
    property string dir: home + "/Pictures/Wallpapers"
    readonly property string toolDir: Quickshell.shellDir + "/tools"
    property string sortMode: "name"
    property var entries: []               // [{ p, t }] from find (path, mtime)
    property var hsl: ({})                 // path → [h, s, l] from the colour index
    property bool scanning: false
    property bool indexing: false
    property int indexDone: 0
    property int indexTotal: 0
    function colorKey(p) {
        const c = hsl[p]
        if (!c) return 3                                                        // unindexed: last
        if (c[1] < 0.12 || c[2] < 0.08 || c[2] > 0.92) return 2 + c[2] * 0.5    // greys / near-black / near-white
        return c[0] + c[2] * 0.001                                              // coloured: by hue
    }
    readonly property var files: {                                              // absolute paths, sorted
        const e = entries.slice()
        if (sortMode === "newest") e.sort((a, b) => b.t - a.t)
        else if (sortMode === "color") { const k = {}; for (const x of e) k[x.p] = colorKey(x.p); e.sort((a, b) => k[a.p] - k[b.p]) }
        else e.sort((a, b) => a.p < b.p ? -1 : a.p > b.p ? 1 : 0)
        return e.map(x => x.p)
    }
    function setSort(m) {
        sortMode = m
        Quickshell.execDetached(["sh", "-c", 'mkdir -p "$HOME/.local/state/chameleon" && printf %s "$1" > "$HOME/.local/state/chameleon/wallpaper-sort"', "sh", m])
        if (m === "color") index()
    }
    function randomPath() { return files.length ? files[Math.floor(Math.random() * files.length)] : "" }
    function applyRandom() { apply(randomPath()) }
    property string current: ""            // last applied path
    property var swatch: []                // ["#rrggbb", …] for swatchFor
    property string swatchFor: ""
    property bool hasMatugen: false
    property string lastScheme: ""
    property real bgLuminance: 0.15        // 0..1 mean wallpaper brightness for adaptive HUD contrast

    // Maps active Chameleon look / preset to the best Matugen scheme (can be overridden via theme.matugenScheme).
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

    function scan() { if (!lister.running) { scanning = true; lister.running = true } }
    Process {
        id: lister
        command: ["sh", "-c", 'find -L "$1" -type f \\( -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.png" -o -iname "*.webp" \\) -printf "%T@\\t%p\\n" 2>/dev/null', "sh", root.dir]
        stdout: StdioCollector {
            onStreamFinished: {
                root.entries = text.split("\n").filter(s => s.length).map(l => { const i = l.indexOf("\t"); return { t: Number(l.slice(0, i)), p: l.slice(i + 1) } })
                root.scanning = false
                root.index()                         // keep the colour index fresh (only new files get decoded)
            }
        }
    }
    function index() { if (!indexer.running) { indexing = true; indexer.running = true } }
    Process {
        id: indexer
        command: [root.toolDir + "/wall-index.sh", root.dir]
        stdout: SplitParser { onRead: line => { const m = line.match(/^(\d+)\/(\d+)$/); if (m) { root.indexDone = Number(m[1]); root.indexTotal = Number(m[2]) } } }
        onExited: { root.indexing = false; colorCache.reload() }
    }
    Timer { interval: 4000; repeat: true; running: root.indexing; onTriggered: colorCache.reload() }   // COLOR order fills in while indexing
    FileView {
        id: colorCache
        path: root.home + "/.cache/chameleon/wallpapers.tsv"
        printErrors: false
        onLoaded: {
            const m = {}
            for (const l of text().split("\n")) { const f = l.split("\t"); if (f.length >= 5) m[f[0]] = [Number(f[2]), Number(f[3]), Number(f[4])] }
            root.hsl = m
        }
    }
    Process {
        running: true
        command: ["sh", "-c", "command -v matugen >/dev/null && echo yes || echo no; cat \"$HOME/.local/state/chameleon/wallpaper\" 2>/dev/null; echo; cat \"$HOME/.local/state/chameleon/wallpaper-sort\" 2>/dev/null"]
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

    // ── Preset-aware Matugen regeneration (debounced so live sliders never spam matugen) ───────────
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
            if (root.hasMatugen && root.current && ShellState.theme.source === "matugen" && root.activeScheme !== root.lastScheme) {
                matugenTimer.restart()
            }
        }
    }

    // ── swatch for the selected file (debounced: scrolling fast never queues dozens of processes) ──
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

    // ── Background luminance probe (runs once per wallpaper change, ~25ms) ─────────────────────────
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

    // ── apply ──
    function apply(path) {
        if (!path) return
        current = path
        measureLuminance(path)
        const scheme = root.activeScheme
        root.lastScheme = scheme
        Quickshell.execDetached(["sh", "-c",
            'awww img "$1" --transition-type wipe --transition-angle 30 --transition-duration 0.7 --transition-fps 60 && ' +
            'mkdir -p "$HOME/.local/state/chameleon" && printf %s "$1" > "$HOME/.local/state/chameleon/wallpaper"' +
            (hasMatugen ? ' && matugen image "$1" --source-color-index 0 -m dark -t "$2" >/dev/null 2>&1' : ''),
            "sh", path, scheme])
    }
}
