pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import qs.services

// LauncherSources — the launcher's data sources, split out of Launcher.qml (audit O-ARCH-1): app usage (frecency,
// state/launcher.json), the emoji table, cliphist history, and the debounced file-search and explicit translation helpers.
// Launcher.qml aliases these properties and forwards its old function names here.
Scope {
    id: src
    required property var launcher
    readonly property string toolDir: src.launcher.toolDir
    readonly property var fileQuery: src.launcher.fileQuery
    readonly property var transQuery: src.launcher.transQuery

    property var usage: ({})
    property var clipEntries: []               // [{ id, raw, text, isImage, imgMeta }]
    property var emojis: []                    // modules/launcher/emojis.json, loaded once
    property var fileRows: []
    property string _fileKey: ""
    property bool fileBusy: false
    property var transRows: []
    property string _transKey: ""
    property bool transBusy: false

    // ── Usage / frecency persistence (state/launcher.json) ──────────────────────────────────────────
    FileView {
        id: usageFile
        path: Quickshell.shellDir + "/state/launcher.json"
        atomicWrites: true
        printErrors: false
        onLoaded: {
            try {
                const parsed = JSON.parse(text())
                if (parsed && typeof parsed === "object") src.usage = parsed
            } catch (e) {}
        }
    }

    FileView {
        id: emojiFile
        path: Quickshell.shellDir + "/modules/launcher/emojis.json"
        printErrors: false
        onLoaded: {
            try {
                const parsed = JSON.parse(text())
                if (Array.isArray(parsed)) src.emojis = parsed
            } catch (e) {}
        }
    }

    function bumpUsage(appId) {
        if (!appId) return
        const next = ShellState.clone(src.usage || {})
        const prev = next[appId] || { count: 0, last: 0 }
        next[appId] = { count: (prev.count || 0) + 1, last: Date.now() }
        src.usage = next
        usageFile.setText(JSON.stringify(next, null, 2) + "\n")
    }

    function frecency(appId) {
        const e = (src.usage || {})[appId]
        if (!e) return 0
        const days = Math.max(0, (Date.now() - (e.last || 0)) / 86400000)
        return Math.log2(1 + (e.count || 0)) * 25 + (days < 1 ? 40 : days < 7 ? 20 : 0)
    }

    // ── Clipboard history via cliphist ──────────────────────────────────────────────────────────────
    function refreshClip() {
        if (!clipListProc.running) clipListProc.running = true
    }

    Process {
        id: clipListProc
        command: ["cliphist", "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.split("\n")
                const out = []
                for (let i = 0; i < lines.length && out.length < 150; i++) {
                    const raw = lines[i]
                    if (!raw) continue
                    const tab = raw.indexOf("\t")
                    if (tab <= 0) continue
                    const id = raw.slice(0, tab)
                    const preview = raw.slice(tab + 1)
                    const binMatch = preview.match(/^\[\[\s*binary data\s+(.*?)\s*\]\]$/i)
                    out.push({
                        id: id,
                        raw: raw,
                        text: binMatch ? ("IMAGE · " + binMatch[1]) : preview,
                        isImage: !!binMatch,
                        imgMeta: binMatch ? binMatch[1] : ""
                    })
                }
                src.clipEntries = out
            }
        }
    }

    // one at a time: starting the next deletion must not stop the one still working
    property var _deletes: []
    Process { id: clipDeleteProc; onExited: Qt.callLater(src._nextDelete) }
    function deleteRaw(raw) { src._deletes = src._deletes.concat([String(raw)]); _nextDelete() }
    function _nextDelete() {
        if (clipDeleteProc.running || !src._deletes.length) return
        clipDeleteProc.command = [src.toolDir + "/clip-action.sh", "delete", src._deletes[0]]
        src._deletes = src._deletes.slice(1)
        clipDeleteProc.running = true
    }

    function syncFiles() {
        const fq = src.fileQuery
        if (!Ui.launcherOpen || !fq) {
            fileTimer.stop()
            fileProc.running = false
            src._fileKey = ""
            src.fileBusy = false
            if (src.fileRows.length) src.fileRows = []
            return
        }
        const key = fq.mode + ":" + (fq.mode === "browse" ? fq.path : fq.term)
        if (key === src._fileKey && (src.fileBusy || src.fileRows.length > 0)) return
        src._fileKey = key
        src.fileBusy = true
        fileTimer.restart()
    }
    readonly property bool allowMyMemory: ShellState.layout.translationMyMemory === true
    function syncTrans() {
        src._transKey = ""
        transProc.running = false
        transProc.payload = ""
        src.transBusy = false
        if (src.transRows.length) src.transRows = []
    }
    function submitTranslation() {
        const tq = src.transQuery
        if (!Ui.launcherOpen || !tq || !tq.text || transProc.running || src.transBusy) return
        src._transKey = tq.from + ":" + tq.to + ":" + tq.text
        transProc.forKey = src._transKey
        transProc.srcLang = tq.from
        transProc.toLang = tq.to
        transProc.payload = tq.text
        transProc.command = ["python3", src.toolDir + "/launcher-translate.py", tq.from, tq.to].concat(src.allowMyMemory ? ["--allow-mymemory"] : [])
        transProc.stdinEnabled = true
        src.transRows = []
        src.transBusy = true
        transProc.running = true
    }
    onFileQueryChanged: syncFiles()
    onTransQueryChanged: syncTrans()

    Timer {
        id: fileTimer; interval: 60
        onTriggered: {
            const fq = src.fileQuery
            if (!Ui.launcherOpen || !fq) return
            fileProc.running = false
            fileProc.forKey = src._fileKey
            fileProc.command = ["python3", src.toolDir + "/launcher-files.py", fq.mode === "browse" ? "list" : "find", fq.mode === "browse" ? fq.path : fq.term]
            fileProc.running = true
        }
    }
    Process {
        id: fileProc
        property string forKey: ""
        stdout: StdioCollector {
            onStreamFinished: {
                if (fileProc.forKey !== src._fileKey) return
                src.fileBusy = false
                try { const p = JSON.parse(text); if (Array.isArray(p)) src.fileRows = p } catch (e) {}
            }
        }
        onExited: if (fileProc.forKey === src._fileKey) src.fileBusy = false
    }

    Process {
        id: transProc
        property string payload: ""
        onStarted: {
            if (src._transKey && forKey === src._transKey) write(payload)
            payload = ""
            stdinEnabled = false
        }
        property string forKey: ""
        property string srcLang: "auto"
        property string toLang: "en"
        stdout: StdioCollector {
            onStreamFinished: {
                if (!src._transKey || transProc.forKey !== src._transKey) return
                src.transBusy = false
                try {
                    const r = JSON.parse(text)
                    if (r && r.ok && r.translated) {
                        src.transRows = [{ smart: true, command: true, kind: "TRANS", name: r.translated, sub: (r.from || transProc.srcLang).toUpperCase() + " → " + transProc.toLang.toUpperCase() + qsTr(" · Enter to copy"), value: r.translated }]
                    } else {
                        src.transRows = [{ smart: true, command: true, kind: "SUBMIT", name: qsTr("Translation unavailable · Enter to retry"), sub: transProc.toLang.toUpperCase(), value: "" }]
                    }
                } catch (e) {}
            }
        }
        onExited: if (transProc.forKey === src._transKey) src.transBusy = false
    }
}
