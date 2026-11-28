pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// GitHubService — cached async local git + `gh api` telemetry for RadialHub.
// Strictly refcounted on `users > 0` (zero background polling when RadialHub is closed).
// Cache: ~/.cache/chameleon/github.json
Singleton {
    id: root

    property int users: 0
    property bool loading: false
    property var repos: []
    property double lastPollMs: 0

    readonly property string toolDir: Quickshell.shellDir + "/tools"
    readonly property string cachePath: Quickshell.env("HOME") + "/.cache/chameleon/github.json"
    readonly property var configuredRepos: (ShellState.radial && ShellState.radial.repos) || []

    FileView {
        id: cacheFile
        path: root.cachePath
        printErrors: false
        onLoaded: {
            try {
                const j = JSON.parse(text())
                if (Array.isArray(j.repos)) root.repos = j.repos
            } catch (e) {}
        }
    }

    function refresh(force) {
        if (pollProc.running) return
        const now = Date.now()
        if (!force && lastPollMs > 0 && (now - lastPollMs) < 30000 && repos.length > 0) return
        const list = configuredRepos
        if (!list || list.length === 0) { repos = []; return }
        loading = true
        lastPollMs = now
        pollProc.command = ["python3", root.toolDir + "/poll-github.py", JSON.stringify(list), root.cachePath]
        pollProc.running = true
    }

    Process {
        id: pollProc
        stdout: StdioCollector {
            onStreamFinished: {
                root.loading = false
                try {
                    const parsed = JSON.parse(text)
                    if (Array.isArray(parsed)) root.repos = parsed
                } catch (e) {}
            }
        }
        onExited: root.loading = false
    }

    Timer {
        interval: 120000
        running: root.users > 0
        repeat: true
        onTriggered: root.refresh(true)
    }

    onUsersChanged: if (users > 0) refresh(false)
    onConfiguredReposChanged: if (users > 0) refresh(true)

    function openInBrowser(slug) {
        if (!slug) return
        Quickshell.execDetached(["xdg-open", "https://github.com/" + slug])
    }
    function openRepoTerminal(path) {
        if (!path) return
        const p = path.replace(/^~/, Quickshell.env("HOME"))
        Quickshell.execDetached(["kitty", "--directory", p])
    }
}
