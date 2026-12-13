pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root
    property var items: []
    property string status: ""
    property bool opened: false
    property var anchorModule: null
    property var _modules: []
    property bool feedMode: false
    property bool _encoding: false
    property var _enc: null
    readonly property bool busy: worker.running === true || _encoding   // running is undefined while a reload tears the Process down
    property bool _feeding: false
    property string _payload: ""
    property string _signature: ""
    property real grabClosedAt: 0
    readonly property var imageTypes: ["image/png", "image/jpeg", "image/webp", "image/gif"]
    signal gulp()

    function run(action, value, feeding) {
        if (worker.running || _encoding) return
        _feeding = !!feeding
        if (_feeding) feedTimeout.stop()
        status = ""
        _payload = action === "add" ? value : ""
        worker.stdinEnabled = action === "add"
        worker.command = [Quickshell.shellDir + "/tools/stash-box.py", action].concat(action === "remove" ? [value] : [])
        worker.running = true
    }

    function imageType(event) {
        return imageTypes.find(type => event.formats.indexOf(type) !== -1)
    }

    function accepts(event) {
        return !busy && (event.hasUrls || event.hasText || !!imageType(event))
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
        const type = e.type, feeding = e.feeding
        root._enc = null
        root._encoding = false
        encodeTimer.stop()
        root.run("add", JSON.stringify([{ kind: type, value: value }]), feeding)
    }

    function addUrls(urls, feeding) {
        run("add", JSON.stringify(Array.from(urls, value => ({ kind: "url", value: String(value) }))), feeding)
    }

    function drop(event, feeding) {
        if (!accepts(event)) return
        if (event.hasUrls) addUrls(event.urls, feeding)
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
            _enc = { bytes: bytes, type: type, feeding: !!feeding, offset: 0, chunks: [] }
            _encoding = true
            encodeTimer.restart()
        } else {
            const text = event.text
            const kind = /^(https?:\/\/|mailto:)\S+$/i.test(text.trim()) ? "url" : "text"
            run("add", JSON.stringify([{ kind, value: kind === "url" ? text.trim() : text }]), feeding)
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

    function toggle(module, screenName) {
        if (module && !opened && anchorModule === module && Date.now() - grabClosedAt < 400) return
        const available = _modules.filter(item => item?.visible && item.bar?.screen)
        const target = module ?? available.find(item => item.bar.screen.name === screenName) ?? available[0] ?? null
        feedMode = false
        const closing = opened && anchorModule === target
        anchorModule = target
        opened = !closing
        if (!closing && !busy) run("list")
    }

    function feedCham() {
        opened = false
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

    Component.onCompleted: run("list")

    Timer {
        id: feedTimeout
        interval: 20000
        onTriggered: root.feedMode = false
    }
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
            if (code !== 0) {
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
                    root.items = result.items
                }
                root.status = result.errors.length ? result.errors.join("\n") : ""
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
