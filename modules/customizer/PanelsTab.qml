pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import qs.modules.customizer.pen
import "SettingsNav.js" as Nav

// PanelsTab — SYS.CFG › PANELS: LAUNCHER · CONTROL CENTER · MUSIC · GAMES · RADIO · NEWS. The pop-up surfaces you open on demand.
// The sections come from SettingsNav.js; every write keeps its ctx.risky path.
ColumnLayout {
    id: panelsTab
    required property var ctx
    readonly property string settingsTab: "panels"
    Layout.fillWidth: true
    spacing: 16

    SectionChips {
        id: chips
        ctx: panelsTab.ctx
        tabId: "panels"
        options: Nav.sectionsFor("panels")
    }

    SettingsSection {
        ctx: panelsTab.ctx; tabId: "panels"; settingsSection: "launcher"; chips: chips
        LauncherCard {}
    }

    SettingsSection {
        ctx: panelsTab.ctx; tabId: "panels"; settingsSection: "control"; chips: chips
        ControlCenterCard {}
    }

    SettingsSection {
        ctx: panelsTab.ctx; tabId: "panels"; settingsSection: "music"; chips: chips
        PlayerCard { ctx: panelsTab.ctx }
        InkwellCard { ctx: panelsTab.ctx }
        VisualsCard { ctx: panelsTab.ctx }
    }

    SettingsSection {
        ctx: panelsTab.ctx; tabId: "panels"; settingsSection: "games"; chips: chips
        GamesCard {}
    }

    SettingsSection {
        ctx: panelsTab.ctx; tabId: "panels"; settingsSection: "radio"; chips: chips
        RadioCard {}
    }

    SettingsSection {
        ctx: panelsTab.ctx; tabId: "panels"; settingsSection: "news"; chips: chips
        NewsCard {}
    }
}
