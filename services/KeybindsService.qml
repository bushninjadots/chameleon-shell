pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.services

Singleton {
    id: root
    property var binds: []
    property var categories: []
    property bool busy: false
    property string error: ""
    property double lastSuccess: 0

    function refresh() {
        if (busy || reader.running) return
        busy = true
        error = ""
        reader.running = true
    }

    function refreshIfNeeded() {
        if (Ui.keybindsOpen && (!binds.length || Date.now() - lastSuccess >= 60000))
            refresh()
    }

    Component.onCompleted: refreshIfNeeded()
    Connections {
        target: Ui
        function onKeybindsOpenChanged() { root.refreshIfNeeded() }
    }

    Process {
        id: reader
        command: ["python3", Quickshell.shellDir + "/tools/hypr-binds.py"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(text)
                    if (!data.ok || !Array.isArray(data.binds) || !Array.isArray(data.categories))
                        throw new Error("Invalid shortcut list")
                    root.categories = data.categories
                    root.binds = data.binds
                    root.lastSuccess = Date.now()
                } catch (e) {
                    root.error = qsTr("Could not load shortcuts. Try refreshing.")
                }
                root.busy = false
            }
        }
        onExited: code => {
            if (code !== 0) {
                root.busy = false
                root.error = qsTr("Shortcut reader failed.")
            }
        }
    }
}
