pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io

QtObject {
    id: root
    required property string home
    required property string toolDir
    required property string currentPath
    required property bool skwdSelected
    property bool skwdUnavailable: false
    readonly property bool skwdActive: skwdSelected && !skwdUnavailable
    property var queue: []
    signal externalSelected(string path)
    signal applied(string path, string scheme, string output)
    signal finished(string path, string scheme, string output, string requestId, bool wallpaperOk, string matugenResult)

    onSkwdSelectedChanged: skwdUnavailable = false
    onSkwdActiveChanged: if (skwdActive) watcher.reload()

    property FileView stateFile: FileView {
        id: watcher
        path: (Quickshell.env("XDG_CACHE_HOME") || root.home + "/.cache") + "/skwd-wall-v2/last-wallpaper.json"
        watchChanges: root.skwdActive
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            if (!root.skwdActive) return
            try {
                const state = JSON.parse(text())
                const image = state.type === "static" ? state.path : state.thumb
                if (typeof image === "string" && image.startsWith("/") && image !== root.currentPath && image !== worker.job?.path)
                    root.externalSelected(image)
            } catch (e) { console.warn("Skwd wallpaper state was invalid: " + e) }
        }
    }

    function enqueue(path, scheme, matugen, type, pos, duration, options, source, mode) {
        const output = (options.output && options.output !== "All outputs") ? String(options.output) : ""
        const args = [toolDir + "/apply-wallpaper.sh", path, scheme, matugen ? "1" : "0",
                      type || "none", pos || "center", duration, options.fit === "Fit" ? "fit" : "crop",
                      output, source || "native", mode === "light" ? "light" : "dark"]
        const requestId = String(options.requestId || "")
        if (!requestId && worker.job?.args.join("\u0000") === args.join("\u0000") && !queue.length) return
        queue.filter(job => job.output === output).forEach(job =>
            root.finished(job.path, job.scheme, job.output, job.requestId, false, "superseded"))
        queue = queue.filter(job => job.output !== output).concat([{ path: path, scheme: scheme, output: output, args: args, requestId: requestId, matugen: matugen }])
        pump()
    }

    function completeJob(code, failedToStart) {
        const job = worker.job
        if (!job) return
        const ok = !failedToStart && code === 0
        if (ok) root.applied(job.path, job.scheme, job.output)
        else console.warn("Wallpaper application failed: " + job.path)
        root.finished(job.path, job.scheme, job.output, job.requestId, ok,
            failedToStart ? "not-run" : worker.matugenResult)
        worker.job = null
        Qt.callLater(root.pump)
    }

    function pump() {
        if (worker.job || !queue.length) return
        worker.job = queue[0]
        queue = queue.slice(1)
        worker.command = worker.job.args
        worker.running = true
    }

    property Process driver: Process {
        id: worker
        property var job: null
        property string matugenResult: "not-requested"
        stdout: SplitParser {
            onRead: line => {
                const prefix = "CHAMELEON_MATUGEN="
                if (line.startsWith(prefix)) worker.matugenResult = line.slice(prefix.length).trim()
            }
        }
        onStarted: { settleTimer.stop(); matugenResult = job && job.matugen ? "pending" : "not-requested" }
        onRunningChanged: if (!running && job) settleTimer.restart()
        onExited: code => {
            settleTimer.stop()
            root.completeJob(code, false)
        }
    }
    property Timer settleTimer: Timer {
        id: settleTimer
        interval: 1500
        onTriggered: if (!worker.running && worker.job) root.completeJob(-1, true)
    }
}
