pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// HomeTab — the first page of SYS.CFG: presets, wallpaper and the switches people actually flip, each showing its
// current value (settings UX: frequency first, plain labels, visible status). Everything else lives in the other
// tabs; nothing here is only here.
ColumnLayout {
    id: root
    required property var ctx
    readonly property string settingsTab: "home"
    readonly property var bz: (ShellState.geometry || {}).bezel || {}
    readonly property string frameMode: {
        const fc = (ShellState.geometry || {}).frame || {}, wf = (ShellState.geometry || {}).windowFocus || {}
        return fc.activeFrameMode || (wf.mode === "clamps" ? "brackets" : (wf.mode || "hairline"))
    }
    readonly property var hudIds: Object.keys((ShellState.hud || {}).frames || {})
    readonly property int hudShown: root.hudIds.filter(k => ((ShellState.hud.frames || {})[k] || {}).visible === true).length
    readonly property bool visOn: ["left", "center", "right"].some(sec => (root.ctx.bar()[sec] || []).indexOf("visualizer") !== -1)

    Layout.fillWidth: true
    spacing: 16

    SettingsPresets { onPreview: (n, l) => root.ctx.previewPreset(n, l) }

    CustomizerCard {
        title: "Wallpaper"
        description: "Your colours come from the wallpaper."
        badge: WallpaperService.current ? WallpaperService.current.split("/").pop().toUpperCase() : ""
        RowLayout {
            Layout.fillWidth: true; spacing: 4
            CustomizerChoice { text: "CHOOSE WALLPAPER"; hint: "Open the wallpaper picker"; onPicked: { Ui.settingsOpen = false; Ui.wallpaperOpen = true } }
            CustomizerChoice { text: "EDIT BAR LAYOUT"; hint: "Drag modules between bar sections"; active: Ui.editMode; onPicked: Ui.editMode = !Ui.editMode }
        }
    }

    CustomizerCard {
        title: "Quick switches"
        description: "The things you change most. Every switch is also in its own tab, with more options."
        GridLayout {
            Layout.fillWidth: true; columns: 2; rowSpacing: 4; columnSpacing: 8
            TacticalToggle { settingsRow: true; Layout.fillWidth: true; label: "Desk pet"
                checked: (ShellState.hud.pet || {}).enabled === true
                onToggled: on => ShellState.set("hud", "pet.enabled", on) }
            TacticalToggle { settingsRow: true; Layout.fillWidth: true; label: "Blur"
                checked: Hypr.blurEnabled
                onToggled: on => Hypr.setBlur(on) }
            TacticalToggle { settingsRow: true; Layout.fillWidth: true; label: "Screen frame"
                checked: root.bz.enabled === true && (root.bz.mode || "off") !== "off"
                onToggled: on => {
                    const seed = !(Number(root.bz.width) > 0)
                    ShellState.set("geometry", "bezel.mode", on ? (root.bz.mode && root.bz.mode !== "off" ? root.bz.mode : "hairline") : "off")
                    ShellState.set("geometry", "bezel.enabled", on)
                    if (on && seed) ShellState.set("geometry", "bezel.width", 8)
                } }
            TacticalToggle { settingsRow: true; Layout.fillWidth: true; label: "Window frames"
                checked: root.frameMode !== "none"
                onToggled: on => {
                    ShellState.set("geometry", "frame.activeFrameMode", on ? "hairline" : "none")
                    ShellState.set("geometry", "windowFocus.mode", on ? "hairline" : "none")
                } }
            TacticalToggle { settingsRow: true; Layout.fillWidth: true; label: "Visualiser"
                checked: root.visOn
                onToggled: on => {
                    for (const sec of ["left", "center", "right"]) {
                        const arr = (root.ctx.bar()[sec] || []).filter(k => k !== "visualizer")
                        if (on && sec === "center") arr.push("visualizer")
                        root.ctx.setBar(sec, arr)
                    }
                } }
            TacticalToggle { settingsRow: true; Layout.fillWidth: true; label: "HUD widgets"
                labelOn: root.hudShown + "/" + root.hudIds.length
                checked: root.hudShown > 0
                onToggled: on => { for (const id of root.hudIds) ShellState.set("hud", "frames." + id + ".visible", on) } }
            TacticalToggle { settingsRow: true; Layout.fillWidth: true; label: "Reduced motion"
                checked: Theme.reducedMotion
                onToggled: on => ShellState.set("theme", "reducedMotion", on) }
            TacticalToggle { settingsRow: true; Layout.fillWidth: true; label: "Top bar"
                checked: root.ctx.bar().enabled !== false
                onToggled: on => on ? root.ctx.setBar("enabled", true)
                                    : root.ctx.risky("Top bar hidden", () => root.ctx.setBar("enabled", false)) }
        }
    }
}
