pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// WallhavenService — browses Wallhaven v1 feeds, persists settings/API key outside the repo
// (~/.local/state/chameleon/wallhaven.json, mode 0600), and downloads images into ~/Pictures/Wallpapers.
Singleton {
    id: root
    readonly property string script: Quickshell.shellDir + "/tools/wallhaven.py"

    property bool active: false
    property var items: []
    property bool loading: false
    property string downloadingId: ""
    property string error: ""
    property bool hasApiKey: false
    property bool keyPanelOpen: false
    property string sorting: "toplist"
    property string purity: "100"
    property string query: ""
    property int page: 1
    property int lastPage: 1
    property int total: 0
    readonly property bool hasMore: page < lastPage
    readonly property bool sfw: purity.charAt(0) === "1"
    readonly property bool sketchy: purity.charAt(1) === "1"
    readonly property bool nsfw: purity.charAt(2) === "1"

    property bool _enableNsfwOnSave: false
    property string _pendingKey: ""
    property var _pendingDownloadItem: null

    function _applyMeta(meta) {
        if (!meta || !meta.ok) return
        hasApiKey = Boolean(meta.hasApiKey)
        if (meta.sorting) sorting = meta.sorting
        if (meta.purity) purity = meta.purity
        if (meta.query !== undefined) query = String(meta.query)
    }

    function activate() {
        active = true
        if (items.length === 0 && !loading) fetch(true)
    }

    function fetch(reset) {
        if (searchProc.running) searchProc.running = false
        const nextPage = reset ? 1 : (page + 1)
        loading = true
        error = ""
        searchProc.command = ["python3", script, "search", String(nextPage)]
        searchProc.running = true
    }

    function loadMore() {
        if (!loading && hasMore) fetch(false)
    }

    function _saveConfig(patch, refetch) {
        if (cfgProc.running) cfgProc.running = false
        cfgProc._refetch = refetch !== false
        cfgProc.command = ["python3", script, "save-config", JSON.stringify(patch)]
        cfgProc.running = true
    }

    function setSorting(s) {
        if (sorting === s && items.length > 0) return
        sorting = s
        _saveConfig({ sorting: s }, true)
    }

    function setQuery(q) {
        const clean = String(q || "").trim()
        query = clean
        _saveConfig({ query: clean }, true)
    }

    function togglePurity(index) {
        if (index === 2 && !nsfw && !hasApiKey) {
            _enableNsfwOnSave = true
            keyPanelOpen = true
            error = "API key required for NSFW"
            return
        }
        const chars = [sfw ? "1" : "0", sketchy ? "1" : "0", nsfw ? "1" : "0"]
        chars[index] = chars[index] === "1" ? "0" : "1"
        let next = chars.join("")
        if (next === "000") next = index === 0 ? "100" : chars[0] === "1" ? "100" : "1" + next.slice(1)
        purity = next
        _saveConfig({ purity: next }, true)
    }

    function saveApiKey(raw) {
        const clean = String(raw || "").trim()
        if (!clean) { error = "Paste your Wallhaven API key first"; return }
        _pendingKey = clean
        error = ""
        if (keyProc.running) keyProc.running = false
        keyProc.stdinEnabled = true
        keyProc.command = ["python3", script, "save-key"]
        keyProc.running = true
    }

    function clearApiKey() {
        _pendingKey = ""
        _enableNsfwOnSave = false
        error = ""
        if (keyProc.running) keyProc.running = false
        keyProc.stdinEnabled = true
        keyProc.command = ["python3", script, "save-key"]
        keyProc.running = true
    }

    function applyItem(item) {
        if (!item) return
        if (item.localPath) { WallpaperService.apply(item.localPath); return }
        if (dlProc.running) return
        downloadingId = item.id || ""
        _pendingDownloadItem = item
        error = ""
        dlProc.command = ["python3", script, "download", String(item.id || ""), String(item.path || "")]
        dlProc.running = true
    }

    Process {
        id: loadProc
        running: true
        command: ["python3", root.script, "load"]
        stdout: StdioCollector {
            onStreamFinished: { try { root._applyMeta(JSON.parse(text)) } catch (e) {} }
        }
    }

    Process {
        id: cfgProc
        property bool _refetch: true
        stdout: StdioCollector {
            onStreamFinished: {
                try { root._applyMeta(JSON.parse(text)) } catch (e) {}
                if (cfgProc._refetch && root.active) root.fetch(true)
            }
        }
    }

    Process {
        id: keyProc
        onStarted: write(root._pendingKey + "\n")
        stdout: StdioCollector {
            onStreamFinished: {
                root._pendingKey = ""
                try {
                    const res = JSON.parse(text)
                    root._applyMeta(res)
                    if (res.hasApiKey) {
                        root.keyPanelOpen = false
                        if (root._enableNsfwOnSave) {
                            root._enableNsfwOnSave = false
                            const next = root.purity.slice(0, 2) + "1"
                            root.purity = next
                            root._saveConfig({ purity: next }, true)
                            return
                        }
                    }
                    if (root.active) root.fetch(true)
                } catch (e) { root.error = "Could not save API key" }
            }
        }
    }

    Process {
        id: searchProc
        stdout: StdioCollector {
            onStreamFinished: {
                root.loading = false
                try {
                    const res = JSON.parse(text)
                    if (!res.ok) {
                        root.error = res.error || "Wallhaven search failed"
                        if (res.needsKey || res.authError) root.keyPanelOpen = true
                        return
                    }
                    root.page = Number(res.page) || 1
                    root.lastPage = Number(res.lastPage) || root.page
                    root.total = Number(res.total) || 0
                    const incoming = Array.isArray(res.items) ? res.items : []
                    if (root.page <= 1) {
                        root.items = incoming
                    } else {
                        const seen = {}
                        const merged = root.items.slice()
                        for (const existing of merged) seen[existing.id] = true
                        for (const row of incoming) if (!seen[row.id]) merged.push(row)
                        root.items = merged
                    }
                } catch (e) { root.error = "Invalid Wallhaven response" }
            }
        }
    }

    Process {
        id: dlProc
        stdout: StdioCollector {
            onStreamFinished: {
                const srcItem = root._pendingDownloadItem
                root._pendingDownloadItem = null
                root.downloadingId = ""
                try {
                    const res = JSON.parse(text)
                    if (!res.ok || !res.path) { root.error = res.error || "Download failed"; return }
                    if (srcItem) {
                        root.items = root.items.map(it => it.id === srcItem.id ? Object.assign({}, it, { localPath: res.path }) : it)
                    }
                    WallpaperService.apply(res.path)
                    WallpaperService.scan(true)
                } catch (e) { root.error = "Download failed" }
            }
        }
    }
}
