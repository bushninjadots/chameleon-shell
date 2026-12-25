import QtQuick
import qs.services
import "wallpaper/ProceduralCatalog.js" as Catalog
import "../services/state/RemovedLooks.js" as RemovedLooks

// RemovedLooksGuard — looks that no longer exist: a setup that still names one (at start, or a saved one loaded later) falls back to the
// classic bar, so there is never no bar at all (the classic top bar is hidden while a themed style is set)
// Hosted once by PenSurfaces.
QtObject {
    id: root
    readonly property bool ready: ShellState.allDomainsReady          // never before every settings file is read: this writes them
    onReadyChanged: root.drop()
    readonly property bool removedLook: root.ready && RemovedLooks.names(ShellState.layout)
    onRemovedLookChanged: if (removedLook) Qt.callLater(root.drop)   // later: a preset assigns its parts one by one
    function drop() {
        if (!root.ready) return
        const L = ShellState.layout || {}
        // the Neon Noir rail became classic-bar modules (title, glitch clock, sector tabs): its look carries them over
        if (L.barStyle === "cyber") { ShellState.applyPreset("neon-noir"); return }
        if (L.skin === "cyber") ShellState.set("layout", "skin", "none")
        const was = L.barStyle === "faultline" && L.skin === "faultline"
        const next = RemovedLooks.without({ geometry: ShellState.geometry, layout: L, theme: ShellState.theme }, { geometry: ShellState.defaultGeometry })
        if (next) {
            const error = ShellState.applyPresetData(next)
            if (error) {   // never without a bar
                console.warn("chameleon: could not carry the whole setup over from a removed look:", error)
                ShellState.set("layout", "barStyle", "classic"); ShellState.set("layout", "skin", "none"); ShellState.set("layout", "bars.top.enabled", true)
            }
            // that look also switched Hyprland's own window border off
            const line = Number(ShellState.defaultOf("hypr", "decoration.border_size") ?? 1)
            if (was && line > 0 && Number(ShellState.get("hypr", "decoration.border_size")) === 0) Hypr.setHyprOption("decoration.border_size", line)
        }
        // a saved procedural style that was removed falls back to the image wallpaper
        const wall = ShellState.layout.wallProcedural || ""
        if (wall !== "" && !Catalog.resolve(wall, null)) ShellState.set("layout", "wallProcedural", "")
    }
    Component.onCompleted: root.drop()
}
