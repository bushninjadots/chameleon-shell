pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// FolderService — configurable pinned directories + recent files for RadialHub.
// Strictly refcounted on `users > 0` (zero idle scanning when RadialHub is closed).
Singleton {
    id: root

    property int users: 0
    property var entries: []        // [{ name, path, expandedPath, exists, recent: [{ name, path, isDir }] }]

    readonly property var configuredFolders: (ShellState.radial && ShellState.radial.folders) || []

    function refresh() {
        if (scanProc.running) return
        const list = configuredFolders
        if (!list || list.length === 0) { entries = []; return }
        const py = `
import json, os, sys
cfg = json.loads(sys.argv[1])
out = []
for item in cfg:
    raw = item if isinstance(item, str) else str(item.get("path", ""))
    ep = os.path.expanduser(raw)
    name = (item.get("name", "") if isinstance(item, dict) else "") or os.path.basename(ep.rstrip("/")) or raw
    exists = os.path.isdir(ep)
    rec = []
    if exists:
        try:
            items = []
            for de in os.scandir(ep):
                if de.name.startswith("."): continue
                try: mt = de.stat().st_mtime
                except Exception: mt = 0
                items.append((mt, de.name, de.path, de.is_dir()))
            items.sort(key=lambda t: t[0], reverse=True)
            for _, nm, fp, isd in items[:8]:
                rec.append({"name": nm, "path": fp, "isDir": isd})
        except Exception:
            pass
    out.append({"name": name, "path": raw, "expandedPath": ep, "exists": exists, "recent": rec})
print(json.dumps(out))
`
        scanProc.command = ["python3", "-c", py, JSON.stringify(list)]
        scanProc.running = true
    }

    Process {
        id: scanProc
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const parsed = JSON.parse(text)
                    if (Array.isArray(parsed)) root.entries = parsed
                } catch (e) {}
            }
        }
    }

    onUsersChanged: if (users > 0) refresh()
    onConfiguredFoldersChanged: if (users > 0) refresh()

    function openPath(path) {
        if (!path) return
        const p = String(path).replace(/^~/, Quickshell.env("HOME"))
        Quickshell.execDetached(["xdg-open", p])
    }
    function openTerminalAt(path) {
        if (!path) return
        const p = String(path).replace(/^~/, Quickshell.env("HOME"))
        Quickshell.execDetached(["kitty", "--directory", p])
    }
}
