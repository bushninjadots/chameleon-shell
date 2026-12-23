pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// StashService — the Stash: files, links and notes kept by tools/stash-box.py. One worker; what is asked for while it runs
// waits in `_queue`. What a drop looks like on screen is modules/stash/StashInk's part: it listens to the signals here, and
// `arriving` names the entries whose ink is still on its way, so their tiles stay empty until landed().
// An `origin` says where something came from: { screen, rect } or { screen, x, y }, in that screen's coordinates.
Singleton {
    id: root
    property var items: []                  // newest first, without what was just removed
    property var _all: []                   // as stored
    property var _gone: ({})                // removed ids: still stored until the undo runs out
    property var lastRemoved: null          // what undo() brings back
    property var arriving: ({})
    property var drawer: null               // the open StashDrawer
    property bool draggingOut: false        // an entry is being dragged: the Stash does not take it back in
    property string status: ""
    property bool opened: false
    property var anchorModule: null
    property var _modules: []
    property bool feedMode: false
    property bool _encoding: false
    property var _enc: null
    readonly property bool busy: worker.running === true || _encoding   // running is undefined while a reload tears the Process down
    readonly property bool saving: busy && (_encoding || _job.action === "add" || _job.action === "paste")
    property var _queue: []
    property var _job: ({ action: "" })
    readonly property bool _feeding: _job.feeding === true
    property string _payload: ""
    property string _signature: ""
    readonly property var imageTypes: ["image/png", "image/jpeg", "image/webp", "image/gif"]
    onStatusChanged: if (root.status) statusTimer.restart()
    signal gulp()
    signal arrived(var ids, var origin)
    signal refused(var entry, var origin)
    signal closing()                        // the drawer is still there
    signal removing(var item)
    signal restored(var item)
    signal draggedOut(var item, bool accepted)

    function run(action, value, feeding, origin) {
        const job = { action: action, value: value, feeding: !!feeding, origin: origin || null }
        if (!worker.running) _start(job)
        else if (action !== "list") _queue = _queue.concat([job])
    }
    function _next() {
        if (worker.running || !_queue.length) return
        const job = _queue[0]
        _queue = _queue.slice(1)
        _start(job)
    }
    function _start(job) {
        const action = job.action, value = job.value
        _job = job
        if (_feeding) feedTimeout.stop()
        if (action !== "list") status = ""
        _payload = action === "add" ? value : ""
        worker.stdinEnabled = action === "add"
        worker.command = [Quickshell.shellDir + "/tools/stash-box.py", action].concat(action === "remove" ? [value] : [])
        worker.running = true
    }

    function imageType(event) {
        return imageTypes.find(type => event.formats.indexOf(type) !== -1)
    }

    function accepts(event) {
        return !_encoding && !draggingOut && (event.hasUrls || event.hasText || !!imageType(event))
    }

    // Base64 in ~48 KB slices across event-loop turns: a 20 MB drop no longer runs the whole loop
    // synchronously on the GUI thread. Every non-final slice is a multiple of 3 bytes, so padding
    // only happens at the true end.
    function _encodeStep() {
        const e = root._enc
        if (!e) { encodeTimer.stop(); return }
        const alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
        const start = e.offset
        const end = Math.min(e.bytes.length, start + 49152)
        let chunk = ""
        for (let i = start; i < end; i += 3) {
            const a = e.bytes[i], b = e.bytes[i + 1] || 0, c = e.bytes[i + 2] || 0
            chunk += alphabet[a >> 2] + alphabet[((a & 3) << 4) | (b >> 4)]
                + (i + 1 < e.bytes.length ? alphabet[((b & 15) << 2) | (c >> 6)] : "=")
                + (i + 2 < e.bytes.length ? alphabet[c & 63] : "=")
        }
        e.chunks.push(chunk)
        e.offset = end
        if (end < e.bytes.length) return
        const value = e.chunks.join("")
        const type = e.type, feeding = e.feeding, origin = e.origin
        root._enc = null
        root._encoding = false
        encodeTimer.stop()
        root.run("add", JSON.stringify([{ kind: type, value: value }]), feeding, origin)
    }

    function addUrls(urls, feeding, origin) {
        run("add", JSON.stringify(Array.from(urls, value => ({ kind: "url", value: String(value) }))), feeding, origin)
    }

    function drop(event, feeding, origin) {
        if (!accepts(event)) return
        if (event.hasUrls) addUrls(event.urls, feeding, origin)
        else if (imageType(event)) {
            const type = imageType(event)
            const bytes = new Uint8Array(event.getDataAsArrayBuffer(type))
            if (!bytes.length || bytes.length > 20 * 1024 * 1024) {
                status = qsTr("Drop an image up to 20 MB, or add it as a file.")
                if (feeding) {
                    feedMode = false
                    opened = true
                }
                return
            }
            _enc = { bytes: bytes, type: type, feeding: !!feeding, origin: origin, offset: 0, chunks: [] }
            _encoding = true
            encodeTimer.restart()
        } else {
            const text = event.text
            const kind = /^(https?:\/\/|mailto:)\S+$/i.test(text.trim()) ? "url" : "text"
            run("add", JSON.stringify([{ kind, value: kind === "url" ? text.trim() : text }]), feeding, origin)
        }
        event.accept(Qt.CopyAction)
    }

    function registerModule(module) {
        _modules = _modules.concat([module])
    }

    function unregisterModule(module) {
        _modules = _modules.filter(item => item && item !== module)
        if (anchorModule === module) {
            anchorModule = null
            opened = false
        }
    }
    // the Stash's button on a screen: the one the drawer hangs from, else the first that shows
    function buttonOn(screenName) {
        const here = _modules.filter(item => item?.visible && item.bar?.screen?.name === screenName)
        return here.find(item => item === anchorModule) ?? here[0] ?? null
    }
    function show(module) {
        feedMode = false
        anchorModule = module
        opened = true
        run("list")
    }
    function close() {
        if (!opened) return
        closing()
        opened = false
    }

    function hold(ids) {
        const next = Object.assign({}, arriving)
        ids.forEach(id => { next[id] = true })
        arriving = next
    }
    function landed(id) {
        if (!arriving[id]) return
        const next = Object.assign({}, arriving)
        delete next[id]
        arriving = next
    }

    // removing hides the entry at once; the file goes when the undo has run out, or when the next one is removed
    function remove(item) {
        if (!item || _gone[item.id]) return
        _forget()
        removing(item)
        _gone = Object.assign({}, _gone, { [item.id]: true })
        lastRemoved = item
        _refresh()
        undoTimer.restart()
    }
    function undo() {
        const item = lastRemoved
        if (!item) return
        undoTimer.stop()
        lastRemoved = null
        _keep(item.id)
        restored(item)
    }
    function _forget() {
        undoTimer.stop()
        const item = lastRemoved
        lastRemoved = null
        if (item) run("remove", item.id)
    }
    function _keep(id) {
        const next = Object.assign({}, _gone)
        delete next[id]
        _gone = next
        _refresh()
    }
    function _refresh() { items = _all.filter(item => !_gone[item.id]) }

    function toggle(module, screenName) {
        const available = _modules.filter(item => item?.visible && item.bar?.screen)
        const target = module ?? available.find(item => item.bar.screen.name === screenName) ?? available[0] ?? null
        feedMode = false
        if (opened && anchorModule === target) close()
        else show(target)
    }

    function feedCham() {
        close()
        feedMode = true
        feedTimeout.restart()
    }

    function openItem(item) {
        if (item.kind === "text") copy(item)
        else Qt.openUrlExternally(item.value)
    }

    function copy(item) {
        if (item.kind === "file")
            Quickshell.execDetached(["wl-copy", "--type", "text/uri-list", "--", item.value])
        else
            Quickshell.execDetached(["wl-copy", "--", item.value])
    }

    // what a refused drop looked like: a folder, or a file by its name
    function _refusedFace(job) {
        let url = ""
        try { url = String(JSON.parse(job.value)[0].value) } catch (_) {}
        let name = url.replace(/\/+$/, "").replace(/^.*\//, "")
        try { name = decodeURIComponent(name) } catch (_) {}
        return { kind: / is a folder\./.test(root.status) ? "folder" : "file", name: name, value: url, mime: "" }
    }

    Component.onCompleted: run("list")

    Timer {
        id: feedTimeout
        interval: 20000
        onTriggered: root.feedMode = false
    }
    Timer { id: undoTimer; interval: 5500; onTriggered: root._forget() }
    Timer { id: statusTimer; interval: 9000; onTriggered: root.status = "" }
    Timer {
        id: encodeTimer
        interval: 1
        repeat: true
        onTriggered: root._encodeStep()
    }
    Timer {
        interval: 4000
        running: root.opened
        repeat: true
        onTriggered: if (!root.busy) root.run("list")
    }
    Process {
        id: worker
        stdout: StdioCollector { id: output }
        onStarted: if (stdinEnabled) {
            write(root._payload)
            root._payload = ""
            stdinEnabled = false
        }
        onExited: code => {
            Qt.callLater(root._next)
            const job = root._job
            if (code !== 0) {
                if (job.action === "remove") root._keep(job.value)
                root.status = qsTr("The stash operation failed.")
                if (root._feeding) {
                    root.feedMode = false
                    root.opened = true
                }
                return
            }
            try {
                const result = JSON.parse(output.text)
                const signature = JSON.stringify(result.items)
                if (signature !== root._signature) {
                    root._signature = signature
                    root._all = result.items
                    if (job.origin && result.saved.length) root.hold(result.saved.map(item => item.id))
                    root._refresh()
                }
                if (job.action === "remove") root._keep(job.value)
                if (result.errors.length) root.status = result.errors.join("\n")
                if (job.origin && result.saved.length) root.arrived(result.saved.map(item => item.id), job.origin)
                if (job.origin && result.errors.length && !result.saved.length) root.refused(root._refusedFace(job), job.origin)
                if (root._feeding && result.count > 0) root.gulp()
                else if (root._feeding && result.errors.length) {
                    root.feedMode = false
                    root.opened = true
                }
            } catch (_) {
                root.status = qsTr("The stash returned an invalid response.")
                if (root._feeding) {
                    root.feedMode = false
                    root.opened = true
                }
            }
        }
    }
}
