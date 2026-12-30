import QtQuick
import Quickshell
import Quickshell.Io
import qs.services

// SetPointer — hands Hyprland the mouse pointer (PointerService): its theme, "" for the one it has, and its size.
// Asked again while hyprctl is still at it, the last wish goes out once that is done.
Process {
    id: root
    property var next: null
    signal answered(bool taken)
    function ask(theme, size) {
        if (ShellState.safeMode || !Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE")) return
        const words = ["hyprctl", "setcursor"].concat(theme ? [theme] : [], [String(size)])
        if (running) { next = words; return }
        command = words; running = true
    }
    stdout: StdioCollector { id: said }
    onExited: code => {
        answered(code === 0 && said.text.trim() === "ok")
        if (next) { command = next; next = null; Qt.callLater(() => root.running = true) }
    }
}
