pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.customizer.pen

// StyleTab — SYS.CFG › STYLE (was LOOK): COLOUR · SHAPE · GLASS · MOTION · DESKTOP, one section at a time.
// Test events and tokens JSON live in SYSTEM › TOOLS. Every write keeps its ctx.risky path.
ColumnLayout {
    id: styleTab
    required property var ctx
    readonly property string settingsTab: "look"
    Layout.fillWidth: true
    spacing: Theme.spaceXl

    SectionChips {
        id: chips
        ctx: styleTab.ctx
        tabId: "look"
        options: [ { v: "colour", t: "COLOUR" }, { v: "shape", t: "SHAPE" }, { v: "glass", t: "GLASS" },
                   { v: "motion", t: "MOTION" }, { v: "desktop", t: "DESKTOP" } ]
    }

    SettingsSection {
        ctx: styleTab.ctx; tabId: "look"; settingsSection: "colour"; chips: chips
        ThemeTab     { ctx: styleTab.ctx }
        CustomizerCard {
            title: "Text size"
            badge: Math.round(Theme.textScale * 100) + "%"
            description: "Scales every label in the shell together. Bars keep their height, so very long labels may shorten with an ellipsis at larger sizes."
            CustomizerPicker {
                settingFile: "theme"
                settingPath: "textScale"
                options: [ { v: 1, t: "100%" }, { v: 1.15, t: "115%" }, { v: 1.3, t: "130%" } ]
                current: Theme.textScale
                onChose: v => ShellState.set("theme", "textScale", v)
            }
        }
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
        CustomizerCard {
            title: "Launcher"
            badge: String((ShellState.layout || {}).launcherStyle || "inkform").toUpperCase()
            description: "Choose between the compact Classic list and the Inkform living-ink launcher. All apps, clipboard, commands, Lens and web actions work in both."
            CustomizerPicker {
                settingFile: "layout"
                settingPath: "launcherStyle"
                options: [ { v: "classic", t: "CLASSIC" }, { v: "inkform", t: "INKFORM" } ]
                current: (ShellState.layout || {}).launcherStyle || "inkform"
                onChose: v => ShellState.set("layout", "launcherStyle", v)
            }
        }
        CustomizerCard {
            title: "Wallpaper switcher"
            description: "Choose what opens from Super+W and Chameleon’s wallpaper buttons."
            CustomizerPicker {
                settingFile: "layout"
                settingPath: "wallpaperPicker"
                options: [ { v: "skwd", t: "SKWD-WALL" }, { v: "chameleon", t: "CHAMELEON" } ]
                current: (ShellState.layout || {}).wallpaperPicker || "skwd"
                onChose: v => ShellState.set("layout", "wallpaperPicker", v)
            }
        }
        CustomizerCard {
            title: "Chameleon picker style"
            badge: String((ShellState.layout || {}).wallpaperStyle || "inkplate").toUpperCase()
            description: "Choose between the compact Classic strip and the Inkplate Wallpaper Darkroom."
            CustomizerPicker {
                settingFile: "layout"
                settingPath: "wallpaperStyle"
                options: [ { v: "classic", t: "CLASSIC" }, { v: "inkplate", t: "INKPLATE" } ]
                current: (ShellState.layout || {}).wallpaperStyle || "inkplate"
                onChose: v => ShellState.set("layout", "wallpaperStyle", v)
            }
        }
        CustomizerCard {
            title: "Workspace overview ink"
            badge: String((ShellState.layout || {}).overviewInk || "full").toUpperCase()
            description: "Living-ink particles, spine tendrils, drag tethers, and pointer wake in the Super+Tab workspace overview."
            CustomizerPicker {
                settingFile: "layout"
                settingPath: "overviewInk"
                options: [ { v: "off", t: "OFF" }, { v: "subtle", t: "SUBTLE" }, { v: "full", t: "FULL" } ]
                current: (ShellState.layout || {}).overviewInk || "full"
                onChose: v => ShellState.set("layout", "overviewInk", v)
            }
        }
        PenShellCard { ctx: styleTab.ctx }
        PenReactorBarCard { ctx: styleTab.ctx }
        PenWallCard  { ctx: styleTab.ctx }
    }
}
