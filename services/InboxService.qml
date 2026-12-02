pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// InboxService — received LocalSend files behind the INBOX bar module.
// The receiver itself is the `chameleon-inbox` user service (localgo serve --auto-accept);
// this singleton only reads the folder and reports whether the receiver is active.
Singleton {
    id: root
    readonly property string inboxDir: Quickshell.env("HOME") + "/Downloads/LocalSend"
    readonly property int count: items.length
    property var items: []
    property bool opened: false
    property bool receiving: false
    property string status: ""

    function refresh() {
        if (!listProc.running) listProc.running = true
    }

    function checkService() {
        if (!statusProc.running) statusProc.running = true
    }

    function toggle() {
        opened = !opened
        if (opened) {
            refresh()
            checkService()
        }
    }

    function openItem(item) {
        if (item && item.uri) Qt.openUrlExternally(item.uri)
    }

    function openFolder() {
        Qt.openUrlExternally("file://" + inboxDir)
    }

    Component.onCompleted: { refresh(); checkService() }

    Timer {
        interval: 8000
        running: true
        repeat: true
        onTriggered: root.refresh()
    }
    Timer {
        interval: 15000
        running: true
        repeat: true
        onTriggered: root.checkService()
    }

    Process {
        id: listProc
        command: ["python3", Quickshell.shellDir + "/tools/inbox-list.py", root.inboxDir]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const result = JSON.parse(text)
                    root.items = result.items || []
                    root.status = result.error || ""
                } catch (_) {
                    root.status = qsTr("Inbox list unreadable")
                }
            }
        }
    }
    Process {
        id: statusProc
        command: ["systemctl", "--user", "is-active", "chameleon-inbox.service"]
        stdout: StdioCollector {
            onStreamFinished: root.receiving = text.trim() === "active"
        }
    }
}
