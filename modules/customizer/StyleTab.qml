pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import qs.modules.customizer.pen

// StyleTab — SYS.CFG › STYLE (was LOOK): COLOUR · SHAPE · GLASS · MOTION · DESKTOP, one section at a time.
// Test events and tokens JSON live in SYSTEM › TOOLS. Every write keeps its ctx.risky path.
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
        options: [ { v: "colour", t: "COLOUR" }, { v: "shape", t: "SHAPE" },
                   { v: "motion", t: "MOTION" }, { v: "desktop", t: "DESKTOP" } ]
    }

    SettingsSection {
        ctx: styleTab.ctx; tabId: "look"; settingsSection: "colour"; chips: chips
        ThemeTab     { ctx: styleTab.ctx }
    }
    SettingsSection {
        ctx: styleTab.ctx; tabId: "look"; settingsSection: "shape"; chips: chips
        GeometryTab  { ctx: styleTab.ctx }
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
                label: qsTr("Launcher style")
                settingFile: "layout"
                settingPath: "launcherStyle"
                options: [ { v: "classic", t: "CLASSIC" }, { v: "inkform", t: "INKFORM" } ]
                current: (ShellState.layout || {}).launcherStyle || "inkform"
                onChose: v => ShellState.set("layout", "launcherStyle", v)
            }
            CustomizerLabel {
                Layout.fillWidth: true; wrapMode: Text.Wrap
                text: qsTr("Automatically register executable AppImages (optional)")
                color: Theme.textSecondary; font.pixelSize: Theme.sizeRead
            }
            CustomizerPicker {
                label: qsTr("Retry failed translations with MyMemory")
                settingFile: "layout"; settingPath: "translationMyMemory"
                options: [{ v: false, t: qsTr("OFF") }, { v: true, t: qsTr("ON") }]
                current: ShellState.layout.translationMyMemory === true
                onChose: v => ShellState.set("layout", "translationMyMemory", v === true)
            }
            CustomizerPicker {
                label: qsTr("AppImage registration")
                settingFile: "layout"
                settingPath: "appImageAutoRegister"
                options: [ { v: false, t: "OFF", hint: "Do not automatically register local AppImages" }, { v: true, t: "ON", hint: "Register already executable AppImages from application folders" } ]
                current: (ShellState.layout || {}).appImageAutoRegister === true
                onChose: v => ShellState.set("layout", "appImageAutoRegister", v === true)
            }
            CustomizerLabel {
                visible: (ShellState.layout || {}).appImageAutoRegister === true && AppCatalog.appImageSyncStatus.length > 0
                Layout.fillWidth: true; wrapMode: Text.Wrap
                text: AppCatalog.appImageSyncStatus; color: Theme.textSecondary; font.pixelSize: Math.max(11, Theme.sizeRead)
            }
            CustomizerLabel {
                visible: ((ShellState.layout || {}).launcherStyle || "inkform") !== "inkform"
                Layout.fillWidth: true; wrapMode: Text.Wrap
                text: qsTr("Silk is available with Inkform only; your saved selection is retained.")
                color: Theme.textSecondary; font.pixelSize: Math.max(11, Theme.sizeRead)
            }
            CustomizerPicker {
                visible: true
                unavailableReason: ((ShellState.layout || {}).launcherStyle || "inkform") === "inkform" ? "" : qsTr("Choose the Inkform launcher to enable Silk.")
                label: qsTr("Silk backdrop")
                settingFile: "layout"
                settingPath: "launcherSilk"
                options: [ { v: "off", t: "OFF" }, { v: "on", t: "SILK" }, { v: "music", t: "SILK + MUSIC" } ]
                current: (ShellState.layout || {}).launcherSilk || "on"
                onChose: v => ShellState.set("layout", "launcherSilk", v)
            }
        }
        CustomizerCard {
            id: wpCard
            title: "Wallpaper picker"
            readonly property string pickerNow: (ShellState.layout || {}).wallpaperPicker || "skwd"
            badge: pickerNow === "chameleon" ? ("CHAMELEON · " + String((ShellState.layout || {}).wallpaperStyle || "inkplate").toUpperCase()) : "SKWD-WALL"
            description: "Choose what opens from Super+W and Chameleon’s wallpaper buttons."
            CustomizerPicker {
                label: qsTr("Wallpaper picker")
                settingFile: "layout"
                settingPath: "wallpaperPicker"
                options: [ { v: "skwd", t: "SKWD-WALL" }, { v: "chameleon", t: "CHAMELEON" } ]
                current: wpCard.pickerNow
                onChose: v => ShellState.set("layout", "wallpaperPicker", v)
            }
            CustomizerLabel {
                visible: wpCard.pickerNow !== "chameleon" || ((ShellState.layout || {}).wallpaperStyle || "inkplate") !== "inkplate"
                Layout.fillWidth: true; wrapMode: Text.Wrap
                text: wpCard.pickerNow !== "chameleon" ? qsTr("Chameleon-specific options require the Chameleon picker.") : qsTr("Browser layouts require Inkplate.")
                color: Theme.textSecondary; font.pixelSize: Math.max(11, Theme.sizeRead)
            }
            CustomizerPicker {
                visible: true
                unavailableReason: wpCard.pickerNow === "chameleon" ? "" : qsTr("Choose the Chameleon wallpaper picker first.")
                label: qsTr("Wallpaper style")
                settingFile: "layout"
                settingPath: "wallpaperStyle"
                options: [ { v: "classic", t: "CLASSIC" }, { v: "inkplate", t: "INKPLATE" } ]
                current: (ShellState.layout || {}).wallpaperStyle || "inkplate"
                onChose: v => ShellState.set("layout", "wallpaperStyle", v)
            }
            CustomizerPicker {
                visible: true
                unavailableReason: wpCard.pickerNow !== "chameleon" ? qsTr("Choose the Chameleon wallpaper picker first.") : ((ShellState.layout || {}).wallpaperStyle || "inkplate") !== "inkplate" ? qsTr("Choose Inkplate to customize its browser layout.") : ""
                label: qsTr("Browser layout")
                settingFile: "layout"
                settingPath: "wallView"
                options: [
                    { v: "darkroom", t: "DARKROOM" }, { v: "slices", t: "SLICES" },
                    { v: "depth", t: "DEPTH" }, { v: "hex", t: "HEX" },
                    { v: "wall", t: "WALL" }, { v: "sandy", t: "SANDY" },
                    { v: "hand", t: "HAND" }, { v: "collection", t: "COLLECTION" }
                ]
                current: (ShellState.layout || {}).wallView || "darkroom"
                onChose: v => ShellState.set("layout", "wallView", v)
            }
        }
        CustomizerCard {
            // Backdrop and resting glyph are independent of Arrival reactions.
            title: "Flowy ink backdrop"
            badge: String((ShellState.layout || {}).inkBackdrop || "ribbons").toUpperCase()
            description: "GPU living-ink shader behind Control Center, Notes, Search, Setups, and Overview."
            CustomizerFlowPicker {
                label: qsTr("Flowy ink backdrop")
                settingFile: "layout"
                settingPath: "inkBackdrop"
                options: [
                    { v: "ribbons",  t: "RIBBONS",  hint: "Four twisting stippled silk ribbons" },
                    { v: "sea",      t: "SEA",      hint: "Perspective dot ocean under horizon stars" },
                    { v: "threads",  t: "THREADS",  hint: "Combed dotted wind streams" },
                    { v: "aurora",   t: "AURORA",   hint: "Curtains of northern light filaments" },
                    { v: "contours", t: "CONTOURS", hint: "Breathing topographic liquid-ink isolines" },
                    { v: "vortex",   t: "CURRENTS", hint: "Domain-warped calligraphy eddies & motes" },
                    { v: "off",      t: "OFF",      hint: "Clean smoked glass with zero backdrop motion" }
                ]
                current: (ShellState.layout || {}).inkBackdrop || "ribbons"
                onChose: v => ShellState.set("layout", "inkBackdrop", v)
            }
            CustomizerPicker {
                label: qsTr("Pointer particles")
                settingFile: "layout"
                settingPath: "pointerInk"
                options: [
                    { v: "off", t: "OFF", hint: "No trailing pointer dust" },
                    { v: "subtle", t: "SUBTLE", hint: "Delicate whisper trail on hover & sweeps" },
                    { v: "lively", t: "LIVELY", hint: "Richer calligraphy wake & stronger shader parting" }
                ]
                current: (ShellState.layout || {}).pointerInk || "subtle"
                onChose: v => ShellState.set("layout", "pointerInk", v)
            }
            CustomizerFlowPicker {
                label: qsTr("Living glyph shape")
                settingFile: "layout"
                settingPath: "inkGlyph"
                options: [
                    { v: "morph", t: "MORPH", hint: "Blend between all eleven forms" },
                    { v: "crescent", t: "CRESCENT", hint: "Wide open crescent with fine tips" },
                    { v: "halo", t: "HALO", hint: "Closed ink ring" },
                    { v: "eclipse", t: "ECLIPSE", hint: "Opposing arcs on offset orbits" },
                    { v: "trilobe", t: "TRILOBE", hint: "Three rounded lobes" },
                    { v: "spiral", t: "SPIRAL", hint: "Two-turn brush spiral" },
                    { v: "fracture", t: "FRACTURE", hint: "Seven broken ink arcs" },
                    { v: "bloom", t: "BLOOM", hint: "Nine swept petals" },
                    { v: "vortex", t: "VORTEX", hint: "Three curling blades" },
                    { v: "binary", t: "BINARY", hint: "Interlocked elliptical rings" },
                    { v: "logogram", t: "LOGOGRAM", hint: "Forked brush mark inside a broken seal" },
                    { v: "nebula", t: "NEBULA", hint: "Broken belt of drifting ink grains" }
                ]
                current: (ShellState.layout || {}).inkGlyph || "morph"
                onChose: v => ShellState.set("layout", "inkGlyph", v)
            }
        }
        ArrivalCard {}
        CustomizerCard {
            title: "Control center"
            badge: ControlCenterService.style.toUpperCase()
                + (ControlCenterService.style === "monolith" ? " · " + ControlCenterService.orbMode.toUpperCase() : "")
            description: "Switch between the frameless Arrival Inkform Monolith and the 3-bay customizable card grid."
            CustomizerPicker {
                label: qsTr("Control center style")
                options: [ { v: "monolith", t: "MONOLITH" }, { v: "grid", t: "GRID" } ]
                current: ControlCenterService.style
                onChose: v => ControlCenterService.setStyle(v)
            }
            CustomizerPicker {
                visible: ControlCenterService.style === "monolith"
                label: qsTr("Monolith orb focus")
                options: [ { v: "auto", t: "AUTO" }, { v: "media", t: "MEDIA" }, { v: "clock", t: "CLOCK" } ]
                current: ControlCenterService.orbMode
                onChose: v => ControlCenterService.setOrbMode(v)
            }
        }
        CustomizerCard {
            title: "Desk pet"
            badge: ((ShellState.hud.pet || {}).enabled === true) ? "ON" : "OFF"
            description: "Cham reacts to your vitals, music and window focus in the bottom-right corner."
            TacticalToggle {
                settingsRow: true
                label: qsTr("Desk pet")
                checked: (ShellState.hud.pet || {}).enabled === true
                onToggled: on => ShellState.set("hud", "pet.enabled", on)
            }
        }
        CustomizerCard {
            title: "App dock"
            badge: ((ShellState.layout.appDock || {}).enabled === true) ? "ON" : "OFF"
            description: "Floating bottom launcher dock combining pinned apps and running windows."
            TacticalToggle {
                settingsRow: true
                label: qsTr("Enable app dock")
                checked: (ShellState.layout.appDock || {}).enabled === true
                onToggled: on => ShellState.set("layout", "appDock.enabled", on)
            }
            TacticalToggle {
                settingsRow: true
                label: qsTr("Auto-hide dock")
                checked: (ShellState.layout.appDock || {}).autoHide !== false
                onToggled: on => ShellState.set("layout", "appDock.autoHide", on)
            }
            TacticalToggle {
                settingsRow: true
                label: qsTr("Hover magnification")
                checked: (ShellState.layout.appDock || {}).magnification !== false
                onToggled: on => ShellState.set("layout", "appDock.magnification", on)
            }
        }
        CustomizerCard {
            id: desktopCard
            readonly property var firstWidget: WidgetLayoutService.widgetsFor(WidgetLayoutService.focusedOutput)[0] || null
            title: "Desktop widgets"
            badge: WidgetLayoutService.widgetsFor(WidgetLayoutService.focusedOutput).length > 0
                ? (WidgetLayoutService.widgetsFor(WidgetLayoutService.focusedOutput).length + " ON")
                : "OFF"
            description: "Matugen-adaptive clocks and live cards pinned to your desktop."
            TacticalToggle {
                settingsRow: true
                settingFile: "hud"
                settingPath: "codingWidgetsAuto"
                label: qsTr("Coding profile widgets")
                checked: ShellState.hud ? ShellState.hud.codingWidgetsAuto !== false : true
                onToggled: on => ShellState.set("hud", "codingWidgetsAuto", on)
            }
            TacticalToggle {
                settingsRow: true
                settingFile: "layout"
                settingPath: "contextAutoPower"
                label: qsTr("Auto power profile")
                checked: (ShellState.layout || {}).contextAutoPower === true
                onToggled: on => ShellState.set("layout", "contextAutoPower", on)
            }
            TacticalToggle {
                settingsRow: true
                // units-check: allow transient edit-mode toggle
                label: qsTr("Edit desktop widgets")
                checked: WidgetLayoutService.editMode
                onToggled: on => WidgetLayoutService.editMode = on
            }
            CustomizerPicker {
                // units-check: allow per-monitor desktop widget array helper
                label: qsTr("Clock layout")
                options: [
                    { v: "orb", t: "ORB" }, { v: "editorial", t: "POSTER" },
                    { v: "analog", t: "ANALOG" }, { v: "split", t: "SPLIT" },
                    { v: "dotmatrix", t: "DOTS" }, { v: "vertical", t: "PILLAR" }
                ]
                current: WidgetLayoutService.focusedClock ? (WidgetLayoutService.focusedClock.style || "orb") : ""
                onChose: v => WidgetLayoutService.setFocusedClockStyle(v)
            }
            CustomizerPicker {
                // units-check: allow per-monitor desktop widget array helper
                label: qsTr("Visualiser style")
                options: [
                    { v: "radial", t: "HALO" }, { v: "horizon", t: "HORIZON" },
                    { v: "strands", t: "STRANDS" }, { v: "waves", t: "WAVES" },
                    { v: "bars", t: "BARS" }, { v: "mirror", t: "MIRROR" },
                    { v: "led", t: "LED" }, { v: "spikes", t: "SPIKES" },
                    { v: "dots", t: "DOTS" }, { v: "scope", t: "SCOPE" }
                ]
                current: WidgetLayoutService.focusedVis ? (WidgetLayoutService.focusedVis.style || "horizon") : ""
                onChose: v => WidgetLayoutService.setFocusedVisStyle(v)
            }
            CustomizerPicker {
                // units-check: allow per-monitor desktop widget array helper
                label: qsTr("Widget surface")
                options: [
                    { v: "tinted", t: "MATUGEN" }, { v: "glass", t: "GLASS" },
                    { v: "solid", t: "SOLID" }, { v: "frameless", t: "NONE" }
                ]
                current: desktopCard.firstWidget ? (desktopCard.firstWidget.fill || "tinted") : ""
                onChose: v => WidgetLayoutService.setFocusedFill(v)
            }
            CustomizerPicker {
                // units-check: allow per-monitor desktop widget array helper
                label: qsTr("Matugen tone")
                options: [ { v: "prism", t: "PRISM" }, { v: "signal", t: "SIGNAL" }, { v: "mono", t: "MONO" } ]
                current: desktopCard.firstWidget ? (desktopCard.firstWidget.tone || "prism") : ""
                onChose: v => WidgetLayoutService.setFocusedTone(v)
            }
            CustomizerPicker {
                // units-check: allow per-monitor desktop widget array helper
                label: qsTr("Layout preset")
                options: [
                    { v: "minimal", t: "MINIMAL" }, { v: "creator", t: "CREATOR" },
                    { v: "cockpit", t: "COCKPIT" }, { v: "coding", t: "CODING" }, { v: "clear", t: "CLEAR" }
                ]
                current: ""
                onChose: v => v === "clear" ? WidgetLayoutService.clearFocused() : WidgetLayoutService.applyFocusedPreset(v)
            }
        }
        CustomizerCard {
            title: "Workspace overview ink"
            badge: String((ShellState.layout || {}).overviewInk || "full").toUpperCase()
            description: "Living-ink particles, spine tendrils, drag tethers, and pointer wake in the Super+Tab workspace overview."
            CustomizerPicker {
                label: qsTr("Overview ink")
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
