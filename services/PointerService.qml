pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "hypr"
import "hypr/HyprOptions.js" as Options

// PointerService — how large the mouse pointer is and how it looks (layout.pointer). Hyprland takes it at once
// (hyprctl setcursor, which also tells GTK apps); Hypr.qml writes `lua` into the runtime file, so it is there after a login
// and in apps that start later. Untouched (size 0, no theme) nothing is set and your own Hyprland settings hold.
Singleton {
    id: root
    readonly property var own: (ShellState.layout || {}).pointer || ({})
    readonly property int chosen: Math.round(Number(own.size)) || 0
    readonly property string theme: String(own.theme || "")
    readonly property int usual: Number(own.was) || Number(Quickshell.env("HYPRCURSOR_SIZE") || Quickshell.env("XCURSOR_SIZE")) || 24
    readonly property int size: chosen || usual
    readonly property var lua: {
        const env = (k, v) => ["XCURSOR_", "HYPRCURSOR_"].map(p => "pcall(hl.env, " + Options.toLua(p + k) + ", " + Options.toLua(String(v)) + ", true)")
        return [].concat(chosen ? env("SIZE", chosen) : [], theme ? env("THEME", theme) : [])
    }
    property var themes: []                // [{ id, name }], read when Settings asks
    property string error: ""

    function setSize(px) {
        const was = Number(own.was) || usual           // what it was before the first change, for the way back
        ShellState.set("layout", "pointer", Object.assign({}, own, { size: Math.max(12, Math.min(96, Math.round(px))), was: was }))
    }
    function setTheme(id) { ShellState.set("layout", "pointer.theme", id) }
    function look() { if (!lister.running) lister.running = true }

    readonly property string wanted: ShellState.allDomainsReady ? (chosen || theme ? size + " " + theme : "-") : ""
    property bool touched: false           // set since the shell started: only then is there something to take back
    onWantedChanged: {
        if (wanted === "" || wanted === "-" && !touched) return
        touched = true
        soon.restart()
    }
    Timer { id: soon; interval: 120; onTriggered: { Hypr.saveRuntime(); setter.ask(root.theme, root.size) } }
    SetPointer { id: setter; onAnswered: taken => root.error = taken ? "" : qsTr("Hyprland did not take this pointer.") }
    Process {
        id: lister
        command: ["python3", "-I", Quickshell.shellDir + "/tools/cursor-themes.py"]
        stdout: StdioCollector { onStreamFinished: { try { root.themes = JSON.parse(text) } catch (e) { root.themes = [] } } }
    }
}
