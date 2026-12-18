pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import "procs/ProcessParse.js" as PP

// ProcessService — strictly refcounted (users > 0) process list & safe SIGTERM/SIGKILL controller.
Singleton {
    id: root

    property int users: 0
    readonly property bool wanted: users > 0
    property int selfPid: 0
    property var processes: []
    property int demandGeneration: 0
    property bool snapshotValid: false
    property string listError: ""
    property string sortBy: "cpu"          // cpu | mem | name | pid
    property string query: ""
    readonly property var filtered: PP.filterAndSort(processes, query, sortBy)
    property string statusMsg: ""
    property string errorMsg: ""
    readonly property bool signalBusy: killProc.running

    // one long-lived reader while someone looks (tools/proc-list.sh watch): it reads /proc itself and measures CPU
    // over each interval, so there is no python + ps start-up every refresh and the numbers are current, not lifetime
    readonly property string intervalSec: (2 * Math.max(1, ContextProfile.pollScale)).toFixed(1)
    onWantedChanged: {
        demandGeneration++
        snapshotValid = false
        if (wanted) { errorMsg = ""; statusMsg = "" }
        else { processes = []; listError = "" }
    }
    function _frame(text) {
        const next = PP.parseProcesses(text)
        if (!next.length) { root.snapshotValid = false; root.listError = qsTr("Unreadable process list"); return }
        root.processes = next
        root.snapshotValid = true
        root.listError = ""
    }

    function _sendSignal(sig, pid, label, identity) {
        // Keep the in-flight request metadata immutable until its exit handler runs.
        if (!wanted || (sig !== "TERM" && sig !== "KILL")) return
        if (killProc.running) {
            errorMsg = qsTr("A process termination request is already running")
            return
        }
        if (!snapshotValid || !identity || !processes.some(p => p.pid === Number(pid) && p.identity === identity)) {
            errorMsg = qsTr("Process is no longer in the current list")
            return
        }
        if (!PP.canKill(pid, selfPid)) {
            errorMsg = qsTr("Protected PID %1 cannot be terminated").arg(pid)
            return
        }
        errorMsg = ""
        statusMsg = ""
        killProc.sig = sig
        killProc.targetPid = pid
        killProc.targetLabel = label || String(pid)
        killProc.errOut = ""
        killProc.command = [Quickshell.shellDir + "/tools/proc-list.sh", "kill", sig, String(pid), identity]
        killProc.running = true
    }

    function terminate(pid, label, identity) { _sendSignal("TERM", pid, label, identity) }
    function forceKill(pid, label, identity) { _sendSignal("KILL", pid, label, identity) }

    Component.onCompleted: selfProc.running = true

    Process {
        id: selfProc
        command: [Quickshell.shellDir + "/tools/proc-list.sh", "self"]
        stdout: StdioCollector {
            onStreamFinished: {
                const n = parseInt(text.trim(), 10)
                if (n > 0) root.selfPid = n
            }
        }
    }

    Process {
        id: watchProc
        running: root.wanted
        command: [Quickshell.shellDir + "/tools/proc-list.sh", "watch", root.intervalSec]
        property var buf: []
        onRunningChanged: buf = []
        stdout: SplitParser {
            onRead: line => {
                if (line !== ".") { watchProc.buf.push(line); return }
                const text = watchProc.buf.join("\n")
                watchProc.buf = []
                if (root.wanted) root._frame(text)
            }
        }
        onExited: (code, status) => {
            if (!root.wanted) return
            root.snapshotValid = false
            root.listError = qsTr("Process list stopped (%1)").arg(code)
        }
    }

    Process {
        id: killProc
        property string sig: "TERM"
        property int targetPid: 0
        property string targetLabel: ""
        property string errOut: ""
        stderr: StdioCollector { onStreamFinished: killProc.errOut = text.trim() }
        onExited: code => {
            if (code === 0) {
                root.statusMsg = (sig === "KILL" ? qsTr("Sent SIGKILL to %1 (%2)") : qsTr("Sent SIGTERM to %1 (%2)")).arg(targetLabel).arg(targetPid)
            } else {
                root.errorMsg = killProc.errOut || qsTr("Could not signal PID %1 (%2)").arg(targetPid).arg(code)
            }
        }
    }
}
