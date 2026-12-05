pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "wallpaper/StudioJob.js" as SJ

// WallpaperStudioService — orchestrates folder triage, drag-and-drop staging, 4x upscaling, panels, gallery-dl, and indexing.

Singleton {
    id: root
    readonly property string home: Quickshell.env("HOME")
    readonly property string toolDir: Quickshell.shellDir + "/tools"
    readonly property string wallDir: home + "/Pictures/Wallpapers"
    readonly property string incomingDir: home + "/Pictures/incoming"
    property string folder: home + "/Pictures"
    property string filterMode: "all"        // all | dropped | pass | upscalable | portrait | small
    property string selectedPath: ""
    property var droppedFiles: []
    property var panelQueue: []
    property string panelMode: "shards"      // strips | shards | slice
    property int panelGap: 12
    property int panelAngle: 10
    property bool panelBorder: true
    property string panelPreviewPath: ""
    property int panelPreviewRev: 0
    property bool panelPreviewRunning: false
    property string upscaleModel: "realesrgan-x4plus"
    property int upscaleScale: 4
    property bool checkCopy: false
    property bool checkPortraitOk: false
    property bool outToWallpapers: true
    property string minOverride: ""          // "" = auto monitor, else "1920x1080" | "2560x1440" | "3840x2160"
    property string galleryUrl: ""
    property var files: []; property int passedCount: 0
    property bool scanning: false
    property bool busy: false
    property string busyAction: ""; property real progress: 0
    property string statusLine: "Ready — choose a folder, browse files, or drag & drop images here."; property bool statusError: false
    property string lastOutput: ""; property int outputRev: 0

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
            "--border", panelBorder ? "#1e2430" : "none"].concat(panelQueue)
        previewProc.running = true
    }

    readonly property var combinedFiles: {
        const seen = {}
        const out = []
        for (let i = 0; i < droppedFiles.length; i++) {
            const d = droppedFiles[i]; seen[d.path] = true; out.push(Object.assign({}, d, { dropped: true }))
        }
        for (let i = 0; i < files.length; i++) {
            if (!seen[files[i].path]) out.push(files[i])
        }
        return out
    }
    readonly property var selectedEntry: {
        const list = combinedFiles
        for (let i = 0; i < list.length; i++) if (list[i].path === selectedPath) return list[i]
        return null
    }
    readonly property var filteredFiles: {
        if (filterMode === "dropped") return droppedFiles.map(d => Object.assign({}, d, { dropped: true }))
        if (filterMode === "all") return combinedFiles
        return combinedFiles.filter(f => f.status === filterMode)
    }

    function openWith(folderPath, pickedPath) {
        if (folderPath && folderPath.length > 0) folder = folderPath
        if (pickedPath && pickedPath.length > 0) selectedPath = pickedPath
        if (Ui.wallStudioOpen) scan(); else Ui.wallStudioOpen = true
    }

    function setFolder(path) {
        const p = SJ.decodeUrlPath(path, home)
        if (!p || p === folder) { scan(); return }
        folder = p; selectedPath = ""; panelQueue = []
        scan()
    }
    function clearDrops() { droppedFiles = []; if (filterMode === "dropped") filterMode = "all" }
    function scan() {
        if (scanProc.running) { scanProc.pending = true; return }
        scanning = true
        scanProc.pending = false
        scanProc.command = ["python3", toolDir + "/wall-prep-scan.py", folder, String(minW), String(minH)]
        scanProc.running = true
    }

    function acceptsDrop(event) { return event.hasUrls || event.hasText }
    function handleDrop(event) {
        const urls = event.hasUrls ? Array.from(event.urls, u => String(u)) : []
        const paths = urls.map(u => SJ.decodeUrlPath(u, home)).filter(Boolean)
        if (paths.length) { inspectDropped(paths); return }
        const text = event.hasText ? String(event.text || "").trim() : ""
        const web = urls.find(u => /^https?:\/\/\S+$/i.test(u)) || (/^https?:\/\/\S+$/i.test(text) ? text : "")
        if (web) {
            galleryUrl = web
            statusLine = "URL ready for gallery-dl in " + folder
            statusError = false
            return
        }
        const lines = text.split(/\r?\n/).map(p => SJ.decodeUrlPath(p, home)).filter(p => p.startsWith("/"))
        if (lines.length) inspectDropped(lines)
        else { statusLine = "Drop a local image, a folder, or a web link."; statusError = true }
    }

    function inspectDropped(paths) {
        if (dropScanProc.running) {
            dropScanProc.pending = (dropScanProc.pending || []).concat(paths)
            return
        }
        dropScanProc.pending = null
        dropScanProc.command = ["python3", toolDir + "/wall-prep-scan.py", "--paths", String(minW), String(minH)].concat(paths)
        dropScanProc.running = true
    }
    function queueIndex(path) { return panelQueue.indexOf(path) }
    function toggleQueue(path) {
        if (!path) return
        const i = panelQueue.indexOf(path)
        const next = panelQueue.slice()
        if (i >= 0) next.splice(i, 1); else if (next.length < 6) next.push(path)
        panelQueue = next
    }
    function clearQueue() { panelQueue = [] }
    function targetOutDir() { return outToWallpapers ? wallDir : (folder + "/passed") }
    function runCheck(dryRun, withUpscale) {
        if (busy) return
        busy = true; busyAction = "check"; progress = 0; statusError = false
        statusLine = (dryRun ? "Dry check " : withUpscale ? "Check + 4x upscale " : "Checking ") + folder + "…"
        const args = [toolDir + "/check-wallpapers.sh", folder, "--min", minW + "x" + minH, "--model", upscaleModel]
        if (dryRun) args.push("--dry-run"); else if (checkCopy) args.push("--copy")
        if (checkPortraitOk) args.push("--portrait-ok")
        if (withUpscale && !dryRun) args.push("--upscale")
        jobProc._pendingOutput = ""; jobProc.command = args; jobProc.running = true
    }
    function runUpscale(srcPath) {
        if (busy || !srcPath) return
        const base = srcPath.split("/").pop().replace(/\.[^.]+$/, "")
        const out = targetOutDir() + "/" + base + "-" + upscaleScale + "x.png"
        busy = true; busyAction = "upscale"; progress = 0; statusError = false; lastOutput = ""
        statusLine = "AI upscaling " + upscaleScale + "x (" + upscaleModel + ") → " + base + "-" + upscaleScale + "x.png…"
        jobProc._pendingOutput = out
        jobProc.command = [toolDir + "/upscale-wallpaper.sh", srcPath, out, upscaleModel, String(upscaleScale)]
        jobProc.running = true
    }
    function runMakePanels() {
        if (busy || panelQueue.length < 2) return
        const out = targetOutDir() + "/panel-" + panelMode + "-" + Math.floor(Date.now() / 1000) + ".jpg"
        busy = true; busyAction = "panels"; progress = 0.2; statusError = false; lastOutput = ""
        statusLine = "Composing " + panelMode + " (" + panelQueue.length + " images)…"
        jobProc._pendingOutput = out
        const args = [toolDir + "/make-panels.sh", panelMode, out, "--size", minW + "x" + minH, "--gap", String(panelGap),
                      "--angle", String(panelAngle), "--border", panelBorder ? "#1e2430" : "none"].concat(panelQueue)
        jobProc.command = args; jobProc.running = true
    }
    function importPassed() {
        if (busy || passedCount <= 0) return
        busy = true; busyAction = "import"; progress = 0.5; statusError = false
        statusLine = "Moving passed/ images → Wallpapers/…"
        jobProc._pendingOutput = ""
        jobProc.command = ["python3", "-c",
            "import os, shutil, sys; s, d = sys.argv[1], sys.argv[2]; os.makedirs(d, exist_ok=True); n=0\n"
            + "for f in sorted(os.listdir(s)):\n  p = os.path.join(s, f)\n"
            + "  if os.path.isfile(p) and not os.path.exists(os.path.join(d, f)): shutil.move(p, os.path.join(d, f)); n += 1\n"
            + "print(f'Imported {n} images to Wallpapers/')", folder + "/passed", wallDir]
        jobProc.running = true
    }
    function runGalleryDl(url) {
        const u = String(url || galleryUrl).trim()
        if (busy || !u) return
        busy = true; busyAction = "gallery"; progress = 0.2; statusError = false; jobProc._pendingOutput = ""
        statusLine = "gallery-dl → " + folder + "…"
        jobProc.command = ["gallery-dl", "-d", folder, u]; jobProc.running = true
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
        jobProc._pendingOutput = ""
        root.busy = false; root.busyAction = ""; root.progress = result.progress; root.statusError = result.statusError
        if (result.failedToStart) { root.lastOutput = ""; root.statusLine = result.statusLine; return }
        if (result.output) { root.lastOutput = result.output; root.outputRev++; WallpaperService.scan(true) }
        else if (result.rescan) WallpaperService.scan(true)
        root.scan()
    }
    function applyMatugen(srcPath) {
        if (!srcPath) return
        WallpaperService.apply(srcPath)
        statusLine = "Applied wallpaper + matugen palette: " + srcPath.split("/").pop()
    }
    function pickFolder() { if (!pickProc.running) { pickProc._mode = "dir"; pickProc.command = [toolDir + "/pick-image.sh", "dir", folder]; pickProc.running = true } }
    function pickFiles() { if (!pickProc.running) { pickProc._mode = "files"; pickProc.command = [toolDir + "/pick-image.sh", "multi", folder]; pickProc.running = true } }
    Process {
        id: scanProc
        property bool pending: false
        property string buf: ""
        stdout: SplitParser { splitMarker: ""; onRead: d => scanProc.buf += d }
        onStarted: buf = ""
        onExited: code => {
            const raw = scanProc.buf.trim()
            scanProc.buf = ""
            if (scanProc.pending) { Qt.callLater(root.scan); return }
            root.scanning = false
            if (code !== 0 || !raw) { root.statusLine = "Scan failed"; root.statusError = true; return }
            try {
                const parsed = JSON.parse(raw)
                root.files = parsed.files || []; root.passedCount = parsed.passedCount || 0
                if (parsed.error) { root.statusLine = parsed.error; root.statusError = true; return }
                if (!root.selectedPath && root.combinedFiles.length > 0) root.selectedPath = root.combinedFiles[0].path
                if (!root.busy) root.statusLine = root.files.length + " images in " + root.folder + (root.passedCount > 0 ? " (" + root.passedCount + " in passed/)" : "")
                root.statusError = false
            } catch (e) { root.statusLine = "Scan parse error"; root.statusError = true }
        }
    }
    Process {
        id: dropScanProc
        property var pending: null
        property string buf: ""
        stdout: SplitParser { splitMarker: ""; onRead: d => dropScanProc.buf += d }
        onStarted: buf = ""
        onExited: code => {
            const raw = dropScanProc.buf.trim(); dropScanProc.buf = ""
            const pending = dropScanProc.pending
            dropScanProc.pending = null
            if (pending) Qt.callLater(() => root.inspectDropped(pending))
            if (code !== 0 || !raw) {
                root.statusLine = "Could not read the dropped items."; root.statusError = true
                return
            }
            try {
                const res = JSON.parse(raw)
                if (res.isDir && res.dir) { root.setFolder(res.dir); return }
                const added = res.files || []
                if (!added.length) { root.statusLine = "Dropped items had no supported images."; root.statusError = true; return }
                const seen = {}; const next = root.droppedFiles.slice()
                for (let i = 0; i < next.length; i++) seen[next[i].path] = true
                for (let i = 0; i < added.length; i++) if (!seen[added[i].path]) { next.push(added[i]); seen[added[i].path] = true }
                root.droppedFiles = next
                root.selectedPath = added[0].path
                if (added.length >= 2) {
                    const q = root.panelQueue.slice()
                    for (let i = 0; i < added.length && q.length < 6; i++) if (q.indexOf(added[i].path) < 0) q.push(added[i].path)
                    root.panelQueue = q
                }
                root.statusLine = "Loaded " + added.length + " image(s) (" + root.panelQueue.length + " queued for panels)"
                root.statusError = false
            } catch (e) {}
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
        property string _pendingOutput: ""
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
        property string _mode: "dir"
        property string buf: ""
        stdout: SplitParser { splitMarker: ""; onRead: d => pickProc.buf += d }
        onStarted: buf = ""
        onExited: code => {
            const raw = pickProc.buf.trim(); pickProc.buf = ""
            if (code !== 0 || !raw) return
            if (pickProc._mode === "dir") root.setFolder(raw)
            else root.inspectDropped(raw.split(/\r?\n/).filter(Boolean))
        }
    }
}
