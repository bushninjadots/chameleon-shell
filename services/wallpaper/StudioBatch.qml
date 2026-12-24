pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io

// StudioBatch — copies or upscales many Studio images in turn. It lives in the service, so closing the window does not stop it.
Scope {
    id: root
    required property var studio
    property var selectedPaths: []
    property var jobs: []
    property var failedPaths: []
    property string action: ""
    property string lastAction: "copy"
    property int completed: 0
    property int jobCount: 0
    property real itemProgress: 0
    property string status: ""
    property bool cancelled: false
    property bool clearSelectionOnFinish: false
    property string batchOutputDir: ""
    property string batchModel: ""
    property int batchScale: 4
    readonly property bool running: jobs.length > 0
    readonly property int total: jobCount

    function contains(path) { return selectedPaths.indexOf(path) >= 0 }
    function toggle(path) {
        if (!path) return
        selectedPaths = contains(path) ? selectedPaths.filter(p => p !== path) : selectedPaths.concat([path])
    }
    function clear() { if (!running) selectedPaths = [] }
    function selectVisible(paths) {
        if (!running) selectedPaths = paths.slice()
    }
    function run(kind, paths) {
        if (running || !paths.length) return
        lastAction = kind
        failedPaths = []
        cancelled = false
        clearSelectionOnFinish = false
        completed = 0
        jobCount = paths.length
        action = kind
        jobs = paths.slice()
        batchOutputDir = root.studio.outputDir
        batchModel = root.studio.upscaleModel
        batchScale = root.studio.upscaleScale
        Qt.callLater(startNext)
    }
    function retryFailed() {
        if (!running && failedPaths.length) run(lastAction, failedPaths)
    }
    function cancel() {
        if (!running) return
        cancelled = true
        status = qsTr("Will stop after the current image…")
    }
    function startNext() {
        if (cancelled || !jobs.length) { finish(); return }
        const path = jobs[0]
        const name = path.split("/").pop()
        itemProgress = 0
        status = qsTr("%1/%2 · %3").arg(completed + 1).arg(total).arg(name)
        if (action === "copy") {
            worker.command = ["python3", root.studio.toolDir + "/wall-save-copy.py", path, batchOutputDir]
        } else {
            const base = name.replace(/\.[^.]+$/, "")
            const out = batchOutputDir + "/" + base + "-" + batchScale
                + "x-batch-" + Date.now() + "-" + completed + ".png"
            worker.command = [root.studio.toolDir + "/upscale-wallpaper.sh", path, out,
                batchModel, String(batchScale)]
        }
        worker.running = true
    }
    function finish() {
        const wasCancelled = cancelled
        const clearSelection = clearSelectionOnFinish
        jobs = []
        action = ""
        itemProgress = 0
        cancelled = false
        clearSelectionOnFinish = false
        if (clearSelection) { selectedPaths = []; failedPaths = [] }
        status = clearSelection ? qsTr("Source folder changed · stopped after current image")
            : wasCancelled ? qsTr("Cancelled · %1 completed · %2 failed").arg(completed).arg(failedPaths.length)
            : failedPaths.length ? qsTr("Finished · %1 completed · %2 failed").arg(completed).arg(failedPaths.length)
            : qsTr("Finished · %1 images").arg(completed)
        if (completed > 0) root.studio.scan(true)
    }
    function onItemFinished(code, failedToStart) {
        const path = jobs.length ? jobs[0] : ""
        if (code === 0 && !failedToStart) completed++
        else if (path) failedPaths = failedPaths.concat([path])
        jobs = jobs.slice(1)
        itemSettle.stop()
        if (cancelled) { finish(); return }
        Qt.callLater(startNext)
    }

    Connections {
        target: root.studio
        function onImageTrashed(path) { root.selectedPaths = root.selectedPaths.filter(p => p !== path); root.failedPaths = root.failedPaths.filter(p => p !== path) }
        function onFolderChanged() {
            if (!root.running) { root.selectedPaths = []; root.failedPaths = [] }
            else {
                root.clearSelectionOnFinish = true
                root.cancelled = true
                root.status = qsTr("Source folder changed · stopping after current image…")
            }
        }
    }

    Process {
        id: worker
        stdout: SplitParser {
            onRead: line => {
                const text = String(line || "").trim()
                if (text) root.status = qsTr("%1/%2 · %3").arg(root.completed + 1).arg(root.total).arg(text)
            }
        }
        stderr: SplitParser {
            onRead: line => {
                const match = String(line || "").match(/([0-9]+(?:\.[0-9]+)?)%/)
                if (match) root.itemProgress = Math.max(0, Math.min(1, Number(match[1]) / 100))
            }
        }
        onRunningChanged: if (!running && root.jobs.length && !root.cancelled) itemSettle.restart()
        onExited: code => root.onItemFinished(code, false)
    }
    Timer {
        id: itemSettle
        interval: 1200
        onTriggered: if (!worker.running && root.jobs.length) root.onItemFinished(-1, true)
    }
}
