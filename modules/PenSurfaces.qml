import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.services
import qs.modules.relay
import qs.modules.inkwell
import qs.modules.visuals
import qs.modules.wallpaper
import qs.modules.overview

// PenSurfaces — every surface ported from the pen.dev shell sandbox, hosted once from shell.qml. Each one exists only
// while the SYS.CFG > LOOK key that asks for it is set (modules/customizer/pen), so a plain classic setup builds none.
Scope {
    id: root
    function toggleInkwell() { InkwellState.toggle(Hyprland.focusedMonitor?.name || "") }   // `inkwell` IPC (and `reactor`, its old name)
    function toggleVisuals() { VisualsState.toggle(Hyprland.focusedMonitor?.name || "") }  // `visuals` IPC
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
    Component.onCompleted: root._lastWall = WallpaperService.current
    RemovedLooksGuard {}        // a saved setup that names a removed look goes to the normal bar
    LazyLoader {
        active: (ShellState.layout.wallProcedural || "") !== ""
        Variants { model: Quickshell.screens; ProceduralWallpaper {} }
    }
    LazyLoader {
        active: ShellState.layout.barStyle === "relay"
        Variants { model: Quickshell.screens; RelayBar {} }
    }
    LazyLoader {
        active: InkwellState.wanted          // on in the settings, or opened by its shortcut
        Variants { model: Quickshell.screens; InkwellWindow {} }
    }
    LazyLoader { active: VisualsState.wanted; VisualsWindow {} }        // the visualiser screen, opened from Inkwell
    WorkspaceOverview {}        // Super+W / `workspaces` (the index switcher was removed with the pen trim)
    MusicSurface {}             // Inkform Music, shown only while Ui.musicOpen (`music` IPC)
}
