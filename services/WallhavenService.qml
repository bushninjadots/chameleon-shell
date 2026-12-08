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
    property var _configJobs: []
    property var _searchRequest: null
    property var _pendingDownloadItem: null
    property var _pendingApplyOpts: null
    property int _searchSeq: 0

    signal itemApplied(string path, string title)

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
        _searchRequest = { seq: ++_searchSeq, page: reset ? 1 : page + 1 }
        loading = true
        error = ""
        _startSearch()
    }

    function _startSearch() {
        if (searchProc.job || cfgProc.job || _configJobs.length || !_searchRequest) return
        searchProc.job = _searchRequest
        _searchRequest = null
        searchProc.command = ["python3", script, "search", String(searchProc.job.page)]
        searchProc.running = true
    }

    function loadMore() {
        if (!loading && hasMore) fetch(false)
    }

    function _enqueueConfig(job) {
        _searchSeq++
        _searchRequest = null
        loading = active && job.refetch
        error = ""
        _configJobs = _configJobs.concat([job])
        _pumpConfig()
    }

    function _pumpConfig() {
        if (cfgProc.job || !_configJobs.length) return
        cfgProc.job = _configJobs[0]
        _configJobs = _configJobs.slice(1)
        const job = cfgProc.job
        cfgProc.stdinEnabled = job.kind === "key"
        cfgProc.command = job.kind === "key" ? ["python3", script, "save-key"]
            : ["python3", script, "save-config", JSON.stringify(job.patch)]
        cfgProc.running = true
    }

    function _saveConfig(patch, refetch) {
        _enqueueConfig({ kind: "patch", patch: patch, refetch: refetch !== false })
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
        error = ""
        _enqueueConfig({ kind: "key", key: clean, refetch: true })
    }

    function clearApiKey() {
        _enableNsfwOnSave = false
        error = ""
        _enqueueConfig({ kind: "key", key: "", refetch: true })
    }

    function applyItem(item, opts) {
        if (!item) return
        if (item.localPath) {
            WallpaperService.apply(item.localPath, opts)
            root.itemApplied(item.localPath, String(item.id || "Wallhaven"))
            return
        }
        if (dlProc.running) return
        downloadingId = item.id || ""
        _pendingDownloadItem = item
        _pendingApplyOpts = opts || null
        error = ""
        dlProc.command = ["python3", script, "download", String(item.id || ""), String(item.path || "")]
        dlProc.running = true
    }

    Process {
        id: loadProc
        running: true
        command: ["python3", root.script, "load"]
        stdout: StdioCollector {
            onStreamFinished: { if (!root._searchSeq) try { root._applyMeta(JSON.parse(text)) } catch (e) {} }
        }
    }

    Process {
        id: cfgProc
        property var job: null
        stdout: StdioCollector { id: cfgOutput }
        onStarted: if (job.kind === "key") write(job.key + "\n")
        onExited: code => {
            const finished = job
            try {
                const res = JSON.parse(cfgOutput.text)
                if (code !== 0 || !res.ok) throw new Error(res.error || "Could not save Wallhaven settings")
                root.error = ""
                root.hasApiKey = Boolean(res.hasApiKey)
                if (!root._configJobs.length) root._applyMeta(res)
                if (finished.kind === "key" && res.hasApiKey) {
                    root.keyPanelOpen = false
                    if (root._enableNsfwOnSave) {
                        root._enableNsfwOnSave = false
                        root.purity = root.purity.slice(0, 2) + "1"
                        root._saveConfig({ purity: root.purity }, true)
                    }
                }
            } catch (e) {
                root.error = String(e.message || e)
                root.loading = false
            } finally {
                job = null
                if (root._configJobs.length) Qt.callLater(root._pumpConfig)
                else if (finished.refetch && root.active && !root.error) root.fetch(true)
                else { root.loading = false; root._startSearch() }
            }
        }
    }

    Process {
        id: searchProc
        property var job: null
        stdout: StdioCollector { id: searchOutput }
        onExited: code => {
            try {
                if (!job || job.seq !== root._searchSeq) return
                root.loading = false
                try {
                    const res = JSON.parse(searchOutput.text)
                    if (code !== 0 || !res.ok) {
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
            } finally {
                job = null
                Qt.callLater(root._startSearch)
            }
        }
    }

    Process {
        id: dlProc
        stdout: StdioCollector {
            onStreamFinished: {
                const srcItem = root._pendingDownloadItem
                const applyOpts = root._pendingApplyOpts
                root._pendingDownloadItem = null
                root._pendingApplyOpts = null
                root.downloadingId = ""
                try {
                    const res = JSON.parse(text)
                    if (!res.ok || !res.path) { root.error = res.error || "Download failed"; return }
                    if (srcItem) {
                        root.items = root.items.map(it => it.id === srcItem.id ? Object.assign({}, it, { localPath: res.path }) : it)
                    }
                    WallpaperService.apply(res.path, applyOpts)
                    WallpaperService.scan(true)
                    root.itemApplied(res.path, srcItem ? String(srcItem.id || "Wallhaven") : "Wallhaven")
                } catch (e) { root.error = "Download failed" }
            }
        }
    }
}
