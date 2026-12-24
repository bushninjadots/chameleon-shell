import QtQuick
import Quickshell.Io

// WallDimensions — a picture's real size in pixels, read from the file. (An Image with a sourceSize only knows the size it
// was decoded at, which is what the switcher used to show.)
Item {
    id: root
    property string path: ""
    property string text: ""
    property var _known: ({})
    onPathChanged: { root.text = root._known[root.path] || ""; if (root.path && !root.text) wait.restart(); else wait.stop() }
    Timer { id: wait; interval: 120; onTriggered: { if (probe.running) { wait.restart(); return } probe.forPath = root.path; probe.command = ["magick", "identify", "-ping", "-format", "%w × %h", root.path + "[0]"]; probe.running = true } }
    Process {
        id: probe
        property string forPath: ""
        stdout: StdioCollector {
            onStreamFinished: {
                const size = text.trim()
                if (!/^\d+ × \d+$/.test(size)) return
                root._known[probe.forPath] = size
                if (probe.forPath === root.path) root.text = size
            }
        }
    }
}
