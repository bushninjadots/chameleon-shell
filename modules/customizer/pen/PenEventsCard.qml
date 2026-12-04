pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import qs.services
import qs.modules.customizer
import qs.modules.reactor

// PenEventsCard — the sandbox's Events tab, firing real events instead of simulated ones: notifications through
// tools/pen-test-event.sh (argument array), volume through AudioService, workspaces through Hypr, the launcher,
// overview and wallpaper picker through Ui, the Control Centre through the shell's own IPC, focus mode through DND.
CustomizerCard {
    id: card
    required property var ctx
    readonly property string tool: Quickshell.shellDir + "/tools/pen-test-event.sh"
    readonly property int wsId: Hyprland.focusedMonitor?.activeWorkspace?.id ?? 1

    function fire(id) {
        switch (id) {
        case "notify": Quickshell.execDetached([card.tool, "notify", "normal"]); break
        case "critical": Quickshell.execDetached([card.tool, "notify", "critical"]); break
        case "burst": Quickshell.execDetached([card.tool, "burst"]); break
        case "volUp": AudioService.setVolume(AudioService.volume + 0.05); break
        case "volDown": AudioService.setVolume(AudioService.volume - 0.05); break
        case "mute": AudioService.toggleMute(); break
        case "play": MprisService.togglePlay(); break
        case "wsNext": Hypr.focusWorkspace(card.wsId + 1); break
        case "wsPrev": Hypr.focusWorkspace(Math.max(1, card.wsId - 1)); break
        case "overview": Ui.workspaceOverviewOpen = !Ui.workspaceOverviewOpen; break
        case "walls": Ui.wallpaperOpen = !Ui.wallpaperOpen; break
        case "launcher": Ui.launcherMode = "apps"; Ui.launcherOpen = true; break
        case "control": Quickshell.execDetached([card.tool, "bento", Quickshell.shellDir]); break
        case "dnd": NotificationService.setDnd(!NotificationService.dnd); break
        case "night": NightLightService.setEnabled(!NightLightService.enabled); break
        case "reactorPin": ReactorState.toggle(Hyprland.focusedMonitor?.name || ""); break
        case "reactor": {
            const on = ((ShellState.layout || {}).reactor || {}).enabled !== true
            card.ctx.risky(on ? "Corner reactor on" : "Corner reactor off", () => ShellState.set("layout", "reactor.enabled", on))
            break
        }
        }
    }
    function isOn(id) {
        if (id === "dnd") return NotificationService.dnd
        if (id === "mute") return AudioService.muted
        if (id === "night") return NightLightService.enabled
        if (id === "reactorPin") return ReactorState.pinned
        if (id === "reactor") return ((ShellState.layout || {}).reactor || {}).enabled === true
        return false
    }

    title: "Events"
    open: false
    badge: "WS " + card.wsId + " · VOL " + Math.round(AudioService.volume * 100) + "%" + (NotificationService.dnd ? " · DND" : "")
    description: "Fire real shell events to test how every surface reacts. Nothing here is simulated."

    GridLayout {
        Layout.fillWidth: true
        columns: 2
        rowSpacing: 4
        columnSpacing: 4
        Repeater {
            model: [ { v: "notify", t: "NOTIFICATION", h: "Send a normal test notification" },
                     { v: "critical", t: "CRITICAL ALERT", h: "Send a critical test notification" },
                     { v: "volUp", t: "VOLUME +5", h: "Raise the output volume" },
                     { v: "volDown", t: "VOLUME −5", h: "Lower the output volume" },
                     { v: "mute", t: "MUTE", h: "Toggle output mute" },
                     { v: "play", t: "PLAY / PAUSE", h: "Toggle the active media player" },
                     { v: "wsNext", t: "NEXT WORKSPACE", h: "Focus the next workspace" },
                     { v: "wsPrev", t: "PREV WORKSPACE", h: "Focus the previous workspace" },
                     { v: "overview", t: "WORKSPACE OVERVIEW", h: "Toggle the workspace overview" },
                     { v: "walls", t: "WALLPAPER SWITCHER", h: "Toggle the wallpaper picker" },
                     { v: "launcher", t: "OPEN LAUNCHER", h: "Open the app launcher" },
                     { v: "control", t: "CONTROL CENTRE", h: "Toggle the Control Centre on the focused bar" },
                     { v: "dnd", t: "FOCUS MODE", h: "Toggle do-not-disturb" },
                     { v: "night", t: "NIGHT LIGHT", h: "Toggle the warm night-light filter" },
                     { v: "reactor", t: "CORNER REACTOR", h: "Toggle the corner reactor (auto-revert)" },
                     { v: "reactorPin", t: "PIN REACTOR", h: "Unwind the corner reactor dial on this screen" },
                     { v: "burst", t: "BURST ×4", h: "Send four notifications in a row" } ]
            CustomizerChoice {
                required property var modelData
                Layout.fillWidth: true
                text: modelData.t
                hint: modelData.h
                active: card.isOn(modelData.v)
                onPicked: card.fire(modelData.v)
            }
        }
    }
}
