pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "phone/PhoneSendLogic.js" as Logic

// PhoneSendService — target config and serial CLI sends behind the Stash "send to phone" action.
// One batch at a time; every command is an argument array wrapped in a 45 s timeout.
Singleton {
    id: root
    property string target: ""
    property bool sending: false
    property string status: ""
    property bool statusFault: false
    property var _queue: []
    property var _current: null
    property string _stdinText: ""

    readonly property string configPath: Quickshell.env("HOME") + "/.local/state/chameleon/phone-send.json"

    function setTarget(value) {
        target = String(value || "").trim()
        status = target ? qsTr("PHONE SET") : qsTr("PHONE CLEARED")
        statusFault = false
        configFile.setText(JSON.stringify({ target: target }) + "\n")
        clearStatus.restart()
    }

    function sendItem(item) {
        if (!item) return
        if (!target) {
            status = qsTr("Set the phone's LocalSend name first")
            statusFault = true
            return
        }
        _queue = _queue.concat([Logic.itemPayload(item)])
        pump()
    }

    function pump() {
        if (sending || _queue.length === 0) return
        const payload = _queue[0]
        _queue = _queue.slice(1)
        _current = payload
        sending = true
        status = qsTr("SENDING…")
        statusFault = false
        _stdinText = Logic.stdinFor(payload)
        worker.stdinEnabled = payload.kind === "text"
        worker.command = Logic.buildCommand("localgo", target, payload)
        worker.running = true
    }

    FileView {
        id: configFile
        path: root.configPath
        atomicWrites: true
        printErrors: false
        onLoaded: {
            try {
                const parsed = JSON.parse(text())
                if (typeof parsed.target === "string") root.target = parsed.target
            } catch (_) {}
        }
    }

    Process {
        id: worker
        stdout: StdioCollector { id: output }
        stderr: StdioCollector { id: errors }
        onStarted: if (stdinEnabled) {
            write(root._stdinText)
            root._stdinText = ""
            stdinEnabled = false
        }
        onExited: code => {
            const result = Logic.resultForExit(code)
            const ok = result === "ok"
            root.status = ok ? qsTr("SENT") : result === "timeout" ? qsTr("NO ANSWER")
                : result === "missing" ? qsTr("LOCALGO NOT INSTALLED") : qsTr("SEND FAILED")
            root.statusFault = !ok
            root.sending = false
            root._current = null
            if (ok) clearStatus.restart()
            root.pump()
        }
    }

    Timer {
        id: clearStatus
        interval: 3000
        onTriggered: if (!root.sending && !root.statusFault) root.status = ""
    }
}
