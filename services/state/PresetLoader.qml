import QtQuick
import Quickshell
import Quickshell.Io

// PresetLoader — reads presets/<id>.json for ShellState and reports the parsed object.
FileView {
    id: root
    property string pending: ""
    signal presetLoaded(var preset)
    signal presetFailed(string name)
    printErrors: false

    function load(name) {
        pending = name
        path = Quickshell.shellDir + "/presets/" + name + ".json"
        reload()
    }
    onLoaded: {
        if (!pending) return
        try { root.presetLoaded(JSON.parse(text())) }
        catch (e) { console.warn("chameleon: bad preset", pending, e) }
        pending = ""
    }
    onLoadFailed: { root.presetFailed(pending); pending = "" }
}
