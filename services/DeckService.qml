pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "deck/DeckRank.js" as Rank

// DeckService — data and actions behind the Command Deck (modules/deck/CommandDeck.qml).
// Items come from tools/deck-scan.py (keys from hyprctl binds, curated sets, scripts, aliases, IPC), rescanned
// each time the deck opens and never while it is closed. Usage (pins + run counts) lives in
// ~/.local/state/chameleon/deck.json. Commands run through tools/deck-run.sh as one argument, the same as
// typing them in fish; QML never builds a shell string.
Singleton {
    id: root

    readonly property string toolDir: Quickshell.shellDir + "/tools"
    property var items: []
    property bool scanning: false
    property var usage: ({ pins: [], use: {} })
    property string helpFor: ""          // item id whose help is loaded / loading
    property string helpText: ""
    property bool helpLoading: false
    property var pendingHelp: null       // the row asked for while a help lookup was still running

    readonly property var tabs: Rank.TABS
    function nowSec() { return Math.floor(Date.now() / 1000) }
    function rank(query, tab) { return Rank.rank(items, query, tab, usage, nowSec()) }
    function anchors(rows) { return Rank.anchors(rows) }
    function count(tab) { return items.reduce((n, it) => n + (it.tab === tab ? 1 : 0), 0) }
    function isPinned(id) { return (usage.pins || []).indexOf(id) >= 0 }

    function scan() {
        if (scanProc.running) return
        scanning = true
        scanProc.running = true
    }
    Process {
        id: scanProc
        command: ["python3", "-I", root.toolDir + "/deck-scan.py", Quickshell.shellDir]
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.items = JSON.parse(text) } catch (e) { console.warn("chameleon: deck scan unreadable") }
                root.scanning = false
            }
        }
        onExited: code => { if (code !== 0) root.scanning = false }
    }

    FileView {
        id: usageFile
        path: Quickshell.env("HOME") + "/.local/state/chameleon/deck.json"
        printErrors: false
        atomicWrites: true
        onLoaded: {
            try {
                const j = JSON.parse(text())
                root.usage = { pins: Array.isArray(j.pins) ? j.pins : [], use: j.use || {} }
            } catch (e) {}
        }
    }
    function saveUsage(u) {
        usage = u
        usageFile.setText(JSON.stringify(u) + "\n")
    }
    function togglePin(id) { if (id) saveUsage(Rank.togglePin(usage, id)) }

    // ENTER / SHIFT+ENTER. Returns "" when started, or a reason the deck shows instead (placeholders left, key row).
    function run(item, values, background) {
        if (!item) return "nothing selected"
        if (item.kind === "key") return "keys run from the keyboard; Alt+Y copies the combo"
        const call = Rank.invocation(item.run, values)
        if (call.missing.length) return qsTr("Fill in the required fields first (Right Arrow).")
        if (call.args.some(value => value.indexOf("\0") !== -1)) return qsTr("Command fields cannot contain a NUL character.")
        if (!item.installed) return item.name + " is not installed"
        const mode = Rank.runMode(item, background)
        Quickshell.execDetached([toolDir + "/deck-run.sh", mode, call.command].concat(call.args))
        saveUsage(Rank.bump(usage, item.id, nowSec()))
        return ""
    }

    function copy(item, values) {
        if (!item) return
        const text = item.kind === "key" ? (item.keys || [item.name]).join("  /  ") : Rank.fill(item.run, values)
        Quickshell.execDetached(["wl-copy", "--", text])
    }

    // tldr --raw is markdown: drop the "# title", unquote "> ", keep "- what it does:" as a sentence and show
    // `cmd {{arg}}` as "  $ cmd <arg>". Plain --help text passes through unchanged. 40 lines at most.
    function plainHelp(raw) {
        const out = []
        String(raw).trim().split("\n").forEach(line => {
            if (/^#\s/.test(line)) return
            let l = line.replace(/^>\s?/, "").replace(/^-\s+/, "")
            const cmd = /^\`(.*)\`$/.exec(l)
            if (cmd) l = "  $ " + cmd[1].replace(/\{\{(.*?)\}\}/g, "<$1>")
            else l = l.replace(/\`([^\`]*)\`/g, "$1")
            if (l.trim() || (out.length && out[out.length - 1].trim())) out.push(l)
        })
        return out.slice(0, 40).join("\n").trim()
    }

    // ? — help for the item's program (cached tldr page, else --help)
    function loadHelp(item) {
        if (!item || item.kind === "key" || item.kind === "ipc") return
        const bin = String(item.bin || (item.run || "").split(/\s+/)[0] || "")
        if (!/^[A-Za-z0-9._+-]+$/.test(bin)) { helpFor = item.id; helpText = "No help for this row."; return }
        if (helpProc.running) { pendingHelp = item; return }    // fast scrolling: run the latest one when this ends
        pendingHelp = null
        helpFor = item.id
        helpText = ""
        helpLoading = true
        helpProc.command = [toolDir + "/deck-help.sh", bin]
        helpProc.running = true
    }
    Process {
        id: helpProc
        stdout: StdioCollector {
            onStreamFinished: {
                root.helpText = root.plainHelp(text)
                root.helpLoading = false
            }
        }
        onExited: code => {
            root.helpLoading = false
            if (root.pendingHelp) { const p = root.pendingHelp; root.pendingHelp = null; Qt.callLater(() => root.loadHelp(p)) }
        }
    }
}
