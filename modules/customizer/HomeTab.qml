pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// HomeTab — the first page of SYS.CFG: one Looks gallery, the wallpaper, and the switches people flip most. Each
// switch writes the same key as its full control and long-presses into it; nothing here is only here.
ColumnLayout {
    id: root
    required property var ctx
    readonly property string settingsTab: "home"
    readonly property string procedural: (ShellState.layout || {}).wallProcedural || ""
    readonly property bool classicBar: (ShellState.layout.barStyle || "classic") === "classic"
    readonly property string frameMode: {
        const fc = (ShellState.geometry || {}).frame || {}, wf = (ShellState.geometry || {}).windowFocus || {}
        const m = fc.activeFrameMode || wf.mode || "hairline"
        return m === "brackets" || m === "clamps" ? "hairline" : m
    }
    readonly property bool visOn: ["top", "bottom"].some(bid => ["left", "center", "right", "top", "bottom"].some(sec => (ShellState.bar(bid)[sec] || []).indexOf("visualizer") !== -1))

    Layout.fillWidth: true
    spacing: 16

    LooksGallery { ctx: root.ctx }

    CustomizerCard {
        title: "Wallpaper"
        description: "Your colours come from the wallpaper. Choose an image, or draw a procedural one from a seed in STYLE › DESKTOP."
        badge: root.procedural ? "PROCEDURAL · " + root.procedural.toUpperCase()
             : WallpaperService.current ? WallpaperService.current.split("/").pop().toUpperCase() : ""
        RowLayout {
            Layout.fillWidth: true; spacing: 4
            CustomizerChoice { text: "CHOOSE IMAGE"; hint: "Open the wallpaper picker (switch effects: FX, or E)"; onPicked: { Ui.settingsOpen = false; Ui.wallpaperOpen = true } }
            CustomizerChoice { text: "PROCEDURAL ›"; hint: "Style, seed, hue and bands in STYLE › DESKTOP"; active: root.procedural !== ""; onPicked: root.ctx.jumpTo("look", "desktop") }
            CustomizerChoice { text: "EDIT BAR LAYOUT"; hint: "Drag modules between bar sections"; active: Ui.editMode; onPicked: Ui.editMode = !Ui.editMode }
        }
    }

    CustomizerCard {
        title: "Quick switches"
        description: "The things you change most. Each writes the same setting as its full control; long press one to open it."
        GridLayout {
            Layout.fillWidth: true; columns: 2; rowSpacing: 4; columnSpacing: 8
            QuickSwitch { ctx: root.ctx; label: "Desk pet"; tab: "look"; section: "glass"
                checked: (ShellState.hud.pet || {}).enabled === true
                onToggled: on => ShellState.set("hud", "pet.enabled", on) }
            QuickSwitch { ctx: root.ctx; label: "Blur"; tab: "windows"; section: "effects"
                checked: Hypr.blurEnabled
                onToggled: on => Hypr.setBlur(on) }
            QuickSwitch { ctx: root.ctx; label: "Screen frame"; tab: "windows"; section: "frame"
                checked: ShellState.bezelWidth > 0
                onToggled: on => root.ctx.setScreenFrame(on) }
            QuickSwitch { ctx: root.ctx; label: "Window frames"; tab: "windows"; section: "frame"
                checked: root.frameMode !== "none" || (((ShellState.geometry.frame || {}).unfocusedFrameMode || "none") !== "none")
                onToggled: on => {
                    ShellState.set("geometry", "frame.activeFrameMode", on ? "hairline" : "none")
                    ShellState.set("geometry", "windowFocus.mode", on ? "hairline" : "none")
                    ShellState.set("geometry", "frame.unfocusedFrameMode", on ? "hairline" : "none")
                } }
            QuickSwitch { ctx: root.ctx; label: "Visualiser"; tab: "bar"; section: "modules"
                visible: root.classicBar                 // a module of the classic bar; themed bars have their own
                checked: root.visOn
                onToggled: on => {
                    for (const bid of ["top", "bottom"]) {
                        const bar = ShellState.bar(bid)
                        for (const sec of ["left", "center", "right"]) {
                            const arr = (bar[sec] || []).filter(k => k !== "visualizer")
                            if (on && bid === "top" && sec === "center") arr.push("visualizer")
                            if (JSON.stringify(arr) !== JSON.stringify(bar[sec] || [])) ShellState.set("layout", "bars." + bid + "." + sec, arr)
                        }
                    }
                } }
            QuickSwitch { ctx: root.ctx; label: "Reduced motion"; tab: "look"; section: "motion"
                checked: Theme.reducedMotion
                onToggled: on => ShellState.set("theme", "reducedMotion", on) }
            QuickSwitch { ctx: root.ctx; label: "Window ink"; tab: "look"; section: "motion"
                checked: (ShellState.theme || {}).windowInk !== false
                onToggled: on => ShellState.set("theme", "windowInk", on) }
            QuickSwitch { ctx: root.ctx; label: "Inkform launcher"; tab: "look"; section: "desktop"
                checked: ((ShellState.layout || {}).launcherStyle || "inkform") === "inkform"
                onToggled: on => ShellState.set("layout", "launcherStyle", on ? "inkform" : "classic") }
            QuickSwitch { ctx: root.ctx; label: "Inkplate darkroom"; tab: "look"; section: "desktop"
                checked: ((ShellState.layout || {}).wallpaperStyle || "inkplate") === "inkplate"
                onToggled: on => ShellState.set("layout", "wallpaperStyle", on ? "inkplate" : "classic") }
            QuickSwitch { ctx: root.ctx; label: "Top bar"; tab: "bar"; section: "appearance"
                visible: root.classicBar                 // a themed style replaces the classic top bar
                checked: root.ctx.bar().enabled !== false
                onToggled: on => on ? root.ctx.setBar("enabled", true)
                                    : root.ctx.risky("Top bar hidden", () => root.ctx.setBar("enabled", false)) }
        }
    }
}
