pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import "SettingsNav.js" as Nav

// WindowsTab — SYS.CFG › WINDOWS: LAYOUT (tiling engine, scrolling tape, dwindle/master, per-workspace) · LOOK (opacity,
// gaps, rounding, blur, shadow, glass, animations) · BORDERS (every line around a window). HyprTab holds the three
// sections and the Hyprland state their cards share. Sections come from SettingsNav.js.
ColumnLayout {
    id: winTab
    required property var ctx
    readonly property string settingsTab: "windows"
    Layout.fillWidth: true
    spacing: 16

    SectionChips {
        id: chips
        ctx: winTab.ctx
        tabId: "windows"
        options: Nav.sectionsFor("windows")
    }
    HyprTab { ctx: winTab.ctx; chips: chips }
}
