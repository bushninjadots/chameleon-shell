pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Hyprland
import qs.services
import qs.components

// HyprTab — Complete live Hyprland .lua configuration controller (CHAM-19).
// Controls layout engine (scrolling / dwindle / master), scrolling tape geometry & dispatchers,
// decoration/blur/shadow/animations, and per-workspace layout rules -> ~/.config/hypr/chameleon-runtime.lua.
ColumnLayout {
    id: tab
    required property var ctx
    required property var chips          // WindowsTab's SectionChips: LAYOUT and EFFECTS are sections of WINDOWS
    readonly property string settingsTab: "windows"
    Layout.fillWidth: true
    spacing: 16

    readonly property var h: ShellState.hypr || ShellState.defaultHypr
    readonly property var sc: h.scrolling || ({})
    readonly property var dw: h.dwindle || ({})
    readonly property var ma: h.master || ({})
    readonly property var de: h.decoration || ({})
    readonly property var an: h.animations || ({})
    readonly property var wl: h.workspaceLayouts || ({})
    readonly property var workspaceIds: {
        const ids = [1, 2, 3, 4, 5, 6]
        for (const ws of Hyprland.workspaces.values) if (ws.id > 0) ids.push(ws.id)
        for (const key of Object.keys(wl)) if (Number(key) > 0) ids.push(Number(key))
        return Array.from(new Set(ids)).sort((a, b) => a - b)
    }
    readonly property string liveLayout: Hypr.focusedLayout

    SettingsSection {
        ctx: tab.ctx; tabId: "windows"; settingsSection: "layout"; chips: tab.chips
        CustomizerCard {
            title: "Window layout"
            description: "Choose the default tiling layout. One-off column actions (resize, promote, swap) are in SYSTEM › TOOLS."
            badge: (tab.h.layout || "dwindle").toUpperCase() + (tab.h.layout === "scrolling" ? (" // " + Number(tab.sc.column_width || 0.65).toFixed(2)) : "")

            CustomizerPicker {
                label: qsTr("Window layout")
                options: [ { v: "scrolling", t: "SCROLLING" }, { v: "dwindle", t: "DWINDLE" }, { v: "master", t: "MASTER" } ]
                enabled: !Hypr.layoutApplying
                current: tab.h.layout || "dwindle"
                onChose: v => Hypr.setHyprOption("layout", v)
            }

            CustomizerLabel {
                visible: Hypr.layoutFeedback.length > 0
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                text: Hypr.layoutFeedback + (tab.liveLayout !== tab.h.layout ? " · Focused workspace uses " + tab.liveLayout : "")
                color: Theme.textSecondary
            }

        }

        CustomizerCard {
            title: "Scrolling layout"
            advanced: true
            description: "Column width sets the starting size. Focus fit controls how the next column comes into view; the step widths are used by COL + and COL −."
            badge: (tab.sc.direction || "right").toUpperCase() + " · " + Math.round((Number(tab.sc.column_width) || 0.65) * 100) + "%"
            open: (tab.h.layout || "dwindle") === "scrolling"

            CustomizerLabel { text: "TAPE DIRECTION"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
            CustomizerPicker {
                label: qsTr("Tape direction")
                options: [ { v: "right", t: "RIGHT →" }, { v: "left", t: "← LEFT" }, { v: "down", t: "DOWN ↓" }, { v: "up", t: "↑ UP" } ]
                current: tab.sc.direction || "right"
                onChose: v => Hypr.setHyprOption("scrolling.direction", v)
            }
            CustomizerSlider {
                Layout.fillWidth: true; label: "Column width"; from: 0.25; to: 1.0; step: 0.05
                value: tab.sc.column_width !== undefined ? Number(tab.sc.column_width) : 0.65
                onMoved: v => Hypr.setHyprOption("scrolling.column_width", Math.round(v * 100) / 100)
            }
            CustomizerLabel { text: "FOCUS FIT & EXPLICIT STEP WIDTHS"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
            RowLayout {
                Layout.fillWidth: true; spacing: 4
                CustomizerChoice { text: "FIT: CENTER"; active: Number(tab.sc.focus_fit_method || 0) === 0; onPicked: Hypr.setHyprOption("scrolling.focus_fit_method", 0) }
                CustomizerChoice { text: "FIT: EDGE"; active: Number(tab.sc.focus_fit_method || 0) === 1; onPicked: Hypr.setHyprOption("scrolling.focus_fit_method", 1) }
            }
            CustomizerPicker {
                label: qsTr("Column step widths")
                options: [
                    { v: "0.333, 0.5, 0.667, 1.0", t: "⅓ · ½ · ⅔ · 1" },
                    { v: "0.4, 0.6, 0.8, 1.0", t: ".4 · .6 · .8 · 1" },
                    { v: "0.5, 0.75, 1.0", t: "½ · ¾ · 1" }
                ]
                current: tab.sc.explicit_column_widths || "0.333, 0.5, 0.667, 1.0"
                onChose: v => Hypr.setHyprOption("scrolling.explicit_column_widths", v)
            }
            RowLayout {
                Layout.fillWidth: true; spacing: 6
                TacticalToggle { settingsRow: true; label: "1-col full"; checked: tab.sc.fullscreen_on_one_column !== false; onToggled: on => Hypr.setHyprOption("scrolling.fullscreen_on_one_column", on) }
                TacticalToggle { settingsRow: true; label: "Follow"; checked: tab.sc.follow_focus !== false; onToggled: on => Hypr.setHyprOption("scrolling.follow_focus", on) }
                TacticalToggle { settingsRow: true; label: "Wrap"; checked: tab.sc.wrap_focus !== false; onToggled: on => Hypr.setHyprOption("scrolling.wrap_focus", on) }
            }
        }

        CustomizerCard {
            title: "Dwindle and master"
            advanced: true
            description: "Preserve Split keeps Dwindle’s split direction. The master share and position apply to Master workspaces."
            badge: "MFACT " + Math.round((Number(tab.ma.mfact) || 0.55) * 100) + "%"
            open: false

            RowLayout {
                Layout.fillWidth: true; spacing: 8
                TacticalToggle { settingsRow: true; label: "Preserve split"; checked: tab.dw.preserve_split !== false; onToggled: on => Hypr.setHyprOption("dwindle.preserve_split", on) }
                CustomizerChoice { text: "ROTATE SPLIT"; hint: "Toggle the current Dwindle split between horizontal and vertical"; enabled: tab.liveLayout === "dwindle" && tab.dw.preserve_split !== false; Layout.fillWidth: false; implicitWidth: 96; onPicked: Hypr.layoutMsg("togglesplit") }
            }
            CustomizerSlider {
                Layout.fillWidth: true; label: "Master mfact"; from: 0.30; to: 0.70; step: 0.01
                value: tab.ma.mfact !== undefined ? Number(tab.ma.mfact) : 0.55
                onMoved: v => Hypr.setHyprOption("master.mfact", Math.round(v * 100) / 100)
            }
            CustomizerPicker {
                label: qsTr("Orientation")
                options: [ { v: "left", t: "LEFT" }, { v: "right", t: "RIGHT" }, { v: "top", t: "TOP" }, { v: "bottom", t: "BOT" }, { v: "center", t: "CENTER" } ]
                current: tab.ma.orientation || "left"
                onChose: v => Hypr.setHyprOption("master.orientation", v)
            }
        }

        CustomizerCard {
            title: "Per-workspace layouts"
            advanced: true
            description: "Override the default tiling layout for a workspace. Default removes the override."
            badge: Object.keys(tab.wl).length + " RULES"
            open: false

            Repeater {
                model: tab.workspaceIds
                RowLayout {
                    id: wsRow
                    required property int modelData
                    readonly property string cur: tab.wl[String(modelData)] || "default"
                    Layout.fillWidth: true; spacing: 4
                    CustomizerLabel { text: "WS " + String(wsRow.modelData).padStart(2, "0"); color: wsRow.cur === "default" ? Theme.muted : Theme.signal; font.pixelSize: Theme.sizeRead; Layout.preferredWidth: 44 }
                    CustomizerChoice { text: "DEFAULT"; active: wsRow.cur === "default"; implicitHeight: 24; onPicked: Hypr.setWorkspaceLayout(wsRow.modelData, "default") }
                    CustomizerChoice { text: "SCROLL"; active: wsRow.cur === "scrolling"; implicitHeight: 24; onPicked: Hypr.setWorkspaceLayout(wsRow.modelData, "scrolling") }
                    CustomizerChoice { text: "DWINDLE"; active: wsRow.cur === "dwindle"; implicitHeight: 24; onPicked: Hypr.setWorkspaceLayout(wsRow.modelData, "dwindle") }
                    CustomizerChoice { text: "MASTER"; active: wsRow.cur === "master"; implicitHeight: 24; onPicked: Hypr.setWorkspaceLayout(wsRow.modelData, "master") }
                }
            }
        }
    }

    SettingsSection {
        ctx: tab.ctx; tabId: "windows"; settingsSection: "effects"; chips: tab.chips
        CustomizerCard {
            id: fxCard
            title: "Window effects"
            description: "Inner gaps separate tiled windows. The bezel manages outer gaps when active. Blur, dimming, and speed controls follow their corresponding toggles."
            badge: (tab.de.blur_enabled !== false ? "BLUR " : "FLAT ") + (tab.an.enabled !== false ? "ANIM" : "SNAP")

            RowLayout {
                Layout.fillWidth: true; spacing: 8
                CustomizerSlider { Layout.fillWidth: true; label: "Inner gaps"; from: 0; to: 32; step: 1; unit: "px"; displayScale: 1
                                   value: Hypr.edgeValue(Hypr.decorationValue("gaps_in", 6), "top")
                                   onMoved: v => Hypr.setHyprOption("decoration.gaps_in", v) }
                CustomizerSlider { Layout.fillWidth: true; label: "Outer gaps"; enabled: !Hypr.perimeterManaged; from: 0; to: 48; step: 1; unit: "px"; displayScale: 1
                                   value: Hypr.baselineGaps
                                   onMoved: v => Hypr.setHyprOption("decoration.gaps_out", v) }
            }
            RowLayout {
                Layout.fillWidth: true; spacing: 8
                CustomizerSlider { Layout.fillWidth: true; label: "Window rounding"; from: 0; to: 24; step: 1; unit: "px"; displayScale: 1
                                   value: Number(Hypr.decorationValue("rounding", 4))
                                   onMoved: v => Hypr.setHyprOption("decoration.rounding", v) }
                CustomizerSlider { Layout.fillWidth: true; label: "Window border"; from: 0; to: 6; step: 1; unit: "px"; displayScale: 1
                                   value: Number(Hypr.decorationValue("border_size", 1))
                                   onMoved: v => Hypr.setHyprOption("decoration.border_size", v) }
            }
            GridLayout {
                Layout.fillWidth: true; columns: 2; rowSpacing: 4; columnSpacing: 8
                TacticalToggle { settingsRow: true; label: "Blur"; checked: tab.de.blur_enabled !== false; onToggled: on => Hypr.setHyprOption("decoration.blur_enabled", on) }
                TacticalToggle { settingsRow: true; label: "Shadow"; checked: tab.de.shadow_enabled !== false; onToggled: on => Hypr.setHyprOption("decoration.shadow_enabled", on) }
                TacticalToggle { settingsRow: true; label: "Dim inactive"; checked: Boolean(tab.de.dim_inactive); onToggled: on => Hypr.setHyprOption("decoration.dim_inactive", on) }
                TacticalToggle { settingsRow: true; label: "Animations"; checked: tab.an.enabled !== false; onToggled: on => Hypr.setHyprOption("animations.enabled", on) }
            }
            RowLayout {
                visible: Hypr.blurEnabled
                Layout.fillWidth: true; spacing: 8
                CustomizerSlider { Layout.fillWidth: true; label: "Blur size"; visible: Hypr.blurEnabled; from: 1; to: 18; step: 1; unit: "px"; displayScale: 1
                                   value: tab.de.blur_size !== undefined ? Number(tab.de.blur_size) : 6
                                   onMoved: v => Hypr.setHyprOption("decoration.blur_size", v) }
                CustomizerSlider { Layout.fillWidth: true; label: "Blur passes"; visible: Hypr.blurEnabled; from: 1; to: 5; step: 1; unit: "x"; displayScale: 1
                                   value: tab.de.blur_passes !== undefined ? Number(tab.de.blur_passes) : 2
                                   onMoved: v => Hypr.setHyprOption("decoration.blur_passes", v) }
            }
            RowLayout {
                Layout.fillWidth: true; spacing: 4
                CustomizerLabel { text: "VRR"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead; Layout.preferredWidth: 32 }
                CustomizerChoice { text: "OFF"; active: Number(tab.h.vrr || 0) === 0; onPicked: Hypr.setHyprOption("vrr", 0) }
                CustomizerChoice { text: "ALWAYS"; active: Number(tab.h.vrr || 0) === 1; onPicked: Hypr.setHyprOption("vrr", 1) }
                CustomizerChoice { text: "FULLSCREEN"; active: Number(tab.h.vrr || 0) === 2; onPicked: Hypr.setHyprOption("vrr", 2) }
            }
            property bool showAdvancedFx: false
            Rectangle { Layout.fillWidth: true; height: 1; color: Theme.hairline }
            Item {
                Layout.fillWidth: true; height: 22
                RowLayout {
                    anchors.fill: parent; spacing: 6
                    CustomizerLabel { text: fxCard.showAdvancedFx ? "▾" : "▸"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
                    CustomizerLabel { text: qsTr("OPACITY, DIM & SPEED"); color: Theme.textSecondary; font.pixelSize: Theme.sizeRead; Layout.fillWidth: true }
                }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; Accessible.role: Accessible.Button; Accessible.name: qsTr("Toggle opacity, dim and speed options"); onClicked: fxCard.showAdvancedFx = !fxCard.showAdvancedFx }
            }
            ColumnLayout {
                visible: fxCard.showAdvancedFx
                Layout.fillWidth: true; spacing: 8
                RowLayout {
                    Layout.fillWidth: true; spacing: 8
                    CustomizerSlider { Layout.fillWidth: true; label: "Active opacity"; from: 0.6; to: 1.0; step: 0.02
                                       value: tab.de.active_opacity !== undefined ? Number(tab.de.active_opacity) : 1.0
                                       onMoved: v => Hypr.setHyprOption("decoration.active_opacity", v) }
                    CustomizerSlider { Layout.fillWidth: true; label: "Inactive opacity"; from: 0.5; to: 1.0; step: 0.02
                                       value: tab.de.inactive_opacity !== undefined ? Number(tab.de.inactive_opacity) : 0.94
                                       onMoved: v => Hypr.setHyprOption("decoration.inactive_opacity", v) }
                }
                RowLayout {
                    Layout.fillWidth: true; spacing: 8
                    CustomizerSlider { Layout.fillWidth: true; label: "Dim strength"; visible: tab.de.dim_inactive === true; from: 0; to: 0.5; step: 0.02
                                       value: tab.de.dim_strength !== undefined ? Number(tab.de.dim_strength) : 0.12
                                       onMoved: v => Hypr.setHyprOption("decoration.dim_strength", v) }
                    CustomizerSlider { Layout.fillWidth: true; label: "Animation speed"; visible: tab.an.enabled !== false; from: 0.3; to: 2.0; step: 0.1; unit: "x"; displayScale: 1
                                       value: tab.an.speed !== undefined ? Number(tab.an.speed) : 1.0
                                       onMoved: v => Hypr.setHyprOption("animations.speed", v) }
                }
            }
        }

        CustomizerCard {
            title: "Window borders"
            advanced: true
            open: false
            CustomizerSlider { Layout.fillWidth: true; label: "Corner power"; enabled: tab.ctx.rounding > 0; from: 1.5; to: 6.0; step: 0.5; unit: ""; displayScale: 1; value: tab.ctx.roundingPower
                               onMoved: v => Hypr.setHyprOption("decoration.rounding_power", v) }
            // the gradient turns with the focused window so its lit end faces the screen centre (services/hypr/BorderLight)
            TacticalToggle { settingsRow: true; label: "Border follows the light"; enabled: tab.ctx.borderSize > 0 && !["auto", "none"].includes(tab.ctx.activeBorderRole)
                             checked: ((ShellState.geometry || {}).hyprBorder || {}).followLight === true
                             onToggled: on => ShellState.set("geometry", "hyprBorder", Object.assign({}, (ShellState.geometry || {}).hyprBorder || {}, { followLight: on })) }
            CustomizerSlider { Layout.fillWidth: true; label: "Border angle"; enabled: tab.ctx.borderSize > 0 && !["auto", "none"].includes(tab.ctx.activeBorderRole) && ((ShellState.geometry || {}).hyprBorder || {}).followLight !== true; from: 0; to: 360; step: 5; unit: "°"; displayScale: 1; value: tab.ctx.borderAngle
                               onMoved: v => tab.ctx.applyHyprBorder("angle", tab.ctx.activeBorderRole, v) }
            CustomizerLabel { text: "ACTIVE BORDER COLOR"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
            CustomizerPicker {
                label: qsTr("Active border colour")
                options: [ { v: "auto", t: "AUTO" }, { v: "signal", t: "SIG" }, { v: "nominal", t: "NOM" },
                           { v: "text", t: "TEXT" }, { v: "hairline", t: "HAIR" }, { v: "none", t: "NONE" } ]
                current: tab.ctx.activeBorderRole
                onChose: v => tab.ctx.applyHyprBorder("active", v, tab.ctx.borderAngle)
            }
            CustomizerLabel { text: "INACTIVE BORDER COLOR"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
            CustomizerPicker {
                label: qsTr("Inactive border colour")
                options: [ { v: "auto", t: "AUTO" }, { v: "hairline", t: "HAIR" }, { v: "muted", t: "MUTE" }, { v: "base", t: "BASE" }, { v: "none", t: "NONE" } ]
                current: tab.ctx.inactiveBorderRole
                onChose: v => tab.ctx.applyHyprBorder("inactive", v, tab.ctx.borderAngle)
            }
        }
    }
}
