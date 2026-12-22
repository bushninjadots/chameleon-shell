import QtQuick
import Quickshell
import Quickshell.Io
import "StateValidator.js" as V
import "StateRepair.js" as R

// StateParser — reads a state FileView and merges it over the defaults. Retired values are replaced, and a value the
// shell cannot use falls back to its default without touching the rest of the file. A changed or unreadable file is
// backed up first; only an unreadable one (broken JSON, unknown version, too large) is ignored as a whole.
QtObject {
    // written from the text already read, and waited for: the cleaned file may replace the original right after
    property Component backupFile: Component { FileView { blockWrites: true; atomicWrites: true; printErrors: true } }
    function backup(fv) {
        const path = fv.path + ".bad." + Math.floor(Date.now() / 1000)
        const file = backupFile.createObject(null, { path: path })
        file.setText(fv.text())
        file.destroy()
        return path
    }
    function alert(title, body) { Quickshell.execDetached(["notify-send", "-a", "Chameleon", "-u", "critical", title, body]) }
    function parse(fv, def, host) {
        const t = fv.text()
        if (!t || !t.trim()) return host.clone(host[fv.name] || def)
        try {
            if (t.length > 2 * 1024 * 1024) throw new Error("State file exceeds size limit")
            const j = JSON.parse(t)
            if (j && typeof j === "object" && !Array.isArray(j)) {
                if (j.version !== undefined && (!Number.isInteger(j.version) || j.version < 0 || j.version > host.schemaVersion))
                    throw new Error("Unsupported state schema version")
                delete j.version
                const migrated = R.migrateRetired(fv.name, j)
                const err = V.checkDocument(fv.name, j, def)
                const dropped = err ? R.repairDocument(fv.name, j, def) : []
                const left = err ? V.checkDocument(fv.name, j, def) : ""
                if (left) throw new Error(left)
                const next = host.merge(def, j)
                const mergedError = V.checkDocument(fv.name, next, def)
                if (mergedError) throw new Error(mergedError)
                if (dropped.length) {
                    console.warn("chameleon: reset", dropped.length, "unusable value(s) in", fv.path, dropped.slice(0, 12).join(", "), err)
                    const copy = backup(fv), more = dropped.length > 3 ? " and " + (dropped.length - 3) + " more" : ""
                    alert(dropped.length === 1 ? "One setting was reset" : dropped.length + " settings were reset",
                          fv.name + ": " + dropped.slice(0, 3).join(", ") + more + ". Everything else was kept. The old file is " + copy)
                }
                // write the clean version once the caller has published it, so the next start is quiet
                if (dropped.length || migrated) Qt.callLater(() => host.scheduleSave(fv.name))
                return next
            }
            throw new Error("State root must be a JSON object")
        } catch (e) {
            console.warn("chameleon: bad JSON in", fv.path, e)
            const backupPath = backup(fv)
            const baseName = fv.path.split("/").pop()
            alert("Settings file was unreadable", "Retained the last usable " + baseName + " settings. The broken copy is " + backupPath)
            return host.clone(host[fv.name] || def)
        }
    }
}
