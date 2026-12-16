import QtQuick
import Quickshell

// StateParser — reads a state FileView, merges it over the defaults, and backs up unreadable files.
QtObject {
    function parse(fv, def, host) {
        const t = fv.text()
        if (!t || !t.trim()) return def
        try {
            const j = JSON.parse(t)
            if (j && typeof j === "object" && !Array.isArray(j)) {
                if (Number(j.version) > host.schemaVersion)
                    console.warn("chameleon: state file is newer than this shell", fv.path, j.version)
                delete j.version
                return host.merge(def, j)
            }
            throw new Error("State root must be a JSON object")
        } catch (e) {
            console.warn("chameleon: bad JSON in", fv.path, e)
            const backupPath = fv.path + ".bad." + Math.floor(Date.now() / 1000)
            const baseName = fv.path.split("/").pop()
            Quickshell.execDetached(["cp", "-f", fv.path, backupPath])
            Quickshell.execDetached(["notify-send", "-a", "Chameleon", "-u", "critical",
                "Settings file was unreadable",
                "Started " + baseName + " from defaults. The broken copy is " + backupPath])
            return def
        }
    }
}
