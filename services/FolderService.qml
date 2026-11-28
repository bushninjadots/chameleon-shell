pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// FolderService — configurable pinned directories + recent files for RadialHub.
// Strictly refcounted on `users > 0` (zero idle scanning when RadialHub is closed).
Singleton {
    id: root

    property int users: 0
    property var entries: []

    readonly property string toolDir: Quickshell.shellDir + "/tools"
    readonly property var configuredFolders: (ShellState.radial && ShellState.radial.folders) || []

    function refresh() {
        if (scanProc.running) return
        const list = configuredFolders
        if (!list || list.length === 0) { entries = []; return }
        scanProc.command = ["python3", root.toolDir + "/scan-folders.py", JSON.stringify(list)]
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
