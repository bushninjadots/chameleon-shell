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
        cards: ColumnLayout {
            spacing: 16
            LauncherCard {}
        }
    }

    SettingsSection {
        ctx: panelsTab.ctx; tabId: "panels"; settingsSection: "control"; chips: chips
        cards: ColumnLayout {
            spacing: 16
            ControlCenterCard {}
        }
    }

    SettingsSection {
        ctx: panelsTab.ctx; tabId: "panels"; settingsSection: "music"; chips: chips
        cards: ColumnLayout {
            spacing: 16
            PlayerCard { ctx: panelsTab.ctx }
            InkwellCard { ctx: panelsTab.ctx }
            VisualsCard { ctx: panelsTab.ctx }
        }
    }

    SettingsSection {
        ctx: panelsTab.ctx; tabId: "panels"; settingsSection: "games"; chips: chips
        cards: ColumnLayout {
            spacing: 16
            GamesCard {}
        }
    }
}
