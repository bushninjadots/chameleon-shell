pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "./radio/RadioLogic.js" as Logic

// RadioService — the remote control for Systemma FM, a pirate radio station that broadcasts from inside this computer. The station
// is its own program: it makes the sound and keeps playing when the panel closes or this shell restarts. Here is only the wire:
// JSON lines over $XDG_RUNTIME_DIR/systemma-fm.sock. Connected while users > 0 (the bar button), the panel is open, or a shortcut gave an order a moment ago;
// levels for the host's mouth come only while watchers > 0 (the panel). Nothing polls.
Singleton {
    id: root
    property int users: 0
    property int watchers: 0
    readonly property bool wanted: users > 0 || watchers > 0 || lingering
    property bool lingering: false       // not linger.running: a restart would drop the line for a moment
    property string link: ""            // "" connecting | ok | failed | missing | old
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
    function wake() { if (sock.connected || starter.running) return; _asked = true; _tries = 0; retry.stop(); if (link !== "ok") link = ""; sock.connected = true }

    onWantedChanged: {
        if (wanted) { _tries = 0; if (!sock.connected) sock.connected = true }
        else { retry.stop(); sock.connected = false }
    }
    onWatchersChanged: if (sock.connected) _write({ do: "watch", v: watchers > 0 })

    function _lost() {
        st = Logic.asleep(st); level = 0
        if (link === "ok") link = ""
        if (!wanted) return
        if (_asked && !starter.running) { _asked = false; starter.running = true; return }
        const ms = Logic.retryMs(_tries++)
        if (ms > 0 && link !== "missing" && link !== "old") { retry.interval = ms; retry.restart() }
        else if (link === "") link = "failed"
    }
    function _read(line) {
        const m = Logic.parse(line)
        if (!m) return
        if (m.kind === "state") st = m.data
        else if (m.kind === "level") level = m.data
        else if (m.kind === "hello") hello = m.data
        else log = m.data
    }

    Socket {
        id: sock
        path: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/systemma-fm.sock"
        parser: SplitParser { onRead: data => root._read(data) }
        onConnectedChanged: {
            if (!connected) { root._lost(); return }
            root.link = "ok"; root._tries = 0; root._asked = false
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

    // the station sleeps (no background service): its own launcher knows how to start it, without opening a window
    Process {
        id: starter
        command: [Quickshell.env("HOME") + "/.local/bin/systemma-fm", "start"]
        property bool ran: false
        onStarted: ran = true
        onRunningChanged: {
            if (running) { ran = false; return }
            if (!ran) { root.link = "missing"; root._waiting = [] }
        }
        onExited: code => {
            const next = Logic.linkAfterStart(code)
            if (next === "ok") { if (root.wanted) sock.connected = true }
            else { root.link = next; root._waiting = [] }
        }
    }
}
