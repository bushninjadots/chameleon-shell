pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// WallpaperService — lists wallpapers, extracts a 5-colour swatch for the selected one, and applies.
//   dir:      ~/Pictures/Wallpapers (recursive; jpg/jpeg/png/webp)
//   apply():  awww img (wipe transition), remembered in ~/.local/state/chameleon/wallpaper,
//             + preset-aware `matugen image --source-color-index 0 -m dark -t <scheme>` when installed.
//   swatch:   ImageMagick, 5 dominant colours of the selected file (debounced; one process at a time)
Singleton {
    id: root
    readonly property string home: Quickshell.env("HOME")
    property string dir: home + "/Pictures/Wallpapers"
    property var files: []                 // absolute paths, sorted
    property bool scanning: false
    property string current: ""            // last applied path
    property var swatch: []                // ["#rrggbb", …] for swatchFor
    property string swatchFor: ""
    property bool hasMatugen: false
    property string lastScheme: ""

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
        command: ["sh", "-c", 'find -L "$1" -type f \\( -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.png" -o -iname "*.webp" \\) 2>/dev/null | sort', "sh", root.dir]
        stdout: StdioCollector { onStreamFinished: { root.files = text.split("\n").filter(s => s.length); root.scanning = false } }
    }
    Process {
        running: true
        command: ["sh", "-c", "command -v matugen >/dev/null && echo yes; cat \"$HOME/.local/state/chameleon/wallpaper\" 2>/dev/null"]
        stdout: StdioCollector {
            onStreamFinished: {
                const l = text.split("\n")
                root.hasMatugen = l[0] === "yes"
                const cur = (root.hasMatugen ? l[1] : l[0]) || ""
                root.current = cur.trim()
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
        command: ["magick", target + "[0]", "-resize", "96x96", "-colors", "5", "-unique-colors", "txt:-"]
        stdout: StdioCollector {
            onStreamFinished: {
                const cols = (text.match(/#[0-9A-Fa-f]{6}/g) || []).slice(0, 5)
                root.swatch = cols; root.swatchFor = swatchProc.target
                if (root._want !== root.swatchFor) swatchTimer.restart()
            }
        }
    }

    // ── apply ──
    function apply(path) {
        if (!path) return
        current = path
        const scheme = root.activeScheme
        root.lastScheme = scheme
        Quickshell.execDetached(["sh", "-c",
            'awww img "$1" --transition-type wipe --transition-angle 30 --transition-duration 0.7 --transition-fps 60 && ' +
            'mkdir -p "$HOME/.local/state/chameleon" && printf %s "$1" > "$HOME/.local/state/chameleon/wallpaper"' +
            (hasMatugen ? ' && matugen image "$1" --source-color-index 0 -m dark -t "$2" >/dev/null 2>&1' : ''),
            "sh", path, scheme])
    }
}
