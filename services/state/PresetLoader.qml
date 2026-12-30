import QtQuick
import Quickshell
import Quickshell.Io
import "StateValidator.js" as V
import "StateRepair.js" as R
import "StateDiff.js" as SD
import "PresetApply.js" as PA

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

    // how many bar and shape settings differ from what that look sets (0 = it is on as made); -1 = no such look.
    // Putting it on again must change nothing, so this counts what doing that would change. shell: ShellState
    function changes(name, shell) {
        const result = name ? load(name) : { error: "none" }
        if (result.error || !result.preset.layout) return -1
        const p = result.preset
        p.layout.look = name
        for (const k of ["geometry", "layout"]) if (p[k] !== undefined) R.migrateRetired(k, p[k])
        const next = PA.apply(p, { geometry: shell.geometry, layout: shell.layout, theme: shell.theme, hud: shell.hud, hypr: shell.hypr }, SD.defaultsFor(shell))
        return ["geometry", "layout"].reduce((n, k) => n + (next[k] ? SD.changedPaths(shell[k], next[k]).length : 0), 0)
    }
}
