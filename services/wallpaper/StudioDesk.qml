import QtQuick
import Quickshell
import Quickshell.Io
import Qt.labs.folderlistmodel

// StudioDesk — what the Studio keeps between visits (folder, sorting, sizes), which original a result was made from, and
// the picture edits. It also watches the open folder, so new pictures appear by themselves, and makes their thumbnails.
Scope {
    id: root
    required property var studio
    property string fitMode: "Fit"
    property var origins: ({})               // result path → the picture it was upscaled from
    property var result: null                // the scan's entry of the last result, which may lie outside the open folder
    property bool compareNext: false         // the viewer opens on before and after
    property bool loaded: false

    function remember(result, source) { const next = Object.assign({}, origins); next[result] = source; origins = next }
    // turn (0 90 180 270), flip and crop ([x, y, w, h] as fractions, or null) go into a new file beside the other results
    function saveEdit(path, turn, flip, crop) {
        const ext = (path.match(/\.(jpe?g|png|webp)$/i) || ["", "png"])[1].toLowerCase()
        const out = studio.outputFor(path, crop ? "crop" : "turned", ext)
        const args = [studio.toolDir + "/image-edit.sh", path, out]
        if (turn) args.push("--turn", String(turn))
        if (flip) args.push("--flip")
        if (crop) args.push("--crop", crop.map(v => Math.max(0, Math.min(1, v)).toFixed(6)).join(","))
        studio.startJob("edit", qsTr("Saving %1…").arg(out.split("/").pop()), out, args)
    }

    Connections {
        target: root.studio
        function onOutputRevChanged() {
            measure.running = false
            measure.command = ["python3", root.studio.toolDir + "/wall-prep-scan.py", "--paths", String(root.studio.minW), String(root.studio.minH), root.studio.lastOutput]
            measure.running = true
        }
    }
    Process {
        id: measure
        stdout: StdioCollector { onStreamFinished: { try { root.result = JSON.parse(text).files[0] || null } catch (e) {} } }
    }

    // ── kept between visits ──
    readonly property string kept: JSON.stringify({ folder: studio.folder, outputDir: studio.outputDir, sort: studio.sortMode, thumbnail: studio.thumbnailWidth, fit: fitMode, collage: studio.collage.settings }, null, 2)
    onKeptChanged: if (loaded && !studio.viewingOnly) save.restart()     // a file opened from elsewhere does not move the Studio there
    Timer { id: save; interval: 400; onTriggered: file.setText(root.kept + "\n") }
    FileView {
        id: file
        path: Quickshell.env("HOME") + "/.local/state/chameleon/studio.json"
        atomicWrites: true
        blockLoading: true
        printErrors: false
        onLoaded: {
            try {
                const j = JSON.parse(text()), dir = v => typeof v === "string" && v.startsWith("/")
                if (dir(j.outputDir)) root.studio.outputDir = j.outputDir
                if (["name", "newest", "largest", "smallest"].includes(j.sort)) root.studio.sortMode = j.sort
                if (j.thumbnail >= 120 && j.thumbnail <= 320) root.studio.thumbnailWidth = Math.round(j.thumbnail)
                if (["Fit", "Fill", "Backdrop"].includes(j.fit)) root.fitMode = j.fit
                root.studio.collage.restore(j.collage)
                if (dir(j.folder) && !root.studio.pickedPath) root.studio.folder = j.folder
            } catch (e) {}
            root.loaded = true
        }
        onLoadFailed: root.loaded = true
    }

    // ── the open folder ──
    FolderListModel {
        id: watcher
        folder: root.studio.watching ? root.studio.imageUrl(root.studio.folder) : ""
        showDirs: true
        onCountChanged: changed.restart()
    }
    Timer { id: changed; interval: 900; onTriggered: if (root.studio.watching) root.studio.scan(true) }
    property string thumbed: ""
    Connections {
        target: root.studio
        function onFilesChanged() {
            const missing = root.studio.files.filter(f => !f.thumb && !f.pending && f.size > 200000 && /\.(jpe?g|png|webp)$/i.test(f.name)).length
            const key = root.studio.folder + "\n" + root.studio.files.length
            if (!missing || thumbs.running || root.thumbed === key) return
            root.thumbed = key
            thumbs.command = [root.studio.toolDir + "/wall-thumbs.sh", "--flat", root.studio.folder]
            thumbs.running = true
        }
    }
    Process { id: thumbs; onExited: if (root.studio.watching) root.studio.scan(true) }
}
