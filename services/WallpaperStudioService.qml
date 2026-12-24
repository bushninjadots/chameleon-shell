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
    property alias desk: deskState           // what the Studio keeps between visits, results next to their originals, picture edits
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
    readonly property bool watching: Ui.wallStudioOpen
    property bool viewingOnly: false         // it was opened straight from a file, so closing it closes the Studio
    signal imageTrashed(string path)
    property bool scanning: false
    property bool busy: false
    property string busyAction: ""; property real progress: 0
    readonly property string idleLine: qsTr("Open a folder to see its pictures.")
    property string statusLine: idleLine; property bool statusError: false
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
    function entryFor(path) { return files.find(f => f.path === path) || (path && deskState.result && deskState.result.path === path ? deskState.result : null) }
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
    signal refreshing()                      // the list is about to be replaced (the grid keeps its place)
    function showFiles(list, dirs) {
        subfolders = dirs || []
        if (JSON.stringify(list) === JSON.stringify(files)) return
        refreshing()
        files = list
    }
    function copyImage(path) { if (path) fileJobs.run("copy", path) }
    function showInFolder(path) { if (path) fileJobs.run("folder", path) }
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
            statusLine = qsTr("Reading the folder…")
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
    // one job at a time: what it is, what to say, the file it makes ("" = none) and its command
    function startJob(action, line, output, command) {
        if (busy) return false
        busy = true; busyAction = action; progress = 0; statusError = false; statusLine = line
        if (output) lastOutput = ""
        jobProc._pendingOutput = output; jobProc.command = command; jobProc.running = true
        return true
    }
    function outputFor(srcPath, suffix, ext) { return outputDir + "/" + srcPath.split("/").pop().replace(/\.[^.]+$/, "") + "-" + suffix + "-" + stamp() + "." + ext }
    function stamp() { return Qt.formatDateTime(new Date(), "yyyyMMdd-HHmmss") }
    function saveCopy(path) { if (path) startJob("save", qsTr("Saving a copy…"), "", ["python3", toolDir + "/wall-save-copy.py", path, outputDir]) }
    function runCheck(withUpscale) {
        if (busy || scanning) return
        const args = [toolDir + "/check-wallpapers.sh", folder, "--output", outputDir, "--copy", "--min", minW + "x" + minH, "--model", upscaleModel]
        if (checkPortraitOk) args.push("--portrait-ok")
        if (withUpscale) args.push("--upscale")
        startJob("check", qsTr("Copying the pictures that fit…"), "", args)
    }
    // past this a side is longer than a graphics card can show
    function upscaleTooLarge(entry) { return Boolean(entry) && Math.max(entry.w, entry.h) * upscaleScale > 16384 }
    function runUpscale(srcPath) {
        if (!srcPath || upscaleTooLarge(entryFor(srcPath))) return
        const out = outputFor(srcPath, upscaleScale + "x", "png")
        if (startJob("upscale", qsTr("Making a %1× larger copy…").arg(upscaleScale), out,
            [toolDir + "/upscale-wallpaper.sh", srcPath, out, upscaleModel, String(upscaleScale)])) deskState.remember(out, srcPath)
    }
    readonly property bool canCancel: busy && jobProc.running && (busyAction === "upscale" || busyAction === "gallery")
    function cancelJob() { if (canCancel) { jobProc._cancelled = true; jobProc.running = false } }
    function runMakePanels() {
        if (panelQueue.length < 2) return
        const out = outputDir + "/collage-" + panelMode + "-" + stamp() + ".jpg"
        startJob("panels", "Composing " + panelMode + " (" + panelQueue.length + " images)…", out, [toolDir + "/make-panels.sh", panelMode, out,
            "--size", minW + "x" + minH, "--gap", String(panelGap), "--angle", String(panelAngle), "--border", panelBorder ? "auto" : "none"].concat(panelQueue))
    }
    function runGalleryDl(url) {
        const u = String(url || galleryUrl).trim()
        if (u) startJob("gallery", "Downloading to " + outputDir + "…", "", ["gallery-dl", "-D", outputDir, "--", u])
    }
    function runIndex() { startJob("index", "Indexing colours & building thumbnails for Wallpapers/…", "", [toolDir + "/wall-refresh.sh", wallDir]) }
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
        const plain = /\.(png|jpe?g|webp|avif|bmp)$/i.test(srcPath)     // what the wallpaper program reads by itself
        if (fit === "Backdrop" || !plain) {
            const w = Math.max(1, Number(targetWidth) || minW), h = Math.max(1, Number(targetHeight) || minH), backdrop = fit === "Backdrop"
            const out = outputFor(srcPath, backdrop ? "screen" : "wallpaper", "png")
            if (startJob("fit-wallpaper", "Making " + out.split("/").pop() + "…", out, backdrop ? [toolDir + "/fit-wallpaper.sh", srcPath, out, w + "x" + h] : [toolDir + "/image-edit.sh", srcPath, out]))
                jobProc._pendingApplyOptions = { fit: backdrop ? "Fit" : fit, output: output }
            return
        }
        beginApply(srcPath, { fit: fit, output: output })
    }
    function beginApply(path, options) { if (!path || busy) return; busy = true; busyAction = "apply"; progress = 0; statusError = false; statusLine = qsTr("Setting the wallpaper and its colours…"); applyFeedback.begin(path, options) }
    function retryApply() { applyFeedback.retry() }
    function undoApply() { const r = applyRecord; if (r && r.previous) beginApply(r.previous.path, r.previous.options) }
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
                    if (parsed.listing && parsed.dir === scanProc.requestedFolder) { if (!root.files.length) root.showFiles(parsed.files, parsed.dirs) }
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
            if (parsed && parsed.error && root.folder !== root.home + "/Pictures") { root.scanning = false; root.setFolder(root.home + "/Pictures"); return }   // gone since last time
            if (code !== 0 || !parsed || parsed.error) {
                root.files = []; root.selectedPath = ""
                root.statusLine = parsed && parsed.error ? parsed.error : qsTr("Could not read this folder.")
                root.statusError = true
                root.scanning = false
                return
            }
            root.showFiles(parsed.files || [], parsed.dirs)
            if (!root.selectedEntry) root.selectedPath = ""
            if (!root.busy && (!scanProc.preserveStatus || root.statusLine === root.idleLine)) {
                root.statusLine = root.files.length === 1 ? qsTr("1 picture in this folder") : qsTr("%1 pictures in this folder").arg(root.files.length)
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
            root.statusLine = qsTr("Drop one folder, or one picture.")
            root.statusError = true
        }
    }
    StudioDesk { id: deskState; studio: root }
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
