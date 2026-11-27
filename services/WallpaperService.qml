pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// WallpaperService — lists wallpapers, extracts a 5-colour swatch for the selected one, and applies.
//   dir:      ~/Pictures/Wallpapers (recursive; jpg/jpeg/png/webp)
//   apply():  awww img (wipe transition) + tells halo's wallpaper part to step aside
//             (~/.local/state/halo/wallpaper = path; "horizon" brings halo's animated horizon back)
//             + matugen image <path> when matugen is installed (Theme follows via theme.source = "matugen")
//   swatch:   ImageMagick, 5 dominant colours of the selected file (debounced; one process at a time)
Singleton {
    id: root
    readonly property string home: Quickshell.env("HOME")
    property string dir: home + "/Pictures/Wallpapers"
    property var files: []                 // absolute paths, sorted
    property bool scanning: false
    property string current: ""            // last applied path ("horizon" = halo's animated wallpaper)
    property var swatch: []                // ["#rrggbb", …] for swatchFor
    property string swatchFor: ""
    property bool hasMatugen: false

    function scan() { if (!lister.running) { scanning = true; lister.running = true } }
    Process {
        id: lister
        command: ["sh", "-c", 'find -L "$1" -type f \\( -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.png" -o -iname "*.webp" \\) 2>/dev/null | sort', "sh", root.dir]
        stdout: StdioCollector { onStreamFinished: { root.files = text.split("\n").filter(s => s.length); root.scanning = false } }
    }
    Process {
        running: true
        command: ["sh", "-c", "command -v matugen >/dev/null && echo yes; cat \"$HOME/.local/state/halo/wallpaper\" 2>/dev/null"]
        stdout: StdioCollector {
            onStreamFinished: {
                const l = text.split("\n")
                root.hasMatugen = l[0] === "yes"
                const cur = (root.hasMatugen ? l[1] : l[0]) || ""
                root.current = cur.trim() || "horizon"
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
        current = path
        if (path === "horizon") {
            Quickshell.execDetached(["sh", "-c", 'mkdir -p "$HOME/.local/state/halo" && printf horizon > "$HOME/.local/state/halo/wallpaper"'])
            return
        }
        Quickshell.execDetached(["sh", "-c",
            'awww img "$1" --transition-type wipe --transition-angle 30 --transition-duration 0.7 --transition-fps 60 && ' +
            'mkdir -p "$HOME/.local/state/halo" && printf %s "$1" > "$HOME/.local/state/halo/wallpaper"' +
            (hasMatugen ? ' && matugen image "$1" >/dev/null 2>&1' : ''), "sh", path])
    }
}
