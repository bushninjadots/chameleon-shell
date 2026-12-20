pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import "SettingsNav.js" as Nav

// WindowsTab — SYS.CFG › WINDOWS: LAYOUT (tiling engine, scrolling tape, dwindle/master, per-workspace) · LOOK (gaps,
// rounding, blur, shadow, opacity, borders) · FRAMES (window frames, screen frame). HyprTab hosts the Hyprland state the
// LAYOUT and LOOK cards share; FramesTab hosts the frame mode both frame cards read. Sections come from SettingsNav.js.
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
    SettingsSection {
        ctx: winTab.ctx; tabId: "windows"; settingsSection: "frames"; chips: chips
        FramesTab { ctx: winTab.ctx }
    }
    HyprTab { ctx: winTab.ctx; chips: chips; visible: chips.current !== "frames" }   // holds LAYOUT + LOOK; hidden under FRAMES so it adds no empty spacing
}
