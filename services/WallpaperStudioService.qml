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
    property alias panelPreviewPath: panels.path
    property alias panelPreviewRev: panels.rev
    property alias panelPreviewRunning: panels.running
    property alias batch: batchRunner
    property string upscaleModel: "realesrgan-x4plus"
    property int upscaleScale: 4
    readonly property var upscaleScales: upscaleModel === "realesr-animevideov3" ? [4, 2, 3] : [4]   // the only model that has 2x and 3x
    onUpscaleScalesChanged: if (!upscaleScales.includes(upscaleScale)) upscaleScale = 4
    property bool checkPortraitOk: false
    property string minOverride: ""          // "" = auto monitor, else "1920x1080" | "2560x1440" | "3840x2160"
    property string galleryUrl: ""
    property var files: []
    property var subfolders: []              // names inside the folder, hidden ones left out
    property string pickedPath: ""           // the file the folder was opened with: listed even without an image extension
    property bool viewing: false             // the full image viewer covers the window (StudioViewer)
    property bool viewingOnly: false         // it was opened straight from a file, so closing it closes the Studio
    signal imageTrashed(string path)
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
    onPanelModeChanged: panels.schedule(); onPanelGapChanged: panels.schedule(); onPanelAngleChanged: panels.schedule()
    onPanelBorderChanged: panels.schedule()
    onPanelQueueChanged: panels.schedule()
    readonly property var combinedFiles: {
        const query = searchText.trim().toLocaleLowerCase()
        const entries = files.filter(f => !query || f.name.toLocaleLowerCase().includes(query))
            .map(f => Object.assign({}, f, { status: SJ.classify(f, minW, minH, checkPortraitOk) }))
        if (sortMode === "name") entries.sort((a, b) => SJ.naturalCompare(a.name, b.name))
        else if (sortMode === "newest") entries.sort((a, b) => b.mtime - a.mtime || SJ.naturalCompare(a.name, b.name))
        else if (sortMode === "largest") entries.sort((a, b) => b.w * b.h - a.w * a.h || a.name.localeCompare(b.name))
        else if (sortMode === "smallest") entries.sort((a, b) => a.w * a.h - b.w * b.h || a.name.localeCompare(b.name))
        return entries
    }
    readonly property var selectedEntry: entryFor(selectedPath)
    function entryFor(path) { return files.find(f => f.path === path) || null }
    function report(line, failed) { statusLine = line; statusError = failed }

    function imageUrl(path) {
        return path ? "file://" + path.split("/").map(part => encodeURIComponent(part)).join("/") : ""
    }

    // a file from the file manager: the picture alone, full screen; closing it goes back to where it was opened
    function openFile(pickedPath) {
        viewingOnly = viewingOnly || !Ui.wallStudioOpen
        openWith("", pickedPath)
        viewing = selectedPath !== ""
    }
    function closeViewer() {
        viewing = false
        if (viewingOnly) Ui.wallStudioOpen = false
        viewingOnly = false
    }
    function copyImage(path) { if (path) fileJobs.run("copy", path) }
    function trashImage(path) { if (path) fileJobs.run("trash", path) }
    function forget(path) {
        const at = combinedFiles.findIndex(f => f.path === path), next = combinedFiles[at + 1] || combinedFiles[at - 1]
        panelQueue = panelQueue.filter(p => p !== path)
        if (lastOutput === path) lastOutput = ""
        if (selectedPath === path) selectedPath = next ? next.path : ""
        files = files.filter(f => f.path !== path)
        if (!selectedPath) closeViewer()
        imageTrashed(path)
        WallpaperService.scan(true)
    }
    function openWith(folderPath, pickedPath) {
        const path = SJ.decodeUrlPath(pickedPath, home)
        searchText = ""                      // a search left from before could hide the picked file
        const slash = path.lastIndexOf("/")
        setFolder(slash >= 0 ? path.slice(0, slash) || "/" : folderPath || folder, path)
        Ui.wallStudioOpen = true
    }

    function setFolder(path, picked) {
        const decoded = SJ.decodeUrlPath(path, home)
        if (!decoded) return
        const p = decoded.replace(/\/+$/, "") || "/"
        if (p !== folder) {
            folder = p
            files = []
            subfolders = []
            selectedPath = ""
            pickedPath = ""
            searchText = ""
            statusLine = "Reading " + p + "…"
            statusError = false
        }
        if (picked) { pickedPath = picked; selectedPath = picked }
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
        scanProc.command = ["python3", toolDir + "/wall-prep-scan.py", "--stream", "--pick", pickedPath, folder, String(minW), String(minH)]
        scanProc.running = true
    }
    signal figureDropped(string path)        // with the Ash figure page open a dropped picture goes to StudioFigures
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
    readonly property bool canCancel: busy && jobProc.running && (busyAction === "upscale" || busyAction === "gallery")
    function cancelJob() { if (canCancel) { jobProc._cancelled = true; jobProc.running = false } }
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
        jobProc.command = [toolDir + "/wall-refresh.sh", wallDir]
        jobProc.running = true
    }
    function _finishJob(code, failedToStart) {
        const result = SJ.finish(root.busyAction, jobProc._pendingOutput, jobProc.command, code, failedToStart, jobProc._cancelled ? qsTr("Stopped.") : jobProc._reason)
        if (!result) return
        const applyOptions = jobProc._pendingApplyOptions; jobProc._pendingApplyOptions = null; jobProc._pendingOutput = ""
        root.busy = false; root.busyAction = ""; root.progress = result.progress; root.statusError = result.statusError
        if (result.statusLine) root.statusLine = result.statusLine
        if (jobProc._cancelled) { root.statusError = false; jobProc._cancelled = false }
        if (result.failedToStart) { root.lastOutput = ""; return }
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
                    if (parsed.listing && parsed.dir === scanProc.requestedFolder) { root.files = parsed.files; root.subfolders = parsed.dirs || [] }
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
            if (code !== 0 || !parsed || parsed.error) {
                root.files = []; root.selectedPath = ""
                root.statusLine = parsed && parsed.error ? parsed.error : "Could not read the input folder."
                root.statusError = true
                root.scanning = false
                return
            }
            root.files = parsed.files || []
            root.subfolders = parsed.dirs || []
            if (!root.selectedEntry) root.selectedPath = ""
            if (!root.busy && !scanProc.preserveStatus) {
                root.statusLine = root.files.length + " images in " + root.folder
                root.statusError = false
            }
            root.scanning = false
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
    StudioPanelPreview { id: panels; studio: root }
    StudioBatch { id: batchRunner; studio: root }
    StudioFileJobs { id: fileJobs; onReported: (line, failed) => root.report(line, failed); onTrashed: path => root.forget(path) }
    Process {
        id: jobProc
        property string _pendingOutput: ""; property var _pendingApplyOptions: null
        property string _reason: ""          // the last thing a tool said on stderr, shown when it fails
        property bool _cancelled: false
        onStarted: _reason = ""
        onRunningChanged: if (!running && root.busyAction !== "") jobSettleTimer.restart()
        stdout: SplitParser { onRead: line => { const t = String(line || "").trim(); if (t) root.statusLine = t } }
        stderr: SplitParser { onRead: line => { const m = String(line || "").match(/([0-9]+(?:\.[0-9]+)?)%/); if (m) root.progress = Math.max(0, Math.min(1, parseFloat(m[1]) / 100)); else if (/^[^\[\s]/.test(line)) jobProc._reason = line.trim() } }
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
