pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// HyprTab — Complete live Hyprland .lua configuration controller (CHAM-19).
// Controls layout engine (scrolling / dwindle / master), scrolling tape geometry & dispatchers,
// decoration/blur/shadow/animations, and per-workspace layout rules -> ~/.config/hypr/chameleon-runtime.lua.
ColumnLayout {
    id: tab
    required property var ctx
    Layout.fillWidth: true
    spacing: 7

    readonly property var h: ShellState.hypr || ShellState.defaultHypr
    readonly property var sc: h.scrolling || ({})
    readonly property var dw: h.dwindle || ({})
    readonly property var ma: h.master || ({})
    readonly property var de: h.decoration || ({})
    readonly property var an: h.animations || ({})
    readonly property var wl: h.workspaceLayouts || ({})

    // ── 1. LAYOUT ENGINE & SCROLLING DISPATCHERS ──
    CustomizerCard {
        title: "LAYOUT ENGINE"
        badge: (tab.h.layout || "dwindle").toUpperCase() + (tab.h.layout === "scrolling" ? (" // " + Number(tab.sc.column_width || 0.65).toFixed(2)) : "")

        CustomizerPicker {
            options: [ { v: "scrolling", t: "SCROLLING" }, { v: "dwindle", t: "DWINDLE" }, { v: "master", t: "MASTER" } ]
            current: tab.h.layout || "dwindle"
            onChose: v => Hypr.setHyprOption("layout", v)
        }

        CustomizerLabel {
            visible: (tab.h.layout || "dwindle") === "scrolling"
            text: "LIVE SCROLLING ACTIONS (LAYOUTMSG)"
            color: Theme.muted; font.pixelSize: Theme.sizeXs
        }
        GridLayout {
            visible: (tab.h.layout || "dwindle") === "scrolling"
            Layout.fillWidth: true; columns: 4; rowSpacing: 3; columnSpacing: 3
            CustomizerChoice { text: "COL +"; onPicked: Hypr.layoutMsg("colresize +conf") }
            CustomizerChoice { text: "COL −"; onPicked: Hypr.layoutMsg("colresize -conf") }
            CustomizerChoice { text: "PROMOTE"; onPicked: Hypr.layoutMsg("promote") }
            CustomizerChoice { text: "CENTER"; onPicked: Hypr.layoutMsg("center") }
            CustomizerChoice { text: "FIT ACT"; onPicked: Hypr.layoutMsg("fit active") }
            CustomizerChoice { text: "FIT ALL"; onPicked: Hypr.layoutMsg("fit visible") }
            CustomizerChoice { text: "SWAP ←"; onPicked: Hypr.layoutMsg("swapcol l") }
            CustomizerChoice { text: "SWAP →"; onPicked: Hypr.layoutMsg("swapcol r") }
        }
    }

    // ── 2. SCROLLING TAPE CONTROLS ──
    CustomizerCard {
        title: "SCROLLING TAPE"
        badge: (tab.sc.direction || "right").toUpperCase() + " · " + Math.round((Number(tab.sc.column_width) || 0.65) * 100) + "%"
        open: (tab.h.layout || "dwindle") === "scrolling"

        CustomizerLabel { text: "TAPE DIRECTION"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
        CustomizerPicker {
            options: [ { v: "right", t: "RIGHT →" }, { v: "left", t: "← LEFT" }, { v: "down", t: "DOWN ↓" }, { v: "up", t: "↑ UP" } ]
            current: tab.sc.direction || "right"
            onChose: v => Hypr.setHyprOption("scrolling.direction", v)
        }
        ParametricSlider {
            Layout.fillWidth: true; label: "COLUMN WIDTH"; from: 0.25; to: 1.0; step: 0.05
            value: tab.sc.column_width !== undefined ? Number(tab.sc.column_width) : 0.65
            onMoved: v => Hypr.setHyprOption("scrolling.column_width", Math.round(v * 100) / 100)
        }
        CustomizerLabel { text: "FOCUS FIT & EXPLICIT STEP WIDTHS"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
        RowLayout {
            Layout.fillWidth: true; spacing: 4
            CustomizerChoice { text: "FIT: CENTER"; active: Number(tab.sc.focus_fit_method || 0) === 0; onPicked: Hypr.setHyprOption("scrolling.focus_fit_method", 0) }
            CustomizerChoice { text: "FIT: EDGE"; active: Number(tab.sc.focus_fit_method || 0) === 1; onPicked: Hypr.setHyprOption("scrolling.focus_fit_method", 1) }
        }
        CustomizerPicker {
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
            TacticalToggle { label: "1-COL FULL"; checked: tab.sc.fullscreen_on_one_column !== false; onToggled: on => Hypr.setHyprOption("scrolling.fullscreen_on_one_column", on) }
            TacticalToggle { label: "FOLLOW"; checked: tab.sc.follow_focus !== false; onToggled: on => Hypr.setHyprOption("scrolling.follow_focus", on) }
            TacticalToggle { label: "WRAP"; checked: tab.sc.wrap_focus !== false; onToggled: on => Hypr.setHyprOption("scrolling.wrap_focus", on) }
        }
    }

    // ── 3. DWINDLE & MASTER ──
    CustomizerCard {
        title: "DWINDLE & MASTER"
        badge: "MFACT " + Math.round((Number(tab.ma.mfact) || 0.55) * 100) + "%"
        open: false

        RowLayout {
            Layout.fillWidth: true; spacing: 8
            TacticalToggle { label: "PSEUDOTILE"; checked: tab.dw.pseudotile !== false; onToggled: on => Hypr.setHyprOption("dwindle.pseudotile", on) }
            TacticalToggle { label: "PRESERVE SPLIT"; checked: tab.dw.preserve_split !== false; onToggled: on => Hypr.setHyprOption("dwindle.preserve_split", on) }
        }
        ParametricSlider {
            Layout.fillWidth: true; label: "MASTER MFACT"; from: 0.30; to: 0.70; step: 0.01
            value: tab.ma.mfact !== undefined ? Number(tab.ma.mfact) : 0.55
            onMoved: v => Hypr.setHyprOption("master.mfact", Math.round(v * 100) / 100)
        }
        CustomizerPicker {
            options: [ { v: "left", t: "LEFT" }, { v: "right", t: "RIGHT" }, { v: "top", t: "TOP" }, { v: "bottom", t: "BOT" }, { v: "center", t: "CENTER" } ]
            current: tab.ma.orientation || "left"
            onChose: v => Hypr.setHyprOption("master.orientation", v)
        }
    }

    // ── 4. COMPOSITOR FX, BLUR & ANIMATIONS ──
    CustomizerCard {
        title: "COMPOSITOR FX & ANIMATIONS"
        badge: (tab.de.blur_enabled !== false ? "BLUR " : "FLAT ") + (tab.an.enabled !== false ? "ANIM" : "SNAP")

        RowLayout {
            Layout.fillWidth: true; spacing: 8
            ParametricSlider { Layout.fillWidth: true; label: "GAPS IN"; from: 0; to: 32; step: 1; unit: "px"; displayScale: 1
                               value: tab.de.gaps_in !== undefined ? Number(tab.de.gaps_in) : 6
                               onMoved: v => Hypr.setHyprOption("decoration.gaps_in", v) }
            ParametricSlider { Layout.fillWidth: true; label: "GAPS OUT"; from: 0; to: 48; step: 1; unit: "px"; displayScale: 1
                               value: tab.de.gaps_out !== undefined ? Number(tab.de.gaps_out) : 12
                               onMoved: v => Hypr.setHyprOption("decoration.gaps_out", v) }
        }
        RowLayout {
            Layout.fillWidth: true; spacing: 8
            ParametricSlider { Layout.fillWidth: true; label: "ROUNDING"; from: 0; to: 24; step: 1; unit: "px"; displayScale: 1
                               value: tab.de.rounding !== undefined ? Number(tab.de.rounding) : 4
                               onMoved: v => Hypr.setHyprOption("decoration.rounding", v) }
            ParametricSlider { Layout.fillWidth: true; label: "BORDER"; from: 0; to: 6; step: 1; unit: "px"; displayScale: 1
                               value: tab.de.border_size !== undefined ? Number(tab.de.border_size) : 1
                               onMoved: v => Hypr.setHyprOption("decoration.border_size", v) }
        }
        RowLayout {
            Layout.fillWidth: true; spacing: 8
            ParametricSlider { Layout.fillWidth: true; label: "BLUR SIZE"; from: 1; to: 18; step: 1; unit: "px"; displayScale: 1
                               value: tab.de.blur_size !== undefined ? Number(tab.de.blur_size) : 6
                               onMoved: v => Hypr.setHyprOption("decoration.blur_size", v) }
            ParametricSlider { Layout.fillWidth: true; label: "BLUR PASSES"; from: 1; to: 5; step: 1; unit: "x"; displayScale: 1
                               value: tab.de.blur_passes !== undefined ? Number(tab.de.blur_passes) : 2
                               onMoved: v => Hypr.setHyprOption("decoration.blur_passes", v) }
        }
        RowLayout {
            Layout.fillWidth: true; spacing: 8
            ParametricSlider { Layout.fillWidth: true; label: "ACTIVE OPAC"; from: 0.6; to: 1.0; step: 0.02
                               value: tab.de.active_opacity !== undefined ? Number(tab.de.active_opacity) : 1.0
                               onMoved: v => Hypr.setHyprOption("decoration.active_opacity", v) }
            ParametricSlider { Layout.fillWidth: true; label: "INACT OPAC"; from: 0.5; to: 1.0; step: 0.02
                               value: tab.de.inactive_opacity !== undefined ? Number(tab.de.inactive_opacity) : 0.94
                               onMoved: v => Hypr.setHyprOption("decoration.inactive_opacity", v) }
        }
        RowLayout {
            Layout.fillWidth: true; spacing: 8
            ParametricSlider { Layout.fillWidth: true; label: "DIM STRENGTH"; from: 0; to: 0.5; step: 0.02
                               value: tab.de.dim_strength !== undefined ? Number(tab.de.dim_strength) : 0.12
                               onMoved: v => Hypr.setHyprOption("decoration.dim_strength", v) }
            ParametricSlider { Layout.fillWidth: true; label: "ANIM SPEED"; from: 0.3; to: 2.0; step: 0.1; unit: "x"; displayScale: 1
                               value: tab.an.speed !== undefined ? Number(tab.an.speed) : 1.0
                               onMoved: v => Hypr.setHyprOption("animations.speed", v) }
        }
        GridLayout {
            Layout.fillWidth: true; columns: 2; rowSpacing: 4; columnSpacing: 8
            TacticalToggle { label: "BLUR"; checked: tab.de.blur_enabled !== false; onToggled: on => Hypr.setHyprOption("decoration.blur_enabled", on) }
            TacticalToggle { label: "SHADOW"; checked: tab.de.shadow_enabled !== false; onToggled: on => Hypr.setHyprOption("decoration.shadow_enabled", on) }
            TacticalToggle { label: "DIM INACTIVE"; checked: Boolean(tab.de.dim_inactive); onToggled: on => Hypr.setHyprOption("decoration.dim_inactive", on) }
            TacticalToggle { label: "ANIMATIONS"; checked: tab.an.enabled !== false; onToggled: on => Hypr.setHyprOption("animations.enabled", on) }
        }
        RowLayout {
            Layout.fillWidth: true; spacing: 4
            CustomizerLabel { text: "VRR"; color: Theme.muted; font.pixelSize: Theme.sizeXs; Layout.preferredWidth: 32 }
            CustomizerChoice { text: "OFF"; active: Number(tab.h.vrr || 0) === 0; onPicked: Hypr.setHyprOption("vrr", 0) }
            CustomizerChoice { text: "ALWAYS"; active: Number(tab.h.vrr || 0) === 1; onPicked: Hypr.setHyprOption("vrr", 1) }
            CustomizerChoice { text: "FULLSCREEN"; active: Number(tab.h.vrr || 0) === 2; onPicked: Hypr.setHyprOption("vrr", 2) }
        }
    }

    // ── 5. PER-WORKSPACE LAYOUT RULES ──
    CustomizerCard {
        title: "PER-WORKSPACE LAYOUTS"
        badge: Object.keys(tab.wl).length + " RULES"
        open: false

        Repeater {
            model: [1, 2, 3, 4, 5, 6]
            RowLayout {
                id: wsRow
                required property int modelData
                readonly property string cur: tab.wl[String(modelData)] || "default"
                Layout.fillWidth: true; spacing: 4
                CustomizerLabel { text: "WS 0" + wsRow.modelData; color: wsRow.cur === "default" ? Theme.muted : Theme.signal; font.pixelSize: Theme.sizeXs; Layout.preferredWidth: 44 }
                CustomizerChoice { text: "DEF"; active: wsRow.cur === "default"; implicitHeight: 17; onPicked: Hypr.setWorkspaceLayout(wsRow.modelData, "default") }
                CustomizerChoice { text: "SCR"; active: wsRow.cur === "scrolling"; implicitHeight: 17; onPicked: Hypr.setWorkspaceLayout(wsRow.modelData, "scrolling") }
                CustomizerChoice { text: "DWN"; active: wsRow.cur === "dwindle"; implicitHeight: 17; onPicked: Hypr.setWorkspaceLayout(wsRow.modelData, "dwindle") }
                CustomizerChoice { text: "MST"; active: wsRow.cur === "master"; implicitHeight: 17; onPicked: Hypr.setWorkspaceLayout(wsRow.modelData, "master") }
            }
        }
    }
}
