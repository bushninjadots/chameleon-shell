import QtQuick
import Quickshell
import Quickshell.Io
import "StateValidator.js" as V

// Read the requested preset before replying to the caller.
FileView {
    id: root
    printErrors: false
    preload: false
    blockAllReads: true

    function load(name) {
        if (!V.isPresetId(name)) return { error: "ERR: invalid preset ID" }
        path = Quickshell.shellDir + "/presets/" + name + ".json"
        reload()
        const raw = text()
        if (!loaded) return { error: "ERR: could not read preset '" + name + "'" }
        if (raw.length > 2 * 1024 * 1024) return { error: "ERR: preset exceeds size limit" }
        try {
            const preset = JSON.parse(raw)
            if (preset && typeof preset === "object" && !Array.isArray(preset))
                return { preset: preset }
        } catch (error) {}
        return { error: "ERR: invalid preset '" + name + "'" }
    }
}
