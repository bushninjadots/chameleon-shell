pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Hyprland
import qs.services
import qs.components

// HyprTab — Complete live Hyprland .lua configuration controller (CHAM-19).
// Controls layout engine (scrolling / dwindle / master), scrolling tape geometry & dispatchers,
// decoration/blur/shadow/animations, and per-workspace layout rules -> ~/.config/hypr/chameleon-runtime.lua.
ColumnLayout {
    id: tab
    required property var ctx
    required property var chips          // WindowsTab's SectionChips
    readonly property string settingsTab: "windows"
    Layout.fillWidth: true
    spacing: 16

    readonly property var h: ShellState.hypr || ShellState.defaultHypr
    readonly property var sc: h.scrolling || ({})
    readonly property var dw: h.dwindle || ({})
    readonly property var ma: h.master || ({})
    readonly property var de: h.decoration || ({})
    readonly property var an: h.animations || ({})
    readonly property var wl: h.workspaceLayouts || ({})
    readonly property var workspaceIds: {
        const ids = [1, 2, 3, 4, 5, 6]
        for (const ws of Hyprland.workspaces.values) if (ws.id > 0) ids.push(ws.id)
        for (const key of Object.keys(wl)) if (Number(key) > 0) ids.push(Number(key))
        return Array.from(new Set(ids)).sort((a, b) => a - b)
    }
    readonly property string liveLayout: Hypr.focusedLayout

    SettingsSection {
        ctx: tab.ctx; tabId: "windows"; settingsSection: "layout"; chips: tab.chips
        cards: ColumnLayout {
            spacing: 16
            WindowLayoutCard { tab: tab }

            ScrollingLayoutCard { tab: tab }

            DwindleMasterCard { tab: tab }

            WorkspaceLayoutsCard { tab: tab }
        }
    }

    SettingsSection {
        ctx: tab.ctx; tabId: "windows"; settingsSection: "look"; chips: tab.chips
        cards: ColumnLayout {
            spacing: 16
            WindowEffectsCard { tab: tab }

            HyprGlassCard {}

            HyprimateCard {}
        }
    }

    SettingsSection {
        ctx: tab.ctx; tabId: "windows"; settingsSection: "frames"; chips: tab.chips
        cards: ColumnLayout {
            spacing: 16
            WindowFramesCard {}

            LitEdgeCard {}

            WindowBordersCard { tab: tab }
        }
    }
}
