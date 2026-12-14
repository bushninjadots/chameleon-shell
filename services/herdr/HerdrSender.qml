import QtQuick
import Quickshell
import Quickshell.Io
import qs.services

// HerdrSender — strictly user-triggered safe prompt sender for a Herdr agent via `hc send`.
Item {
    id: root
    visible: false

    property bool busy: false
    property string lastError: ""
    property string targetAddr: ""

    signal sent(string address)

    function send(address, text) {
        const addr = String(address || "").trim()
        const msg = String(text || "").trim()
        if (!addr || !msg || busy || HerdrService.demo) return false
        busy = true
        lastError = ""
        targetAddr = addr
        proc.command = HerdrService.cmd("hc", ["send", addr, msg])
        proc.running = true
        limit.restart()
        return true
    }

    Process {
        id: proc
        onExited: (code, status) => {
            limit.stop()
            const addr = root.targetAddr
            root.busy = false
            root.targetAddr = ""
            if (status === 0 && code === 0) root.sent(addr)
            else root.lastError = "[!] " + qsTr("Send failed")
        }
    }

    Timer {
        id: limit
        interval: 6000
        onTriggered: {
            if (!root.busy) return
            proc.running = false
            root.busy = false
            root.targetAddr = ""
            root.lastError = "[!] " + qsTr("Send timed out")
        }
    }
}
