import QtQuick
import Quickshell
import "StateValidator.js" as V

// StateParser — reads a state FileView, merges it over the defaults, and backs up unreadable files.
QtObject {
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
                const err = V.checkDocument(fv.name, j, def)
                if (err) throw new Error(err)
                const next = host.merge(def, j)
                const mergedError = V.checkDocument(fv.name, next, def)
                if (mergedError) throw new Error(mergedError)
                return next
            }
            throw new Error("State root must be a JSON object")
        } catch (e) {
            console.warn("chameleon: bad JSON in", fv.path, e)
            const backupPath = fv.path + ".bad." + Math.floor(Date.now() / 1000)
            const baseName = fv.path.split("/").pop()
            Quickshell.execDetached(["cp", "-f", fv.path, backupPath])
            Quickshell.execDetached(["notify-send", "-a", "Chameleon", "-u", "critical",
                "Settings file was unreadable",
                "Retained the last usable " + baseName + " settings. The broken copy is " + backupPath])
            return host.clone(host[fv.name] || def)
        }
    }
}
