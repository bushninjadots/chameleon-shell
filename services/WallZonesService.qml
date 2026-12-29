pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "theme/WallInk.js" as WallInk

// WallZonesService — computes per-zone wallpaper luminance (and a fine grid for desktop widgets) once per wallpaper change.
// Zero idle timers or polling; stays inert when no wallpaper path is active.
Singleton {
    id: root
    readonly property string script: Quickshell.shellDir + "/tools/wall-zones.py"
    property var zones: ({})
    property var grid: null          // { w, h, cells, rgb }: linear luminance and 0xRRGGBB cells over the screen (tools/wall-zones.py)
    property string _lastPath: ""

    function lumaFor(zone, fallback) {
        const z = zones || {}
        const v = z[zone] !== undefined ? z[zone] : (z.global !== undefined ? z.global : fallback)
        const n = Number(v)
        return isFinite(n) ? Math.max(0, Math.min(1, n)) : (Number(fallback) || 0.15)
    }

    // what a rect of the screen sits on, in 0..1 screen fractions: { mean, lo, hi } (lo/hi: 10th/90th percentile cell)
    function rectStats(nx, ny, nw, nh, fallback) {
        const g = root.grid
        const f = Number(fallback) || 0.15
        if (!g || !g.cells || !(g.w > 0) || !(g.h > 0)) return { mean: f, lo: f, hi: f }
        const x0 = Math.max(0, Math.floor(nx * g.w)), x1 = Math.min(g.w - 1, Math.ceil((nx + nw) * g.w) - 1)
        const y0 = Math.max(0, Math.floor(ny * g.h)), y1 = Math.min(g.h - 1, Math.ceil((ny + nh) * g.h) - 1)
        const v = []
        let sum = 0
        for (let y = y0; y <= y1; y++) for (let x = x0; x <= x1; x++) { const c = Number(g.cells[y * g.w + x]) || 0; v.push(c); sum += c }
        if (!v.length) return { mean: f, lo: f, hi: f }
        v.sort((a, b) => a - b)
        return { mean: sum / v.length, lo: v[Math.floor((v.length - 1) * 0.1)], hi: v[Math.ceil((v.length - 1) * 0.9)] }
    }

    // the wallpaper's hue under a rect, in the same fractions: { h, c } (OKLCH), or null while nothing is known
    function rectTint(nx, ny, nw, nh) {
        const g = root.grid
        if (!g || !g.rgb || !g.rgb.length || !(g.w > 0) || !(g.h > 0)) return null
        const x0 = Math.max(0, Math.floor(nx * g.w)), x1 = Math.min(g.w, Math.ceil((nx + nw) * g.w))
        const y0 = Math.max(0, Math.floor(ny * g.h)), y1 = Math.min(g.h, Math.ceil((ny + nh) * g.h))
        const under = []
        for (let y = y0; y < y1; y++) for (let x = x0; x < x1; x++) under.push(g.rgb[y * g.w + x])
        return WallInk.tint(under, g.rgb)
    }

    function probe(path) {
        const p = String(path || "").trim()
        if (!p || p === _lastPath) return
        _lastPath = p
        proc.running = false
        const s = Quickshell.screens.length ? Quickshell.screens[0] : null
        proc.command = ["python3", "-I", root.script, p, "--screen", (s ? s.width : 1920) + "x" + (s ? s.height : 1080)]
        proc.running = true
    }

    Connections {
        target: WallpaperService
        function onCurrentChanged() { root.probe(WallpaperService.current) }
    }

    Component.onCompleted: if (WallpaperService.current) probe(WallpaperService.current)

    Process {
        id: proc
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const j = JSON.parse(text)
                    if (j && j.zones && typeof j.zones === "object") root.zones = j.zones
                    root.grid = j && j.grid && j.grid.cells ? j.grid : null
                } catch (e) {}
            }
        }
    }
}
