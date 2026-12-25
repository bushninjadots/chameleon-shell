pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "./radio/RadioLogic.js" as Logic

// RadioService — the remote control for Systemma FM, a pirate radio station that broadcasts from inside this computer. The station
// (integrations/radio) is its own program, which station.sh sets up: it makes the sound and keeps playing when the panel closes or this shell restarts. Here is only the wire:
// JSON lines over $XDG_RUNTIME_DIR/systemma-fm.sock. Connected while users > 0 (the bar button), the panel is open, or a shortcut gave an order a moment ago;
// levels for the host's mouth come only while watchers > 0 (the panel). Nothing polls.
Singleton {
    id: root
    property int users: 0
    property int watchers: 0
    readonly property bool enabled: ((ShellState.layout || {}).radio || {}).enabled !== false   // the switch in Settings: off = no process of the station is left
    readonly property bool wanted: enabled && (users > 0 || watchers > 0 || lingering)
    property bool lingering: false       // not linger.running: a restart would drop the line for a moment
    property string link: ""            // "" connecting | busy setting up (step) | setup: the voices must be fetched first | ok | failed (why) | off
    property string step: ""
    property string why: ""
    property bool _updated: false        // one try per session to put a newer station in place
    property var st: Logic.EMPTY
    property var hello: null             // { stations, low, high, asks, faces }
    property var log: []
    property real level: 0
    readonly property bool on: st.on === true
    readonly property real adrift: Logic.adrift(st, hello?.stations)   // 0 a clear station .. 1 only static
    readonly property string freq: Logic.freq(st.f)
    readonly property string status: Logic.status(st, link, adrift)
    property var _waiting: []
    property int _tries: 0
    property bool _asked: false          // a person opened the panel or pressed a key: start the station if it sleeps

    function send(order) {
        if (!enabled) return
        linger.restart(); lingering = true
        if (sock.connected) { _write(order); return }
        _waiting = _waiting.concat([order]).slice(-8)
        wake()
    }
    function _write(order) { sock.write(JSON.stringify(order) + "\n"); sock.flush() }
    function toggle() { send({ do: "toggle" }) }
    function step(d) { send({ do: "step", d: d }) }
    function tune(f) { send({ do: "tune", f: f }) }
    function readLog() { send({ do: "log" }) }
    // someone is asking for the radio now: try at once, and start the station if nobody answers
    function wake() { if (!enabled || sock.connected || starter.running) return; _asked = true; _tries = 0; retry.stop(); if (link !== "ok") link = ""; sock.connected = true }
    // "start" sets up all but the voices, a big download that waits for a yes ("setup")
    function setUp(mode) { if (!enabled || starter.running) return; _asked = false; retry.stop(); step = ""; why = ""; starter.mode = mode; starter.running = true }
    // a pull brought a newer station than the one that runs: change them over while it is silent
    function _refresh() { if (hello && !st.on && !_updated && Logic.stale(hello)) { _updated = true; setUp("start") } }

    Component.onCompleted: if (!enabled) link = "off"
    onEnabledChanged: {
        if (enabled) { link = ""; if (ShellState.allDomainsReady) setUp("start"); return }
        _waiting = []; _asked = false; linger.stop(); lingering = false; retry.stop(); starter.running = false; link = "off"
        if (ShellState.allDomainsReady) Quickshell.execDetached([starter.tool, "stop"])
    }
    onWantedChanged: {
        if (wanted) { _tries = 0; if (!sock.connected) sock.connected = true }
        else { retry.stop(); sock.connected = false }
    }
    onWatchersChanged: if (sock.connected) _write({ do: "watch", v: watchers > 0 })

    function _lost() {
        st = Logic.asleep(st); level = 0
        if (!enabled) return
        if (link === "ok") link = ""
        if (starter.running || !wanted) return
        if (_asked) { setUp("start"); return }
        const ms = Logic.retryMs(_tries++)
        if (ms > 0 && link !== "setup") { retry.interval = ms; retry.restart() }
        else if (link === "" || link === "busy") link = "failed"
    }
    function _read(line) {
        const m = Logic.parse(line)
        if (!m) return
        if (m.kind === "state") { st = m.data; _refresh() }
        else if (m.kind === "level") level = m.data
        else if (m.kind === "hello") { hello = m.data; _refresh() }
        else log = m.data
    }

    Socket {
        id: sock
        path: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/systemma-fm.sock"
        parser: SplitParser { onRead: data => root._read(data) }
        onConnectedChanged: {
            if (!connected) { root._lost(); return }
            root.link = "ok"; root.why = ""; root._tries = 0; root._asked = false
            root._write({ do: "hello" })
            if (root.watchers > 0) root._write({ do: "watch", v: true })
            const waiting = root._waiting
            root._waiting = []
            for (const o of waiting) root._write(o)
        }
        onError: { if (!connected) Qt.callLater(root._lost) }
    }
    Timer { id: linger; interval: 15000; onTriggered: root.lingering = false }
    Timer { id: retry; onTriggered: if (root.wanted) sock.connected = true }

    // station.sh does nothing when the station is up to date and on the air, so it can always be asked
    Process {
        id: starter
        property string mode: "start"
        property bool ran: false
        readonly property string tool: Quickshell.shellDir + "/integrations/radio/station.sh"
        command: [tool, mode]
        stdout: SplitParser { onRead: line => { const s = Logic.step(line); if (s && root.enabled) { root.step = s; if (root.link !== "ok") root.link = "busy" } } }
        stderr: SplitParser { onRead: line => { if (line.trim()) root.why = line.trim() } }
        onStarted: ran = true
        onRunningChanged: {
            if (running) { ran = false; return }
            if (!ran && root.enabled) { root.link = "failed"; root._waiting = [] }
        }
        onExited: code => {
            root.step = ""
            if (!root.enabled) return
            if (code === 0) { if (root.link !== "ok") root.link = ""; if (root.wanted) sock.connected = true; return }
            if (sock.connected) { console.warn("chameleon: radio:", root.why); return }   // the old station still answers
            root.link = Logic.linkAfter(code)
            if (code !== 3) root._waiting = []
            else if (root.watchers === 0) Ui.radioOpen = true   // the question is in the panel
        }
    }
}
