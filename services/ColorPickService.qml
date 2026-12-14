pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../modules/essentials/ColorMath.js" as CM

// ColorPickService — 1-click hyprpicker launcher, multi-format clipboard copy & 12-swatch JSON persistence.
Singleton {
    id: root

    property var history: []
    property string activeHex: ""
    property bool picking: false
    property string copiedLabel: ""
    property string errorMsg: ""

    function pick() {
        if (pickProc.running) return
        errorMsg = ""
        picking = true
        pickProc.errOut = ""
        pickProc.running = true
    }

    function addSample(rawHex) {
        const p = CM.parseHex(rawHex)
        if (!p) return false
        activeHex = p.hex
        history = CM.pushHistory(history, p.hex, 12)
        _save()
        return true
    }

    function select(hex) {
        const p = CM.parseHex(hex)
        if (p) activeHex = p.hex
    }

    function copyValue(val, label) {
        if (!val) return
        Quickshell.execDetached(["wl-copy", "--", String(val)])
        copiedLabel = (label ? label + " " : "") + qsTr("COPIED")
        copiedTimer.restart()
    }

    function clearHistory() {
        history = []
        activeHex = ""
        _save()
    }

    function _save() {
        historyFile.setText(JSON.stringify({ activeHex: activeHex, history: history }, null, 2) + "\n")
    }

    Timer { id: copiedTimer; interval: 1800; onTriggered: root.copiedLabel = "" }

    FileView {
        id: historyFile
        path: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/chameleon/color-history.json"
        atomicWrites: true
        printErrors: false
        onLoaded: {
            try {
                const j = JSON.parse(text())
                if (j && Array.isArray(j.history)) root.history = j.history.slice(0, 12)
                if (j && j.activeHex && CM.parseHex(j.activeHex)) root.activeHex = CM.parseHex(j.activeHex).hex
                else if (root.history.length > 0) root.activeHex = root.history[0]
            } catch (e) {}
        }
    }

    Process {
        id: pickProc
        property string errOut: ""
        command: ["hyprpicker", "-n"]
        stdout: StdioCollector {
            onStreamFinished: {
                const p = CM.parseHex(text.trim())
                if (p) {
                    root.addSample(p.hex)
                    root.copyValue(p.hex, "HEX")
                    Ui.colorPickerOpen = true
                }
            }
        }
        stderr: StdioCollector { onStreamFinished: pickProc.errOut = text.trim() }
        onExited: code => {
            root.picking = false
            if (code !== 0 && pickProc.errOut) root.errorMsg = pickProc.errOut
        }
    }
}
