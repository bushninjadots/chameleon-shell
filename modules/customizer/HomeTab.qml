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
    readonly property string frameOnMode: {                        // keep a look preset's frame shape; only invent hairline when nothing is stored
        const fc = (ShellState.geometry || {}).frame || {}, wf = (ShellState.geometry || {}).windowFocus || {}
        return [fc.activeFrameMode, wf.mode, fc.unfocusedFrameMode].find(m => m && m !== "none") || "hairline"
    }
    // the switch writes "none" to all three when it goes off, so the shape has to be remembered here for the
    // on → off → on cycle a user actually performs (session-scoped; applying the look again restores it for good)
    property string frameMemory: "hairline"
    readonly property bool visOn: ["top", "bottom"].some(bid => {   // a dormant bar's modules are not on screen
        const bar = ShellState.bar(bid)
        if (bar.enabled === false || (bid === "bottom" && (bar.mode || "off") === "off")) return false
        return ["left", "center", "right"].some(sec => (bar[sec] || []).indexOf("visualizer") !== -1)
    })

    Layout.fillWidth: true
    spacing: 16

    // the visualiser lives in a bar section list; ON puts it in the top bar's centre, OFF clears it everywhere
    function setVisualizer(on) {
        for (const bid of ["top", "bottom"]) {
            const bar = ShellState.bar(bid)
            for (const sec of ["left", "center", "right"]) {
                const arr = (bar[sec] || []).filter(k => k !== "visualizer")
                if (on && bid === "top" && sec === "center") arr.push("visualizer")
                if (JSON.stringify(arr) !== JSON.stringify(bar[sec] || [])) ShellState.set("layout", "bars." + bid + "." + sec, arr)
            }
        }
    }

    LooksGallery { ctx: root.ctx }

    ContextProfileCard {}

    CustomizerCard {
        title: "Wallpaper"
        description: "Your colours come from the wallpaper. Choose an image, or draw a procedural one from a seed in DESKTOP › WALLPAPER."
        badge: root.procedural ? "PROCEDURAL · " + root.procedural.toUpperCase()
             : WallpaperService.current ? WallpaperService.current.split("/").pop().toUpperCase() : ""
        RowLayout {
            Layout.fillWidth: true; spacing: 4
            CustomizerChoice { text: "CHOOSE IMAGE"; hint: "Open the wallpaper picker (change effects are under Options there)"; onPicked: { Ui.settingsOpen = false; Ui.wallpaperOpen = true } }
            CustomizerChoice { text: "PROCEDURAL ›"; hint: "Style, seed, hue and bands in DESKTOP › WALLPAPER"; active: root.procedural !== ""; onPicked: root.ctx.jumpTo("desktop", "wallpaper") }
        }
    }

    CustomizerCard {
        title: "Quick switches"
        description: "The things you change most. Each writes the same setting as its full control; long press one to open it."
        GridLayout {
            Layout.fillWidth: true; columns: width < 420 ? 1 : 2; rowSpacing: 4; columnSpacing: 8
            QuickSwitch { ctx: root.ctx; label: "Desk pet"; tab: "desktop"; section: "dock"
                checked: (ShellState.hud.pet || {}).enabled === true
                onToggled: on => ShellState.set("hud", "pet.enabled", on) }
            QuickSwitch { ctx: root.ctx; label: "Blur"; tab: "windows"; section: "look"
                checked: Hypr.blurEnabled
                onToggled: on => Hypr.setBlur(on) }
            QuickSwitch { ctx: root.ctx; label: "Screen frame"; tab: "windows"; section: "frames"
                checked: ShellState.bezelWidth > 0
                onToggled: on => root.ctx.setScreenFrame(on)
                resetAction: () => root.ctx.setScreenFrame(false)
                resetOffered: ShellState.bezelWidth > 0 }
            QuickSwitch { ctx: root.ctx; label: "Window frames"; tab: "windows"; section: "frames"
                checked: root.frameMode !== "none" || (((ShellState.geometry.frame || {}).unfocusedFrameMode || "none") !== "none")
                onToggled: on => {
                    if (!on) {
                        if (root.frameOnMode !== "hairline") root.frameMemory = root.frameOnMode
                        ShellState.set("geometry", "frame.activeFrameMode", "none")
                        ShellState.set("geometry", "windowFocus.mode", "none")
                        ShellState.set("geometry", "frame.unfocusedFrameMode", "none")
                        return
                    }
                    const m = root.frameMode !== "none" ? root.frameOnMode : root.frameMemory
                    ShellState.set("geometry", "frame.activeFrameMode", m)
                    ShellState.set("geometry", "windowFocus.mode", m)
                    ShellState.set("geometry", "frame.unfocusedFrameMode", m)
                }
                resetAction: () => {
                    ShellState.set("geometry", "frame.activeFrameMode", "none")
                    ShellState.set("geometry", "windowFocus.mode", "none")
                    ShellState.set("geometry", "frame.unfocusedFrameMode", "none")
                }
                resetOffered: root.frameMode !== "none" || (((ShellState.geometry.frame || {}).unfocusedFrameMode || "none") !== "none") }
            QuickSwitch { ctx: root.ctx; label: "Visualiser"; tab: "bar"; section: "visualiser"
                visible: root.classicBar                 // a module of the classic bar; themed bars have their own
                checked: root.visOn
                onToggled: on => root.setVisualizer(on)
                resetAction: () => root.setVisualizer(false)
                resetOffered: root.visOn }
            QuickSwitch { ctx: root.ctx; label: "Reduced motion"; tab: "look"; section: "motion"
                checked: Theme.reducedMotion
                onToggled: on => ShellState.set("theme", "reducedMotion", on) }
            QuickSwitch { ctx: root.ctx; label: "Window ink"; tab: "look"; section: "motion"
                checked: (ShellState.theme || {}).windowInk !== false
                onToggled: on => ShellState.set("theme", "windowInk", on) }
            QuickSwitch { ctx: root.ctx; label: "Inkform launcher"; tab: "panels"; section: "launcher"
                checked: ((ShellState.layout || {}).launcherStyle || "inkform") === "inkform"
                onToggled: on => ShellState.set("layout", "launcherStyle", on ? "inkform" : "classic") }
            QuickSwitch { ctx: root.ctx; label: "Inkplate darkroom"; tab: "desktop"; section: "wallpaper"
                checked: ((ShellState.layout || {}).wallpaperStyle || "inkplate") === "inkplate"
                onToggled: on => ShellState.set("layout", "wallpaperStyle", on ? "inkplate" : "classic") }
            QuickSwitch { ctx: root.ctx; label: "Top bar"; tab: "bar"; section: "layout"
                visible: root.classicBar                 // a themed style replaces the classic top bar
                checked: root.ctx.bar().enabled !== false
                onToggled: on => on ? root.ctx.setBar("enabled", true)
                                    : root.ctx.risky("Top bar hidden", () => root.ctx.setBar("enabled", false)) }
        }
    }
}
