pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs.services
import "input/InputParse.js" as IP

// InputWatchService — event-driven watcher for mic mute, keymap changes, Caps/Num lock LEDs & keyboard backlight.
Singleton {
    id: root

    property string mainKeyboard: ""
    property string layoutName: "English (US)"
    property string layoutCode: "US"
    property bool capsOn: false
    property bool numOn: false
    property bool hasKbdBacklight: false
    property real kbdBacklight: 0
    property int kbdMax: 1
    property string _kbdPath: ""
    property string _capsPath: ""
    property string _numPath: ""
    property bool armed: false

    // the lights' files send no change event, so read them again now; each reading that changed shows its popup itself
    function peekLeds() { if (root._capsPath) capsFile.reload(); if (root._numPath) numFile.reload() }
    property string _askLed: ""
    function showLed(kind) { root._askLed = kind; probeLeds() }
    function _sayLed(kind) {
        const on = kind === "CAPS" ? root.capsOn : root.numOn
        root.osdRequested(kind, on ? 1 : 0, on, on ? qsTr("LOCK ON") : qsTr("LOCK OFF"))
    }

    signal osdRequested(string kind, real value, bool active, string text)

    function refreshDevices() {
        if (!devProc.running) devProc.running = true
    }

    function cycleLayout() {
        if (!cycleProc.running) {
            cycleProc.command = [Quickshell.shellDir + "/tools/input-ctl.sh", "cycle", root.mainKeyboard || "all"]
            cycleProc.running = true
        }
    }

    function probeLeds() {
        if (!ledProc.running) ledProc.running = true
    }

    Timer { interval: 1600; running: true; onTriggered: root.armed = true }

    Component.onCompleted: {
        refreshDevices()
        probeLeds()
    }

    Process {
        id: devProc
        command: [Quickshell.shellDir + "/tools/input-ctl.sh", "devices"]
        stdout: StdioCollector {
            onStreamFinished: {
                const info = IP.parseMainKeyboard(text)
                if (info.name) root.mainKeyboard = info.name
                if (info.keymap) {
                    root.layoutName = info.keymap
                    root.layoutCode = info.code
                }
                if (root._capsPath === "") root.capsOn = info.capsLock
                if (root._numPath === "") root.numOn = info.numLock
            }
        }
    }

    Process {
        id: ledProc
        command: [Quickshell.shellDir + "/tools/input-ctl.sh", "leds"]
        stdout: StdioCollector {
            onStreamFinished: {
                const r = IP.parseLedLines(text)
                root._kbdPath = r.kbdPath
                root.hasKbdBacklight = r.kbdPath !== ""
                root.kbdMax = Math.max(1, r.kbdMax)
                root.kbdBacklight = r.kbdPath !== "" ? Math.max(0, Math.min(1, r.kbdVal / root.kbdMax)) : 0
                root._capsPath = r.capsPath
                if (r.capsPath !== "") root.capsOn = r.capsVal > 0
                root._numPath = r.numPath
                if (r.numPath !== "") root.numOn = r.numVal > 0
                if (root._askLed) { const k = root._askLed; root._askLed = ""; root._sayLed(k) }
            }
        }
    }

    Process {
        id: cycleProc
        onExited: root.refreshDevices()
    }

    Connections {
        target: Hyprland
        function onRawEvent(e) {
            if (!e || e.name !== "activelayout") return
            const parts = String(e.data || "").split(",")
            if (parts.length < 2) return
            const kb = parts[0].trim()
            const km = parts.slice(1).join(",").trim()
            if (root.mainKeyboard && kb && kb !== root.mainKeyboard && kb !== "all") return
            if (!root.mainKeyboard && kb) root.mainKeyboard = kb
            if (!km) return
            const changed = km !== root.layoutName
            root.layoutName = km
            root.layoutCode = IP.shortLayout(km)
            if (root.armed && changed) root.osdRequested("KEYMAP", 0, true, root.layoutCode + " · " + root.layoutName)
        }
    }

    Connections {
        target: AudioService
        function onMicMutedChanged() {
            if (!root.armed) return
            const live = !AudioService.micMuted
            root.osdRequested("MIC", live ? 1 : 0, live, live ? qsTr("LIVE") : qsTr("MUTED"))
        }
    }

    FileView {
        id: kbdFile
        path: root._kbdPath ? (root._kbdPath + "/brightness") : ""
        watchChanges: root._kbdPath !== ""
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            const v = parseInt(text(), 10)
            if (isNaN(v)) return
            const frac = Math.max(0, Math.min(1, v / Math.max(1, root.kbdMax)))
            const changed = Math.abs(frac - root.kbdBacklight) > 0.001
            root.kbdBacklight = frac
            if (root.armed && changed) root.osdRequested("KBD", frac, frac > 0, "")
        }
    }

    FileView {
        id: capsFile
        path: root._capsPath ? (root._capsPath + "/brightness") : ""
        watchChanges: root._capsPath !== ""
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            const v = parseInt(text(), 10)
            if (isNaN(v)) return
            const on = v > 0
            const changed = on !== root.capsOn
            root.capsOn = on
            if (root.armed && changed) root._sayLed("CAPS")
        }
    }

    FileView {
        id: numFile
        path: root._numPath ? (root._numPath + "/brightness") : ""
        watchChanges: root._numPath !== ""
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            const v = parseInt(text(), 10)
            if (isNaN(v)) return
            const on = v > 0
            const changed = on !== root.numOn
            root.numOn = on
            if (root.armed && changed) root._sayLed("NUM")
        }
    }
}
