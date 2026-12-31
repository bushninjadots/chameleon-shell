pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import qs.modules.customizer.pen
import "SettingsNav.js" as Nav

// DesktopTab — SYS.CFG › DESKTOP: WALLPAPER · WIDGETS · DOCK, PET & ASH. Everything that lives on the wallpaper.
// The sections come from SettingsNav.js; every write keeps its ctx.risky path.
ColumnLayout {
    id: deskTab
    required property var ctx
    readonly property string settingsTab: "desktop"
    Layout.fillWidth: true
    spacing: 16

    SectionChips {
        id: chips
        ctx: deskTab.ctx
        tabId: "desktop"
        options: Nav.sectionsFor("desktop")
    }

    SettingsSection {
        ctx: deskTab.ctx; tabId: "desktop"; settingsSection: "wallpaper"; chips: chips
        cards: ColumnLayout {
            spacing: 16
            WallpaperPickerCard {}
            PenWallCard { ctx: deskTab.ctx }
        }
    }

    SettingsSection {
        ctx: deskTab.ctx; tabId: "desktop"; settingsSection: "widgets"; chips: chips
        cards: ColumnLayout {
            spacing: 16
            DesktopWidgetsCard { ctx: deskTab.ctx }
        }
    }

    SettingsSection {
        ctx: deskTab.ctx; tabId: "desktop"; settingsSection: "dock"; chips: chips
        cards: ColumnLayout {
            spacing: 16
            AppDockCard {}
            DeskPetCard {}
            SleeperCard {}
            AlbumInkCard {}
        }
    }
}
