pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

ColumnLayout {
    id: tab
    required property var ctx
    Layout.fillWidth: true
    spacing: 7

    // ── 0. INIR-STYLE FULL-SCREEN VIEWPORT BEZEL (CHAM-21) ──
    CustomizerCard {
        id: bezelCard
        title: "INIR VIEWPORT BEZEL"
        badge: (((ShellState.geometry || {}).bezel || {}).mode || "off").toUpperCase()
        readonly property var bz: (ShellState.geometry && ShellState.geometry.bezel) || ({})

        CustomizerLabel { text: "BEZEL HOUSING MODE"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
        CustomizerPicker {
            options: [ { v: "off", t: "OFF" }, { v: "hairline", t: "HAIRLINE" }, { v: "solid", t: "SOLID" }, { v: "cockpit", t: "COCKPIT" } ]
            current: bezelCard.bz.mode || "off"
            onChose: v => {
                ShellState.set("geometry", "bezel.mode", v)
                ShellState.set("geometry", "bezel.enabled", v !== "off")
                if (v === "hairline") ShellState.set("geometry", "bezel.width", 6)
                else if (v === "solid") ShellState.set("geometry", "bezel.width", 12)
                else if (v === "cockpit") ShellState.set("geometry", "bezel.width", 18)
            }
        }
        RowLayout {
            visible: (bezelCard.bz.mode || "off") !== "off"
            Layout.fillWidth: true; spacing: 8
            ParametricSlider { Layout.fillWidth: true; label: "WIDTH"; from: 2; to: 24; step: 1; unit: "px"; displayScale: 1
                               value: bezelCard.bz.width !== undefined ? Number(bezelCard.bz.width) : 10
                               onMoved: v => ShellState.set("geometry", "bezel.width", v) }
            ParametricSlider { Layout.fillWidth: true; label: "INNER RAD"; from: 0; to: 28; step: 1; unit: "px"; displayScale: 1
                               value: bezelCard.bz.innerRadius !== undefined ? Number(bezelCard.bz.innerRadius) : 10
                               onMoved: v => ShellState.set("geometry", "bezel.innerRadius", v) }
            ParametricSlider { Layout.fillWidth: true; label: "CHAMFER"; from: 0; to: 28; step: 1; unit: "px"; displayScale: 1
                               value: bezelCard.bz.innerChamfer !== undefined ? Number(bezelCard.bz.innerChamfer) : 0
                               onMoved: v => ShellState.set("geometry", "bezel.innerChamfer", v) }
        }
        TacticalToggle {
            visible: (bezelCard.bz.mode || "off") !== "off"
            label: "VERNIER SIDE TICKS"
            checked: bezelCard.bz.vernierTicks !== false
            onToggled: on => ShellState.set("geometry", "bezel.vernierTicks", on)
        }
        TacticalToggle {
            visible: (bezelCard.bz.mode || "off") !== "off"
            label: "MERGE BARS INTO BEZEL"
            checked: bezelCard.bz.mergeBarsWithBezel !== false
            onToggled: on => ShellState.set("geometry", "bezel.mergeBarsWithBezel", on)
        }
        TacticalToggle {
            label: "KEEP BEZEL ON PRESET LOAD"
            checked: bezelCard.bz.lockAcrossPresets === true
            onToggled: on => ShellState.set("geometry", "bezel.lockAcrossPresets", on)
        }
        ParametricSlider {
            visible: (bezelCard.bz.mode || "off") !== "off"
            Layout.fillWidth: true; label: "WINDOW GAP"; from: 0; to: 32; step: 1; unit: "px"; displayScale: 1
            value: ShellState.bezelInnerGap
            onMoved: v => ShellState.set("geometry", "bezel.innerGap", v)
        }
    }

    // ── 1. HYPRLAND WINDOW CORNERS & BORDERS ──
    CustomizerCard {
        title: "HYPRLAND WINDOW CORNERS & BORDERS"
        badge: "R" + tab.ctx.rounding + " · " + tab.ctx.borderSize + "PX"
        RowLayout {
            Layout.fillWidth: true; spacing: 8
            ParametricSlider { Layout.fillWidth: true; label: "ROUNDING"; to: 24; step: 1; unit: "px"; displayScale: 1; value: tab.ctx.rounding
                               onMoved: v => { tab.ctx.rounding = v; tab.ctx.hypr("decoration:rounding", v) } }
            ParametricSlider { Layout.fillWidth: true; label: "CORNER POWER"; from: 1.5; to: 6.0; step: 0.5; unit: ""; displayScale: 1; value: tab.ctx.roundingPower
                               onMoved: v => { tab.ctx.roundingPower = v; tab.ctx.hypr("decoration:rounding_power", v) } }
        }
        RowLayout {
            Layout.fillWidth: true; spacing: 8
            ParametricSlider { Layout.fillWidth: true; label: "WINDOW BORDER"; from: 0; to: 6; step: 1; unit: "px"; displayScale: 1; value: tab.ctx.borderSize
                               onMoved: v => { tab.ctx.borderSize = v; tab.ctx.hypr("general:border_size", v) } }
            ParametricSlider { Layout.fillWidth: true; label: "BORDER ANGLE"; from: 0; to: 360; step: 5; unit: "°"; displayScale: 1; value: tab.ctx.borderAngle
                               onMoved: v => tab.ctx.applyHyprBorder("angle", tab.ctx.activeBorderRole, v) }
        }
        CustomizerLabel { text: "ACTIVE BORDER COLOR"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
        CustomizerPicker {
            options: [ { v: "auto", t: "AUTO" }, { v: "signal", t: "SIG" }, { v: "nominal", t: "NOM" },
                       { v: "warning", t: "WARN" }, { v: "text", t: "TEXT" }, { v: "hairline", t: "HAIR" }, { v: "none", t: "NONE" } ]
            current: tab.ctx.activeBorderRole
            onChose: v => tab.ctx.applyHyprBorder("active", v, tab.ctx.borderAngle)
        }
        CustomizerLabel { text: "INACTIVE BORDER COLOR"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
        CustomizerPicker {
            options: [ { v: "auto", t: "AUTO" }, { v: "hairline", t: "HAIR" }, { v: "muted", t: "MUTE" }, { v: "base", t: "BASE" }, { v: "none", t: "NONE" } ]
            current: tab.ctx.inactiveBorderRole
            onChose: v => tab.ctx.applyHyprBorder("inactive", v, tab.ctx.borderAngle)
        }
        RowLayout {
            Layout.fillWidth: true; spacing: 8
            ParametricSlider { Layout.fillWidth: true; label: "OUTER GAPS"; to: 48; step: 1; unit: "px"; displayScale: 1; value: tab.ctx.gapsOut
                               onMoved: v => { tab.ctx.gapsOut = v; tab.ctx.hypr("general:gaps_out", v) } }
            ParametricSlider { Layout.fillWidth: true; label: "INNER GAPS"; to: 24; step: 1; unit: "px"; displayScale: 1; value: tab.ctx.gapsIn
                               onMoved: v => { tab.ctx.gapsIn = v; tab.ctx.hypr("general:gaps_in", v) } }
        }
    }

    // ── 2. UNIFIED WINDOW & HUD FRAMES ──
    CustomizerCard {
        title: "UNIFIED WINDOW & HUD FRAMES"
        badge: (((ShellState.geometry || {}).frame || {}).activeFrameMode || "brackets").toUpperCase()
        CustomizerLabel { text: "ACTIVE FRAME MODE"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
        CustomizerPicker {
            options: [ { v: "none", t: "NONE" }, { v: "hairline", t: "HAIR" }, { v: "brackets", t: "BRACK" }, { v: "double-bevel", t: "BEVEL" }, { v: "stepped", t: "STEP" } ]
            current: ((ShellState.geometry || {}).frame || {}).activeFrameMode || "brackets"
            onChose: v => {
                ShellState.set("geometry", "frame.activeFrameMode", v)
                ShellState.set("geometry", "windowFocus.mode", v === "brackets" ? "clamps" : v)
            }
        }
        CustomizerLabel { text: "UNFOCUSED WINDOW FRAMES"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
        CustomizerPicker {
            options: [ { v: "none", t: "NONE" }, { v: "hairline", t: "HAIRLINE" }, { v: "ticks", t: "CORNER TICKS" } ]
            current: ((ShellState.geometry || {}).frame || {}).unfocusedFrameMode || "ticks"
            onChose: v => { ShellState.set("geometry", "frame.unfocusedFrameMode", v); ShellState.set("hud", "multiWindow", v !== "none") }
        }
        CustomizerLabel { text: "OVERLAY COLOR"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
        CustomizerPicker {
            options: [ { v: "", t: "AUTO" }, { v: "signal", t: "SIG" }, { v: "nominal", t: "NOM" }, { v: "warning", t: "WARN" }, { v: "text", t: "TEXT" }, { v: "hairline", t: "HAIR" } ]
            current: (ShellState.geometry.windowFocus || {}).color || ""
            onChose: v => ShellState.set("geometry", "windowFocus.color", v)
        }
        TacticalToggle {
            label: "LINK FRAME GEOMETRY"
            checked: ((ShellState.geometry || {}).frame || {}).linkFrameGeometry !== false
            onToggled: on => ShellState.set("geometry", "frame.linkFrameGeometry", on)
        }
        RowLayout {
            visible: ((ShellState.geometry || {}).frame || {}).linkFrameGeometry === false
            Layout.fillWidth: true; spacing: 8
            ParametricSlider { Layout.fillWidth: true; label: "FRAME CHAMFER"; to: 24; step: 1; unit: "px"; displayScale: 1
                               value: ((ShellState.geometry || {}).frame || {}).frameChamfer !== undefined ? Number(ShellState.geometry.frame.frameChamfer) : 8
                               onMoved: v => ShellState.set("geometry", "frame.frameChamfer", v) }
            ParametricSlider { Layout.fillWidth: true; label: "FRAME RADIUS"; to: 24; step: 1; unit: "px"; displayScale: 1
                               value: ((ShellState.geometry || {}).frame || {}).frameRadius !== undefined ? Number(ShellState.geometry.frame.frameRadius) : 0
                               onMoved: v => ShellState.set("geometry", "frame.frameRadius", v) }
        }
        RowLayout {
            Layout.fillWidth: true; spacing: 8
            ParametricSlider { Layout.fillWidth: true; label: "PADDING"; to: 32; step: 1; unit: "px"; displayScale: 1; value: (ShellState.geometry.windowFocus || {}).padding || 0
                               onMoved: v => ShellState.set("geometry", "windowFocus.padding", v) }
            ParametricSlider { Layout.fillWidth: true; label: "STROKE"; from: 1; to: 4; step: 1; unit: "px"; displayScale: 1; value: (ShellState.geometry.windowFocus || {}).thickness || 2
                               onMoved: v => { ShellState.set("geometry", "windowFocus.thickness", v); ShellState.set("geometry", "frame.frameStrokeWidth", v) } }
            ParametricSlider { Layout.fillWidth: true; label: "BRACKET"; from: 6; to: 32; step: 1; unit: "px"; displayScale: 1
                               value: ((ShellState.geometry || {}).frame || {}).bracketLength !== undefined ? Number(ShellState.geometry.frame.bracketLength) : 16
                               onMoved: v => ShellState.set("geometry", "frame.bracketLength", v) }
        }
        RowLayout {
            Layout.fillWidth: true; spacing: 8
            TacticalToggle { label: "NAMEPLATE"; checked: ((ShellState.geometry || {}).frame || {}).showFrameTab !== false; onToggled: on => ShellState.set("geometry", "frame.showFrameTab", on) }
            TacticalToggle { label: "COORDS"; checked: ((ShellState.geometry || {}).frame || {}).showFrameCoords !== false; onToggled: on => ShellState.set("geometry", "frame.showFrameCoords", on) }
        }
        CustomizerPicker {
            visible: ((ShellState.geometry || {}).frame || {}).showFrameTab !== false
            options: [ { v: "clipped", t: "CLIPPED" }, { v: "minimal", t: "MINIMAL" }, { v: "pill", t: "PILL" } ]
            current: ((ShellState.geometry || {}).frame || {}).frameTabStyle || "clipped"
            onChose: v => ShellState.set("geometry", "frame.frameTabStyle", v)
        }
        CustomizerPicker {
            options: [ { v: "overlay", t: "OVERLAY" }, { v: "docked-perimeter", t: "DOCKED PERIMETER" } ]
            current: (ShellState.geometry || {}).hudLayout || "overlay"
            onChose: v => ShellState.set("geometry", "hudLayout", v)
        }
    }

    // ── 3. DESKTOP HUD WIDGETS ──
    CustomizerCard {
        title: "DESKTOP HUD WIDGETS"
        badge: "DRAG BY HEADER"
        Repeater {
            model: [ { id: "sys_diag", t: "SYS_DIAG" }, { id: "net_link", t: "NET_LINK" }, { id: "audio_spec", t: "AUDIO_SPEC" },
                     { id: "optical_gauge", t: "OPTICAL_GAUGE" }, { id: "workspace_matrix", t: "WORKSPACE_MATRIX" } ]
            ColumnLayout {
                id: hrow
                required property var modelData
                property bool styleOpen: false
                readonly property var fr: (((ShellState.hud || {}).frames || {})[modelData.id]) || {}
                readonly property bool hasCustom: Boolean(fr.accent || fr.borderColor || fr.fill || fr.opacity !== undefined || fr.borderSize !== undefined || fr.cornerRadius !== undefined || fr.chamferSize !== undefined || fr.chamferAngle !== undefined)
                Layout.fillWidth: true; spacing: 4
                RowLayout {
                    Layout.fillWidth: true; spacing: 6
                    CustomizerLabel { text: hrow.modelData.t; Layout.fillWidth: true }
                    CustomizerChoice {
                        text: hrow.styleOpen ? "STYLE ▴" : (hrow.hasCustom ? "✎ STYLE*" : "✎ STYLE")
                        Layout.fillWidth: false; implicitWidth: 66; active: hrow.styleOpen
                        onPicked: hrow.styleOpen = !hrow.styleOpen
                    }
                    TacticalToggle { label: ""; checked: hrow.fr.visible === true
                                     onToggled: on => ShellState.set("hud", "frames." + hrow.modelData.id + ".visible", on) }
                }
                CustomizerPicker {
                    options: [ { v: "cockpit", t: "COCKPIT" }, { v: "double-bevel", t: "BEVEL" }, { v: "brackets", t: "BRACKETS" },
                               { v: "stepped", t: "STEP" }, { v: "hairline", t: "HAIR" }, { v: "frameless", t: "NONE" } ]
                    current: hrow.fr.style || "cockpit"
                    onChose: v => ShellState.set("hud", "frames." + hrow.modelData.id + ".style", v)
                }
                Rectangle {
                    visible: hrow.styleOpen; Layout.fillWidth: true
                    implicitHeight: hStyleCol.implicitHeight + 10
                    color: Theme.base; border.width: 1; border.color: Theme.signal
                    ColumnLayout {
                        id: hStyleCol; x: 6; y: 5; width: parent.width - 12; spacing: 5
                        CustomizerPicker { options: [ { v: "", t: "A:AUTO" }, { v: "signal", t: "SIG" }, { v: "nominal", t: "NOM" }, { v: "warning", t: "WARN" }, { v: "text", t: "TEXT" } ]
                                           current: hrow.fr.accent || ""; onChose: v => ShellState.set("hud", "frames." + hrow.modelData.id + ".accent", v) }
                        CustomizerPicker { options: [ { v: "", t: "B:AUTO" }, { v: "hairline", t: "HAIR" }, { v: "signal", t: "SIG" }, { v: "nominal", t: "NOM" }, { v: "warning", t: "WARN" }, { v: "text", t: "TEXT" } ]
                                           current: hrow.fr.borderColor || ""; onChose: v => ShellState.set("hud", "frames." + hrow.modelData.id + ".borderColor", v) }
                        CustomizerPicker { options: [ { v: "", t: "F:AUTO" }, { v: "solid", t: "SOLID" }, { v: "glass", t: "GLASS" }, { v: "tinted", t: "TINT" }, { v: "none", t: "NONE" } ]
                                           current: hrow.fr.fill || ""; onChose: v => ShellState.set("hud", "frames." + hrow.modelData.id + ".fill", v) }
                        RowLayout {
                            Layout.fillWidth: true; spacing: 8
                            ParametricSlider { Layout.fillWidth: true; label: "RADIUS"; from: 0; to: 24; step: 1; unit: "px"; displayScale: 1
                                               value: hrow.fr.cornerRadius !== undefined ? Number(hrow.fr.cornerRadius) : (tab.ctx.g("cornerRadius") || 0)
                                               onMoved: v => ShellState.set("hud", "frames." + hrow.modelData.id + ".cornerRadius", v) }
                            ParametricSlider { Layout.fillWidth: true; label: "CHAMFER"; from: 0; to: 24; step: 1; unit: "px"; displayScale: 1
                                               value: hrow.fr.chamferSize !== undefined ? Number(hrow.fr.chamferSize) : (tab.ctx.g("chamferSize") || 0)
                                               onMoved: v => ShellState.set("hud", "frames." + hrow.modelData.id + ".chamferSize", v) }
                        }
                        RowLayout {
                            Layout.fillWidth: true; spacing: 8
                            ParametricSlider { Layout.fillWidth: true; label: "ANGLE"; from: 15; to: 75; step: 1; unit: "°"; displayScale: 1
                                               value: hrow.fr.chamferAngle !== undefined ? Number(hrow.fr.chamferAngle) : (tab.ctx.g("chamferAngle") || 45)
                                               onMoved: v => ShellState.set("hud", "frames." + hrow.modelData.id + ".chamferAngle", v) }
                            ParametricSlider { Layout.fillWidth: true; label: "BORDER"; from: 0; to: 4; step: 1; unit: "px"; displayScale: 1
                                               value: hrow.fr.borderSize !== undefined ? Number(hrow.fr.borderSize) : (tab.ctx.g("borderSize") !== undefined ? tab.ctx.g("borderSize") : 1)
                                               onMoved: v => ShellState.set("hud", "frames." + hrow.modelData.id + ".borderSize", v) }
                        }
                        ParametricSlider { Layout.fillWidth: true; label: "OPACITY"; from: 0; to: 1
                                           value: hrow.fr.opacity !== undefined ? Number(hrow.fr.opacity) : (tab.ctx.g("opacity") || 0.92)
                                           onMoved: v => ShellState.set("hud", "frames." + hrow.modelData.id + ".opacity", v) }
                        CustomizerChoice {
                            visible: hrow.hasCustom; text: "↺ RESET WIDGET STYLE"
                            onPicked: {
                                const H = ShellState.clone(ShellState.hud)
                                if (H.frames && H.frames[hrow.modelData.id]) {
                                    const f = H.frames[hrow.modelData.id]
                                    delete f.accent; delete f.borderColor; delete f.fill; delete f.opacity
                                    delete f.borderSize; delete f.cornerRadius; delete f.chamferSize; delete f.chamferAngle
                                    ShellState.hud = H; ShellState.scheduleSave("hud")
                                }
                            }
                        }
                    }
                }
                Rectangle { Layout.fillWidth: true; height: 1; color: Theme.hairline; opacity: 0.45 }
            }
        }
    }
}
