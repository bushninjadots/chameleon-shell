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
    readonly property bool visOn: ["top", "bottom"].some(bid => ["left", "center", "right", "top", "bottom"].some(sec => (ShellState.bar(bid)[sec] || []).indexOf("visualizer") !== -1))

    Layout.fillWidth: true
    spacing: 16

    SettingsPresets { onPreview: (n, l) => root.ctx.previewPreset(n, l) }

    CustomizerCard {
        title: "Wallpaper"
        description: "Your colours come from the wallpaper. The switch effect is picked in the wallpaper picker (FX, or E)."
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
                checked: (ShellState.hypr.decoration || {}).blur_enabled === true
                onToggled: on => Hypr.setBlur(on) }
            TacticalToggle { settingsRow: true; Layout.fillWidth: true; label: "Screen frame"
                checked: root.bz.enabled === true && (root.bz.mode || "off") !== "off" && Number(root.bz.width) > 0
                onToggled: on => {
                    const seed = !(Number(root.bz.width) > 0)
                    ShellState.set("geometry", "bezel.mode", on ? (root.bz.mode && root.bz.mode !== "off" ? root.bz.mode : "hairline") : "off")
                    ShellState.set("geometry", "bezel.enabled", on)
                    if (on && seed) ShellState.set("geometry", "bezel.width", 12)
                } }
            TacticalToggle { settingsRow: true; Layout.fillWidth: true; label: "Window frames"
                checked: root.frameMode !== "none" || (((ShellState.geometry.frame || {}).unfocusedFrameMode || "none") !== "none")
                onToggled: on => {
                    ShellState.set("geometry", "frame.activeFrameMode", on ? "hairline" : "none")
                    ShellState.set("geometry", "windowFocus.mode", on ? "hairline" : "none")
                    ShellState.set("geometry", "frame.unfocusedFrameMode", on ? "hairline" : "none")
                } }
            TacticalToggle { settingsRow: true; Layout.fillWidth: true; label: "Visualiser"
                checked: root.visOn
                onToggled: on => {
                    for (const bid of ["top", "bottom"]) {
                        const bar = ShellState.bar(bid)
                        const secs = (bid === "top" || bid === "bottom") ? ["left", "center", "right"] : ["top", "center", "bottom"]
                        for (const sec of secs) {
                            const arr = (bar[sec] || []).filter(k => k !== "visualizer")
                            if (on && bid === "top" && sec === "center") arr.push("visualizer")
                            if (JSON.stringify(arr) !== JSON.stringify(bar[sec] || [])) ShellState.set("layout", "bars." + bid + "." + sec, arr)
                        }
                    }
                } }
            TacticalToggle { settingsRow: true; Layout.fillWidth: true; label: "Reduced motion"
                checked: Theme.reducedMotion
                onToggled: on => ShellState.set("theme", "reducedMotion", on) }
            TacticalToggle { settingsRow: true; Layout.fillWidth: true; label: "Top bar"
                checked: root.ctx.bar().enabled !== false
                onToggled: on => on ? root.ctx.setBar("enabled", true)
                                    : root.ctx.risky("Top bar hidden", () => root.ctx.setBar("enabled", false)) }
        }
    }

    CustomizerCard {
        visible: !Ui.settingsAdvanced
        title: "More"
        description: "Screen frames and compositor options live behind Advanced."
        RowLayout {
            Layout.fillWidth: true; spacing: 4
            CustomizerChoice { text: "SCREEN FRAMES"; hint: "Bezel, frame modes and focus frames"; onPicked: { Ui.settingsAdvanced = true; Ui.settingsTab = "frames" } }
            CustomizerChoice { text: "WINDOWS + HYPR"; hint: "Gaps, blur, borders and workspace layouts"; onPicked: { Ui.settingsAdvanced = true; Ui.settingsTab = "hypr" } }
            Item { Layout.fillWidth: true }
            CustomizerChoice { text: "ADVANCED"; hint: "Show every tab and option"; onPicked: Ui.settingsAdvanced = true }
        }
    }
}
