import QtQuick
import Quickshell
import Quickshell.Io

// StudioPanelPreview — a small render of the Studio's composition, redone shortly after its settings or images change.
Scope {
    id: root
    required property var studio
    property string path: ""
    property int rev: 0
    property alias running: worker.busy
    readonly property string file: (Quickshell.env("XDG_CACHE_HOME") || (studio.home + "/.cache")) + "/chameleon/panel-preview.jpg"

    function schedule() {
        if (studio.panelQueue.length < 2) {
            settle.stop()
            path = ""
            rev++
            return
        }
        settle.restart()
    }
    function render() {
        if (studio.panelQueue.length < 2) return
        if (worker.running) { worker.pending = true; return }
        worker.pending = false
        const w = 640, h = Math.max(120, Math.round(w * studio.minH / Math.max(1, studio.minW)))
        worker.busy = true
        worker.command = [studio.toolDir + "/make-panels.sh", studio.panelMode, file, "--size", w + "x" + h,
            "--gap", String(studio.panelGap), "--angle", String(studio.panelAngle),
            "--border", studio.panelBorder ? "auto" : "none"].concat(studio.panelQueue)
        worker.running = true
    }

    Timer { id: settle; interval: 250; onTriggered: root.render() }
    Process {
        id: worker
        property bool pending: false
        property bool busy: false
        onExited: code => {
            busy = false
            if (code === 0 && root.studio.panelQueue.length >= 2) { root.path = root.file; root.rev++ }
            if (pending) { pending = false; Qt.callLater(root.render) }
        }
    }
}
