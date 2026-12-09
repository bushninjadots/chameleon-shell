pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "wallpaper"
import "wallpaper/StudioJob.js" as SJ
Singleton {
    id: root
    readonly property string home: Quickshell.env("HOME")
    readonly property string toolDir: Quickshell.shellDir + "/tools"
    readonly property string wallDir: home + "/Pictures/Wallpapers"
    property string folder: home + "/Pictures"
    property string outputDir: wallDir
    property string searchText: ""
    property string sortMode: "name"
    property int thumbnailWidth: 200
    property string selectedPath: ""
    property var panelQueue: []
    property alias applyRecord: applyFeedback.record
    property string panelMode: "shards"      // strips | shards | slice
    property int panelGap: 12
    property int panelAngle: 10
    property bool panelBorder: true
    property string panelPreviewPath: ""
    property int panelPreviewRev: 0
    property bool panelPreviewRunning: false
    property string upscaleModel: "realesrgan-x4plus"
    property int upscaleScale: 4
    property bool checkPortraitOk: false
    property string minOverride: ""          // "" = auto monitor, else "1920x1080" | "2560x1440" | "3840x2160"
    property string galleryUrl: ""
    property var files: []
    property bool scanning: false
    property bool busy: false
    property string busyAction: ""; property real progress: 0
    property string statusLine: "Choose an input folder to browse its images."; property bool statusError: false
    property string lastOutput: ""; property int outputRev: 0
    readonly property int passingCount: files.filter(f => SJ.classify(f, minW, minH, checkPortraitOk) === "pass").length
    readonly property int minW: {
        if (minOverride) return parseInt(minOverride.split("x")[0], 10) || 1920
        const m = Hyprland.focusedMonitor
        return m && m.width > 0 ? Math.round(m.width) : 1920
    }
    readonly property int minH: {
        if (minOverride) return parseInt(minOverride.split("x")[1], 10) || 1080
        const m = Hyprland.focusedMonitor
        return m && m.height > 0 ? Math.round(m.height) : 1080
    }
    onPanelModeChanged: schedulePanelPreview()
    onPanelGapChanged: schedulePanelPreview()
    onPanelAngleChanged: schedulePanelPreview()
    onPanelBorderChanged: schedulePanelPreview()
    onPanelQueueChanged: schedulePanelPreview()
    function previewPath() {
        return (Quickshell.env("XDG_CACHE_HOME") || (home + "/.cache")) + "/chameleon/panel-preview.jpg"
    }
    function schedulePanelPreview() {
        if (panelQueue.length < 2) {
            previewTimer.stop()
            panelPreviewPath = ""
            panelPreviewRev++
            return
        }
        previewTimer.restart()
    }

    function renderPanelPreview() {
        if (panelQueue.length < 2) return
        if (previewProc.running) { previewProc.pending = true; return }
        previewProc.pending = false
        const w = 640
        const h = Math.max(120, Math.round(w * minH / Math.max(1, minW)))
        panelPreviewRunning = true
        previewProc.command = [toolDir + "/make-panels.sh", panelMode, previewPath(), "--size", w + "x" + h,
            "--gap", String(panelGap), "--angle", String(panelAngle),
            "--border", panelBorder ? "auto" : "none"].concat(panelQueue)
        previewProc.running = true
    }

    readonly property var combinedFiles: {
        const query = searchText.trim().toLocaleLowerCase()
        const entries = files.filter(f => !query || f.name.toLocaleLowerCase().includes(query))
            .map(f => Object.assign({}, f, { status: SJ.classify(f, minW, minH, checkPortraitOk) }))
        if (sortMode === "largest") entries.sort((a, b) => b.w * b.h - a.w * a.h || a.name.localeCompare(b.name))
        else if (sortMode === "smallest") entries.sort((a, b) => a.w * a.h - b.w * b.h || a.name.localeCompare(b.name))
        else if (sortMode === "resolution") entries.sort((a, b) => b.w - a.w || b.h - a.h || a.name.localeCompare(b.name))
        return entries
    }
    readonly property var selectedEntry: files.find(f => f.path === selectedPath) || null

    function imageUrl(path) {
        return path ? "file://" + path.split("/").map(part => encodeURIComponent(part)).join("/") : ""
    }

    function openWith(folderPath, pickedPath) {
        const path = pickedPath || ""
        const slash = path.lastIndexOf("/")
        setFolder(slash >= 0 ? path.slice(0, slash) || "/" : folderPath || folder, path)
        Ui.wallStudioOpen = true
    }

    function setFolder(path, pickedPath) {
        const decoded = SJ.decodeUrlPath(path, home)
        if (!decoded) return
        const p = decoded.replace(/\/+$/, "") || "/"
        if (p !== folder) {
            folder = p
            files = []
            selectedPath = ""
            statusLine = "Reading " + p + "…"
            statusError = false
        }
        if (pickedPath) selectedPath = pickedPath
        scan()
    }
    function scan(preserveStatus = false) {
        if (scanProc.running) {
            scanProc.pending = true
            scanProc.pendingFolder = folder
            scanProc.pendingPreserveStatus = preserveStatus
            return
        }
        scanning = true
        scanProc.pending = false
        scanProc.preserveStatus = preserveStatus
        scanProc.requestedFolder = folder
        scanProc.result = null
        scanProc.command = ["python3", toolDir + "/wall-prep-scan.py", "--stream", folder, String(minW), String(minH)]
        scanProc.running = true
    }
    function droppedPath(event) {
        return event.hasUrls && event.urls.length === 1 ? SJ.decodeUrlPath(event.urls[0], home) : ""
    }
    function handleDrop(event) {
        const path = droppedPath(event)
        if (!path || dropScanProc.running) return
        dropScanProc.command = ["python3", toolDir + "/wall-prep-scan.py", "--paths", String(minW), String(minH), path]
        dropScanProc.running = true
    }
    function queueIndex(path) { return panelQueue.indexOf(path) }
    function moveQueue(path, delta) { panelQueue = SJ.reorderQueue(panelQueue, path, delta) }
    function toggleQueue(path) {
        if (!path) return
        const i = panelQueue.indexOf(path)
        const next = panelQueue.slice()
        if (i >= 0) next.splice(i, 1); else if (next.length < 6) next.push(path)
        panelQueue = next
    }
    function clearQueue() { panelQueue = [] }
    function saveCopy(path) {
        if (busy || !path) return
        busy = true; busyAction = "save"; progress = 0; statusError = false
        statusLine = "Saving a copy to " + outputDir + "…"
        jobProc._pendingOutput = ""
        jobProc.command = ["python3", toolDir + "/wall-save-copy.py", path, outputDir]
        jobProc.running = true
    }
    function runCheck(withUpscale) {
        if (busy || scanning) return
        busy = true; busyAction = "check"; progress = 0; statusError = false
        statusLine = "Exporting images to " + outputDir + "…"
        const args = [toolDir + "/check-wallpapers.sh", folder, "--output", outputDir, "--copy",
            "--min", minW + "x" + minH, "--model", upscaleModel]
        if (checkPortraitOk) args.push("--portrait-ok")
        if (withUpscale) args.push("--upscale")
        jobProc._pendingOutput = ""; jobProc.command = args; jobProc.running = true
    }
    function runUpscale(srcPath) {
        if (busy || !srcPath) return
        const base = srcPath.split("/").pop().replace(/\.[^.]+$/, "")
        const name = base + "-" + upscaleScale + "x-" + Date.now() + ".png"
        const out = outputDir + "/" + name
        busy = true; busyAction = "upscale"; progress = 0; statusError = false; lastOutput = ""
        statusLine = "AI upscaling " + upscaleScale + "x (" + upscaleModel + ") → " + name + "…"
        jobProc._pendingOutput = out
        jobProc.command = [toolDir + "/upscale-wallpaper.sh", srcPath, out, upscaleModel, String(upscaleScale)]
        jobProc.running = true
    }
    function runMakePanels() {
        if (busy || panelQueue.length < 2) return
        const out = outputDir + "/panel-" + panelMode + "-" + Date.now() + ".jpg"
        busy = true; busyAction = "panels"; progress = 0.2; statusError = false; lastOutput = ""
        statusLine = "Composing " + panelMode + " (" + panelQueue.length + " images)…"
        jobProc._pendingOutput = out
        const args = [toolDir + "/make-panels.sh", panelMode, out, "--size", minW + "x" + minH, "--gap", String(panelGap),
                      "--angle", String(panelAngle), "--border", panelBorder ? "auto" : "none"].concat(panelQueue)
        jobProc.command = args; jobProc.running = true
    }
    function runGalleryDl(url) {
        const u = String(url || galleryUrl).trim()
        if (busy || !u) return
        busy = true; busyAction = "gallery"; progress = 0.2; statusError = false; jobProc._pendingOutput = ""
        statusLine = "Downloading to " + outputDir + "…"
        jobProc.command = ["gallery-dl", "-D", outputDir, "--", u]; jobProc.running = true
    }
    function runIndex() {
        if (busy) return
        busy = true; busyAction = "index"; progress = 0.2; statusError = false; jobProc._pendingOutput = ""
        statusLine = "Indexing colours & building thumbnails for Wallpapers/…"
        jobProc.command = ["python3", "-c",
            "import subprocess, sys; [subprocess.run([sys.argv[i], sys.argv[3]], check=False) for i in (1, 2)]; print('Wallpaper index & thumbs updated')",
            toolDir + "/wall-index.sh", toolDir + "/wall-thumbs.sh", wallDir]
        jobProc.running = true
    }
    function _finishJob(code, failedToStart) {
        const result = SJ.finish(root.busyAction, jobProc._pendingOutput, jobProc.command, code, failedToStart)
        if (!result) return
        const applyOptions = jobProc._pendingApplyOptions; jobProc._pendingApplyOptions = null; jobProc._pendingOutput = ""
        root.busy = false; root.busyAction = ""; root.progress = result.progress; root.statusError = result.statusError
        if (result.failedToStart) { root.lastOutput = ""; root.statusLine = result.statusLine; return }
        if (result.output) { root.lastOutput = result.output; root.outputRev++; WallpaperService.scan(true); if (result.action === "fit-wallpaper") root.beginApply(result.output, applyOptions || { fit: "Fit" }) }
        else if (result.rescan) WallpaperService.scan(true)
        if (root.folder === root.outputDir) root.scan(true)
    }
    function applyMatugen(srcPath, fitMode, outputName, targetWidth, targetHeight) {
        if (!srcPath || busy) return
        const fit = fitMode === "Fill" ? "Fill" : fitMode === "Backdrop" ? "Backdrop" : "Fit", output = outputName && outputName !== "All outputs" ? String(outputName) : ""
        if (fit === "Backdrop") {
            const w = Math.max(1, Number(targetWidth) || minW), h = Math.max(1, Number(targetHeight) || minH)
            const out = outputDir + "/" + srcPath.split("/").pop().replace(/\.[^.]+$/, "") + "-screen-" + Date.now() + ".png"
            busy = true; busyAction = "fit-wallpaper"; progress = 0; statusError = false; lastOutput = ""
            statusLine = "Creating " + w + "×" + h + " wallpaper canvas…"; jobProc._pendingOutput = out; jobProc._pendingApplyOptions = { fit: "Fit", output: output }
            jobProc.command = [toolDir + "/fit-wallpaper.sh", srcPath, out, w + "x" + h]; jobProc.running = true
            return
        }
        beginApply(srcPath, { fit: fit, output: output })
    }
    function beginApply(path, options) { if (!path || busy) return; busy = true; busyAction = "apply"; progress = 0; statusError = false; statusLine = "Applying wallpaper and palette…"; applyFeedback.begin(path, options) }
    function retryApply() { applyFeedback.retry() }
    StudioApply { id: applyFeedback; wallpaperService: WallpaperService; onStatusReported: (line, failed, progressValue) => { root.busy = false; root.busyAction = ""; root.progress = progressValue; root.statusError = failed; root.statusLine = line } }
    function pickFolder(forOutput) {
        if (pickProc.running) return
        pickProc.forOutput = Boolean(forOutput)
        pickProc.command = [toolDir + "/pick-image.sh", "dir", forOutput ? outputDir : folder,
            forOutput ? "Choose output folder" : "Choose input folder"]
        pickProc.running = true
    }
    Process {
        id: scanProc
        property bool pending: false
        property string requestedFolder: ""
        property string pendingFolder: ""
        property bool preserveStatus: false
        property bool pendingPreserveStatus: false
        property var result: null
        stdout: SplitParser {
            onRead: line => {
                if (scanProc.pending || scanProc.requestedFolder !== root.folder) return
                try {
                    const parsed = JSON.parse(line)
                    if (parsed.listing && parsed.dir === scanProc.requestedFolder) root.files = parsed.files
                    else scanProc.result = parsed
                } catch (_) {}
            }
        }
        onExited: code => {
            if (scanProc.pending || scanProc.requestedFolder !== root.folder) {
                scanProc.pending = false
                root.scanning = false
                const preserve = scanProc.pendingPreserveStatus
                Qt.callLater(() => root.scan(preserve))
                return
            }
            const parsed = scanProc.result
            scanProc.result = null
            root.scanning = false
            if (code !== 0 || !parsed || parsed.error) {
                root.files = []; root.selectedPath = ""
                root.statusLine = parsed && parsed.error ? parsed.error : "Could not read the input folder."
                root.statusError = true
                return
            }
            root.files = parsed.files || []
            if (!root.selectedEntry) root.selectedPath = ""
            if (!root.busy && !scanProc.preserveStatus) {
                root.statusLine = root.files.length + " images in " + root.folder
                root.statusError = false
            }
        }
    }
    Process {
        id: dropScanProc
        property string buf: ""
        stdout: SplitParser { splitMarker: ""; onRead: d => dropScanProc.buf += d }
        onStarted: buf = ""
        onExited: code => {
            try {
                const result = code === 0 ? JSON.parse(buf) : {}
                if (result.isDir && result.dir) { root.setFolder(result.dir); return }
                if (result.files && result.files.length) { root.openWith("", result.files[0].path); return }
            } catch (_) {}
            root.statusLine = "Drop one folder or a supported image."
            root.statusError = true
        }
    }
    Timer {
        id: previewTimer
        interval: 250
        onTriggered: root.renderPanelPreview()
    }
    Process {
        id: previewProc
        property bool pending: false
        onExited: code => {
            root.panelPreviewRunning = false
            if (code === 0) {
                root.panelPreviewPath = root.previewPath()
                root.panelPreviewRev++
            }
            if (previewProc.pending) {
                previewProc.pending = false
                Qt.callLater(root.renderPanelPreview)
            }
        }
    }
    Process {
        id: jobProc
        property string _pendingOutput: ""; property var _pendingApplyOptions: null
        onRunningChanged: if (!running && root.busyAction !== "") jobSettleTimer.restart()
        stdout: SplitParser { onRead: line => { const t = String(line || "").trim(); if (t) root.statusLine = t } }
        stderr: SplitParser { onRead: line => { const m = String(line || "").match(/([0-9]+(?:\.[0-9]+)?)%/); if (m) root.progress = Math.max(0, Math.min(1, parseFloat(m[1]) / 100)) } }
        onExited: code => {
            jobSettleTimer.stop()
            root._finishJob(code, false)
        }
    }
    Timer {
        id: jobSettleTimer
        interval: 1500
        repeat: false
        onTriggered: {
            if (!jobProc.running && root.busyAction !== "") root._finishJob(-1, true)
        }
    }
    Process {
        id: pickProc
        property bool forOutput: false
        property string buf: ""
        stdout: SplitParser { splitMarker: ""; onRead: d => pickProc.buf += d }
        onStarted: buf = ""
        onExited: code => {
            const raw = pickProc.buf.trim(); pickProc.buf = ""
            if (code !== 0 || !raw) return
            if (pickProc.forOutput) root.outputDir = raw.replace(/\/+$/, "") || "/"
            else root.setFolder(raw)
        }
    }
}
