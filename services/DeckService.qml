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
    property var scanned: []
    property string scanText: ""         // what deck-scan.py said the last time
    readonly property var items: DeckChains.items.concat(scanned, DeckRuns.items)     // your chains first
    property bool rescan: false
    readonly property var ownKeys: {        // deck row id to the keys it was given ("SUPER+J")
        const map = {}
        for (const it of scanned) if (it.own) map[it.own] = it.keys[0]
        return map
    }
    property bool scanning: false
    property var usage: ({ pins: [], use: {} })
    property string helpFor: ""          // item id whose help is loaded / loading
    property string helpText: ""
    property bool helpLoading: false
    property var pendingHelp: null       // the row asked for while a help lookup was still running
    // Shift+Enter: one background run at a time, its output streamed into the inspector (deck-run.sh watch)
    property string runId: ""
    property string runName: ""
    property int runCode: -2             // -2 none yet, -1 running, else the exit code
    property bool runStopped: false
    property var runLines: []
    property bool keepOpen: false        // the last run() wants the deck to stay open (a watched background run)

    readonly property var tabs: Rank.TABS
    function nowSec() { return Math.floor(Date.now() / 1000) }
    function rank(query, tab) { return Rank.rank(items, query, tab, usage, nowSec()) }
    function anchors(rows) { return Rank.anchors(rows) }
    function count(tab) { return rank("", tab).length }
    function asideCount(tab) { return Rank.asideCount(items, tab) }      // the shell's own scripts: found by searching only
    function sectLabel(sect, searching) { return Rank.sectLabel(sect, searching) }
    function tag(item) { return Rank.tag(item) }
    function giveable(item) { return Rank.giveable(item) }
    function seesScreen(item) { return Rank.seesScreen(item) }
    function isPinned(id) { return (usage.pins || []).indexOf(id) >= 0 }

    function scan() {
        if (scanProc.running) { rescan = true; return }
        scanning = true
        scanProc.running = true
    }
    Process {
        id: scanProc
        command: ["python3", "-I", root.toolDir + "/deck-scan.py", Quickshell.shellDir]
        stdout: StdioCollector {
            onStreamFinished: {
                // the same answer as last time: keep the rows instead of reading and ranking them again while the deck opens
                if (text !== root.scanText) try { root.scanned = JSON.parse(text); root.scanText = text } catch (e) { console.warn("chameleon: deck scan unreadable") }
                root.scanning = false
            }
        }
        onExited: code => {
            if (code !== 0) root.scanning = false
            if (root.rescan) { root.rescan = false; Qt.callLater(root.scan) }
        }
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

    // ENTER / SHIFT+ENTER (background) / ALT+ENTER (background === "split": a split pane in the dropdown). Returns "" when started, or a reason the deck shows instead (placeholders left, key row).
    function run(item, values, background) {
        keepOpen = false
        if (!item) return qsTr("Nothing is selected.")
        if (item.kind === "make") { if (!DeckChains.draft) DeckChains.begin(null); keepOpen = true; return "" }
        if (item.source === "app") {     // the app in front: the deck closes and its keys are pressed for you
            if (!item.runnable) return qsTr("Press these yourself: they are pressed one after the other.")
            Quickshell.execDetached([toolDir + "/deck-press.sh", item.keys[0], item.window])
            return ""
        }
        if (item.kind === "key") {
            // Enter runs the bind by its description (tools/deck-bind.sh → chameleon_run_bind in hyprland.lua)
            if (!item.desc) return qsTr("This one only works from its keys, because it has no name in your Hyprland settings.")
            if (!item.runnable) return qsTr("This one only works from its keys, because it can't be undone.")
            if (item.own) {              // keys given to a deck row: run that row
                Quickshell.execDetached(item.argv)
                saveUsage(Rank.bump(usage, item.id, nowSec()))
                mention(item)
                return ""
            }
            Quickshell.execDetached([toolDir + "/deck-bind.sh", item.desc])
            saveUsage(Rank.bump(usage, item.id, nowSec()))
            mention(item)
            return ""
        }
        const call = callFor(item, values)
        if (call.error) return call.error
        let mode = Rank.runMode(item, background === true)
        if (item.rerun && !background) mode = item.rerun.mode === "watch" ? "term" : item.rerun.mode
        if (background === "split" && mode === "term") mode = "split"
        const log = ["--log", item.rerun ? item.rerun.id : item.id, item.name]
        if (mode === "bg") {
            if (watchProc.running) return qsTr("Another background run is still going: stop it first.")
            runId = item.id; runName = item.name; runCode = -1; runStopped = false; runLines = []
            watchProc.command = [toolDir + "/deck-run.sh"].concat(log, ["watch", call.command]).concat(call.args)
            watchProc.running = true
            keepOpen = true
            saveUsage(Rank.bump(usage, item.rerun ? item.rerun.id : item.id, nowSec()))
            return ""
        }
        Quickshell.execDetached([toolDir + "/deck-run.sh"].concat(log, [mode, call.command], call.args))
        saveUsage(Rank.bump(usage, item.rerun ? item.rerun.id : item.id, nowSec()))
        mention(item)
        return ""
    }

    // the command of a row and its arguments, or { error }
    function callFor(item, values) {
        if (item.rerun) return { command: item.rerun.command, args: item.rerun.args }
        const call = Rank.invocation(item.run, values)
        if (call.missing.length) return { error: qsTr("Fill in the fields first (right arrow key).") }
        if (call.args.some(value => value.indexOf("\0") !== -1)) return { error: qsTr("Command fields cannot contain a NUL character.") }
        if (!item.installed) return { error: qsTr("%1 is not installed.").arg(item.name) }
        return call
    }
    // give a row its own keys; "" when started (DeckKeys.finished says how it went), else why not
    function giveKeys(item, values, combo) {
        if (!Rank.giveable(item)) return qsTr("This one can't have its own keys.")
        if (item.kind === "key") {       // it has keys already: these replace them
            DeckKeys.move(item.desc, item.combos[0], combo.raw, false)
            return ""
        }
        const call = callFor(item, values)
        if (call.error) return call.error
        const mode = Rank.runMode(item, false)
        DeckKeys.give(item.id, item.name, combo.raw, [toolDir + "/deck-run.sh", "--log", item.id, item.name, mode, call.command].concat(call.args))
        return ""
    }
    // now and then: the keys that would have done the same
    function mention(item) {
        const keys = Rank.tip(items, item, ((usage.use || {})[item.id] || [0])[0])
        if (keys) Quickshell.execDetached(["notify-send", "-a", "chameleon", qsTr("%1 has its own keys").arg(item.name), qsTr("Next time, press %1.").arg(keys)])
    }

    function stopRun() { if (watchProc.running) { runStopped = true; watchProc.running = false } }
    Process {
        id: watchProc
        stdout: SplitParser {
            onRead: line => { const l = root.runLines.concat([line]); root.runLines = l.length > 14 ? l.slice(l.length - 14) : l }
        }
        onExited: code => {
            root.runCode = root.runStopped ? 130 : code
            // the deck was closed meanwhile: say how it ended, the way bg runs always did
            if (!Ui.deckOpen) {
                const last = root.runLines.length ? root.runLines[root.runLines.length - 1].slice(0, 120) : ""
                Quickshell.execDetached(root.runCode === 0
                    ? ["notify-send", "-a", "chameleon", qsTr("Command Deck finished"), last || root.runName]
                    : ["notify-send", "-a", "chameleon", "-u", "critical", qsTr("[!] Command Deck failed (%1)").arg(root.runCode), last || root.runName])
            }
        }
    }

    // <field> suggestions while filling (tools/deck-suggest.py): debounced 120ms, the latest request wins
    property var suggestions: []
    property string suggestField: ""
    property var _suggestNext: null
    function suggest(field, prefix) {
        suggestField = field
        _suggestNext = [toolDir + "/deck-suggest.py", field, prefix || "", Quickshell.shellDir]
        suggestDelay.restart()
    }
    function clearSuggestions() { suggestDelay.stop(); _suggestNext = null; suggestions = []; suggestField = "" }
    Timer {
        id: suggestDelay
        interval: 120
        onTriggered: {
            if (!root._suggestNext) return
            if (suggestProc.running) { restart(); return }
            suggestProc.command = ["python3", "-I"].concat(root._suggestNext)
            root._suggestNext = null
            suggestProc.running = true
        }
    }
    Process {
        id: suggestProc
        stdout: StdioCollector {
            onStreamFinished: { try { root.suggestions = JSON.parse(text) } catch (e) { root.suggestions = [] } }
        }
    }

    function copy(item, values) {
        if (!item) return
        const text = item.kind === "key" ? (item.keys || [item.name]).join("  /  ") : Rank.fill(item.run, values)
        Quickshell.execDetached(["wl-copy", "--", text])
    }

    function copyText(text) { Quickshell.execDetached(["wl-copy", "--", text]) }

    // tldr --raw is markdown: drop the "# title", unquote "> ", keep "- what it does:" as a sentence and show
    // `cmd {{arg}}` as "  $ cmd <arg>". Plain --help text passes through unchanged. 40 lines at most.
    function plainHelp(raw) {
        const out = []
        String(raw).replace(/\x1b\[[0-9;]*m/g, "").trim().split("\n").forEach(line => {
            if (/^#\s/.test(line)) return
            let l = line.replace(/^>\s?/, "").replace(/^-\s+/, "")
            const cmd = /^\`(.*)\`$/.exec(l)
            if (cmd) l = "  $ " + cmd[1].replace(/\{\{(.*?)\}\}/g, "<$1>")
            else l = l.replace(/\`([^\`]*)\`/g, "$1")
            if (l.trim() || (out.length && out[out.length - 1].trim())) out.push(l)
        })
        return out.slice(0, 40).join("\n").trim()
    }

    // help for the item's program (cached tldr page, else --help). auto = the row was only selected: then a program the
    // deck does not know is never started ("peek"), and finding nothing says nothing.
    function loadHelp(item, auto) {
        if (!item || item.kind === "key" || item.kind === "ipc" || item.source === "chain" || item.source === "run") return
        const how = !auto ? "ask" : item.source === "curated" ? "auto" : "peek"
        const bin = String(item.bin || (item.run || "").split(/\s+/)[0] || "")
        if (!/^[A-Za-z0-9._+-]+$/.test(bin)) { if (!auto) { helpFor = item.id; helpText = qsTr("No help for this one.") } return }
        if (helpProc.running) { pendingHelp = { item: item, auto: auto === true }; return }    // fast scrolling: run the latest one when this ends
        pendingHelp = null
        helpFor = item.id
        helpText = ""
        helpLoading = true
        helpProc.command = [toolDir + "/deck-help.sh", bin, how]
        helpProc.running = true
    }
    Process {
        id: helpProc
        stdout: StdioCollector {
            onStreamFinished: {
                root.helpText = root.plainHelp(text)
                root.helpLoading = false
                if (!root.helpText) root.helpFor = ""
            }
        }
        onExited: code => {
            root.helpLoading = false
            if (root.pendingHelp) { const p = root.pendingHelp; root.pendingHelp = null; Qt.callLater(() => root.loadHelp(p.item, p.auto)) }
        }
    }
}
