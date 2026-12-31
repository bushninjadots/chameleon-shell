pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import qs.modules.customizer.pen
import "SettingsNav.js" as Nav

// LookTab — SYS.CFG › THEME: COLOURS & TEXT · CORNERS & GLASS · SHADOWS · MOTION · INK. How everything looks, whatever it is.
// The sections come from SettingsNav.js; every write keeps its ctx.risky path.
ColumnLayout {
    id: lookTab
    required property var ctx
    readonly property string settingsTab: "look"
    Layout.fillWidth: true
    spacing: 16

    SectionChips {
        id: chips
        ctx: lookTab.ctx
        tabId: "look"
        options: Nav.sectionsFor("look")
    }

    SettingsSection {
        ctx: lookTab.ctx; tabId: "look"; settingsSection: "colours"; chips: chips
        cards: ColumnLayout {
            spacing: 16
            ThemeTab { ctx: lookTab.ctx }
        }
    }

    SettingsSection {
        ctx: lookTab.ctx; tabId: "look"; settingsSection: "shape"; chips: chips
        cards: ColumnLayout {
            spacing: 16
            GeometryTab { ctx: lookTab.ctx }
            DecalsFxCard { tab: lookTab }
        }
    }

    SettingsSection {
        ctx: lookTab.ctx; tabId: "look"; settingsSection: "shadows"; chips: chips
        cards: ColumnLayout {
            spacing: 16
            ShadowCard {}
            ShadowLifeCard {}
            DeskStyleCard { indexed: false }        // HOME lists it
        }
    }

    SettingsSection {
        ctx: lookTab.ctx; tabId: "look"; settingsSection: "motion"; chips: chips
        cards: ColumnLayout {
            spacing: 16
            PenMotionCard { ctx: lookTab.ctx }
        }
    }

    SettingsSection {
        ctx: lookTab.ctx; tabId: "look"; settingsSection: "ink"; chips: chips
        cards: ColumnLayout {
            spacing: 16
            InkLevelCard {}
            WindowInkCard {}
            InkBackdropCard {}
            ArrivalCard {}
        }
    }
}
