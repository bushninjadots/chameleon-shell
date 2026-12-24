import QtQuick
import Quickshell
import Quickshell.Io

// StudioFileJobs — copies one image to the clipboard or moves it to the trash, for the Studio's viewer.
Scope {
    id: root
    signal reported(string line, bool failed)
    signal trashed(string path)

    function run(action, path) {
        if (worker.running) return
        worker.action = action
        worker.path = path
        worker.reason = ""
        worker.command = [Quickshell.shellDir + (action === "trash" ? "/tools/trash-image.sh" : "/tools/copy-image.sh"), path]
        worker.running = true
    }
    Process {
        id: worker
        property string action: ""
        property string path: ""
        property string reason: ""
        stderr: SplitParser { onRead: line => { if (line.trim()) worker.reason = line.trim() } }
        onExited: code => {
            const name = path.split("/").pop()
            if (code !== 0) { root.reported(reason || qsTr("That did not work."), true); return }
            root.reported(action === "trash" ? qsTr("%1 is in the trash.").arg(name) : qsTr("Copied %1.").arg(name), false)
            if (action === "trash") root.trashed(path)
        }
    }
}
