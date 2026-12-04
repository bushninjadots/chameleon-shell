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
import qs.modules.desk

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
    LazyLoader {
        active: ShellState.layout.skin === "cyber" && (typeof ShellState.layout.crt !== "number" || ShellState.layout.crt > 0)   // unset = CrtOverlay's 0.55
        Variants { model: Quickshell.screens; CrtOverlay {} }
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
        active: ShellState.layout.deskHud === true
        Variants { model: Quickshell.screens; RelayDesk {} }
    }
    // plain desktop clock / date / telemetry (modules/desk); the Relay desk HUD replaces it, as in the sandbox
    LazyLoader {
        active: (ShellState.layout.deskWidgets || {}).enabled === true && ShellState.layout.deskHud !== true
        Variants { model: Quickshell.screens; DeskWidgets {} }
    }
    LazyLoader {
        active: (ShellState.layout.reactor || {}).enabled === true
        Variants { model: Quickshell.screens; CornerReactor {} }
    }
    // Super+W / `workspaces`: the miniature overview, or the typographic index (modules/overview) per layout.switcherStyle
    LazyLoader { active: (ShellState.layout.switcherStyle || "overview") !== "index"; WorkspaceOverview {} }
    LazyLoader { active: ShellState.layout.switcherStyle === "index"; WorkspaceIndex {} }
    ControlHub {}               // full-screen Control Hub, shown only while Ui.controlHubOpen (modules/hub)
}
