pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services

// WindowsTab — SYS.CFG › WINDOWS, always visible: FRAME (screen frame + window frames, FramesTab) · LAYOUT (scrolling,
// dwindle/master, per-workspace layouts, window actions) · EFFECTS (gaps, rounding, blur, shadow, borders), one at a time.
ColumnLayout {
    id: winTab
    required property var ctx
    readonly property string settingsTab: "windows"
    Layout.fillWidth: true
    spacing: Theme.spaceXl

    SectionChips {
        id: chips
        ctx: winTab.ctx
        tabId: "windows"
        options: [ { v: "frame", t: "FRAME" }, { v: "layout", t: "LAYOUT" }, { v: "effects", t: "EFFECTS" } ]
    }
    SettingsSection {
        ctx: winTab.ctx; tabId: "windows"; settingsSection: "frame"; chips: chips
        FramesTab { ctx: winTab.ctx }
    }
    HyprTab { ctx: winTab.ctx; chips: chips }
}
