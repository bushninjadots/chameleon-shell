pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// WallZonesService — computes per-zone wallpaper luminance once per wallpaper change.
// Zero idle timers or polling; stays inert when no wallpaper path is active.
Singleton {
    id: root
    readonly property string script: Quickshell.shellDir + "/tools/wall-zones.py"
    property var zones: ({})
    property string _lastPath: ""

    function lumaFor(zone, fallback) {
        const z = zones || {}
        const v = z[zone] !== undefined ? z[zone] : (z.global !== undefined ? z.global : fallback)
        const n = Number(v)
        return isFinite(n) ? Math.max(0, Math.min(1, n)) : (Number(fallback) || 0.15)
    }

    function probe(path) {
        const p = String(path || "").trim()
        if (!p || p === _lastPath) return
        _lastPath = p
        proc.running = false
        proc.command = ["python3", root.script, p]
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
                } catch (e) {}
            }
        }
    }
}
