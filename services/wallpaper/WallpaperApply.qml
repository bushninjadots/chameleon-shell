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

    function enqueue(path, scheme, matugen, type, pos, duration, options, source) {
        const output = (options.output && options.output !== "All outputs") ? String(options.output) : ""
        const args = [toolDir + "/apply-wallpaper.sh", path, scheme, matugen ? "1" : "0",
                      type || "none", pos || "center", duration, options.fit === "Fit" ? "fit" : "crop",
                      output, source || "native"]
        if (worker.job?.args.join("\u0000") === args.join("\u0000") && !queue.length) return
        queue = queue.filter(job => job.output !== output).concat([{ path: path, scheme: scheme, output: output, args: args }])
        pump()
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
        onExited: code => {
            if (job && code === 0) root.applied(job.path, job.scheme, job.output)
            else if (job) console.warn("Wallpaper application failed: " + job.path)
            job = null
            Qt.callLater(root.pump)
        }
    }
}
