pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Io

// Serialize compositor placement commands. Each command verifies the resulting geometry.
Process {
    id: job
    required property string script
    property var queue: []
    property string failureText: ""
    signal finished(string error)

    function submit(address, workspace, mode) {
        // a newer request for the same window replaces the one still waiting
        queue = queue.filter(q => q[0] !== address).concat([[address, workspace, mode]])
        startNext()
    }

    function startNext() {
        if (running || !queue.length) return
        command = ["python3", "-I", script].concat(queue[0])
        queue = queue.slice(1)
        failureText = ""
        running = true
    }

    stderr: StdioCollector { onStreamFinished: job.failureText = text.trim() }
    onExited: (code, status) => {
        job.finished(code === 0 && status === 0 ? "" : (job.failureText || qsTr("Window placement could not be verified.")))
        Qt.callLater(job.startNext)
    }
}
