import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.services
import qs.modules.cyber
import qs.modules.relay
import qs.modules.reactor
import qs.modules.wallpaper
import qs.modules.overview
import qs.modules.daybreak
import qs.modules.hub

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
    Component.onCompleted: root._lastWall = WallpaperService.current
    LazyLoader {
        active: (ShellState.layout.wallProcedural || "") !== ""
        Variants { model: Quickshell.screens; ProceduralWallpaper {} }
    }
    LazyLoader {
        active: ShellState.layout.barStyle === "cyber"
        Variants { model: Quickshell.screens; CyberBar {} }
    }
    LazyLoader {
        active: ShellState.layout.barStyle === "relay"
        Variants { model: Quickshell.screens; RelayBar {} }
    }
    // Daybreak / Faultline bars and their notification drawer (modules/daybreak); NotifHistory steps aside for it
    readonly property bool dayInbox: ["daybreak", "faultline"].indexOf(ShellState.layout.barStyle) >= 0
                                     || ["daybreak", "faultline"].indexOf(ShellState.layout.skin) >= 0
    LazyLoader {
        active: ShellState.layout.barStyle === "daybreak" || ShellState.layout.barStyle === "faultline"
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
    WorkspaceOverview {}        // Super+W / `workspaces` (the index switcher was removed with the pen trim)
    ControlHub {}               // full-screen Control Hub, shown only while Ui.controlHubOpen (modules/hub)
}
