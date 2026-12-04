pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.customizer.pen

// StyleTab — SYS.CFG › STYLE (was LOOK): COLOUR · SHAPE · GLASS · MOTION · DESKTOP, one section at a time.
// LAB (test events, tokens JSON) shows with ADVANCED until the SYSTEM tab lands. Every write keeps its ctx.risky path.
ColumnLayout {
    id: styleTab
    required property var ctx
    readonly property string settingsTab: "look"
    Layout.fillWidth: true
    spacing: 16

    SectionChips {
        id: chips
        ctx: styleTab.ctx
        tabId: "look"
        options: [ { v: "colour", t: "COLOUR" }, { v: "shape", t: "SHAPE" }, { v: "glass", t: "GLASS" },
                   { v: "motion", t: "MOTION" }, { v: "desktop", t: "DESKTOP" } ]
                 .concat(Ui.settingsAdvanced ? [ { v: "lab", t: "LAB" } ] : [])
    }

    SettingsSection {
        ctx: styleTab.ctx; tabId: "look"; settingsSection: "colour"; chips: chips
        ThemeTab     { ctx: styleTab.ctx }
        PenLooksCard { ctx: styleTab.ctx }
    }
    SettingsSection {
        ctx: styleTab.ctx; tabId: "look"; settingsSection: "shape"; chips: chips
        GeometryTab { ctx: styleTab.ctx }
    }
    SettingsSection {
        ctx: styleTab.ctx; tabId: "look"; settingsSection: "glass"; chips: chips
        DecalsFxCard { tab: styleTab }
    }
    SettingsSection {
        ctx: styleTab.ctx; tabId: "look"; settingsSection: "motion"; chips: chips
        PenMotionCard { ctx: styleTab.ctx }
    }
    SettingsSection {
        ctx: styleTab.ctx; tabId: "look"; settingsSection: "desktop"; chips: chips
        PenShellCard { ctx: styleTab.ctx }
        PenWallCard  { ctx: styleTab.ctx }
    }
    SettingsSection {
        ctx: styleTab.ctx; tabId: "look"; settingsSection: "lab"; chips: chips
        PenEventsCard { ctx: styleTab.ctx }
        PenTokensCard { ctx: styleTab.ctx }
    }
}
