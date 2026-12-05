import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.services
import qs.modules.relay
import qs.modules.reactor
import qs.modules.wallpaper
import qs.modules.overview
import qs.modules.daybreak
import qs.modules.hub
import "wallpaper/ProceduralCatalog.js" as Catalog

// PenSurfaces — every surface ported from the pen.dev shell sandbox, hosted once from shell.qml. Each one exists only
// while the SYS.CFG > LOOK key that asks for it is set (modules/customizer/pen), so a plain classic setup builds none.
Scope {
    id: root
    function toggleReactor() { ReactorState.toggle(Hyprland.focusedMonitor?.name || "") }   // `reactor` IPC
    // an image picked in the wallpaper switcher replaces a look's procedural background (otherwise it would never show)
    property string _lastWall: ""
    Connections {
        target: WallpaperService
        function onCurrentChanged() {
            const was = root._lastWall
            root._lastWall = WallpaperService.current
            if (was !== "" && WallpaperService.current !== "" && WallpaperService.current !== was && (ShellState.layout.wallProcedural || "") !== "")
                ShellState.set("layout", "wallProcedural", "")
        }
    }
    // looks removed in the pen trim: a saved state that still names one falls back to the classic bar, so it never
    // starts with no bar at all (the classic top bar is hidden while a themed style is set)
    readonly property var removedStyles: ["daybreak"]
    function dropRemovedLooks() {
        const L = ShellState.layout || {}
        // the Neon Noir rail became classic-bar modules (title, glitch clock, sector tabs): its look carries them over
        if (L.barStyle === "cyber") { ShellState.applyPreset("neon-noir"); return }
        if (L.skin === "cyber") ShellState.set("layout", "skin", "none")
        if (root.removedStyles.indexOf(L.barStyle) >= 0) {
            ShellState.set("layout", "barStyle", "classic")
            ShellState.set("layout", "bars.top.enabled", true)
        }
        if (root.removedStyles.indexOf(L.skin) >= 0) ShellState.set("layout", "skin", "none")
        // only the Faultline procedural wallpaper is left: any other saved style falls back to the image wallpaper
        if ((L.wallProcedural || "") !== "" && !Catalog.resolve(L.wallProcedural, null)) ShellState.set("layout", "wallProcedural", "")
    }
    Component.onCompleted: { root._lastWall = WallpaperService.current; root.dropRemovedLooks() }
    LazyLoader {
        active: (ShellState.layout.wallProcedural || "") !== ""
        Variants { model: Quickshell.screens; ProceduralWallpaper {} }
    }
    LazyLoader {
        active: ShellState.layout.barStyle === "relay"
        Variants { model: Quickshell.screens; RelayBar {} }
    }
    // the Faultline bar and its event rail (modules/daybreak); NotifHistory steps aside for it
    readonly property bool dayInbox: ShellState.layout.barStyle === "faultline" || ShellState.layout.skin === "faultline"
    LazyLoader {
        active: ShellState.layout.barStyle === "faultline"
        Variants { model: Quickshell.screens; DaybreakBar {} }
    }
    LazyLoader {
        active: root.dayInbox
        Variants { model: Quickshell.screens; DaybreakInbox {} }
    }
    LazyLoader {
        active: (ShellState.layout.reactor || {}).enabled === true
        Variants { model: Quickshell.screens; CornerReactor {} }
    }
    FaultlineBorders {}         // the Faultline look is borderless shell-wide; borders come back when it is off
    WorkspaceOverview {}        // Super+W / `workspaces` (the index switcher was removed with the pen trim)
    ControlHub {}               // full-screen Control Hub, shown only while Ui.controlHubOpen (modules/hub)
}
