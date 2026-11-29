pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

ColumnLayout {
    id: framesTab
    required property var ctx
    Layout.fillWidth: true
    spacing: 7

    // ── 0. VIEWPORT BEZEL (CHAM-21/25) ──
    CustomizerCard {
        id: bezelCard
        title: "VIEWPORT BEZEL"
        description: "The bezel surrounds the desktop. Gap to Windows sets its minimum clearance; focus and corner geometry can require more."
        badge: (bezelCard.bz.mode || "off").toUpperCase()
        readonly property var bz: (ShellState.geometry && ShellState.geometry.bezel) || ({})
        readonly property bool housed: ShellState.bezelWidth > 0
        // corner style is derived from which size is non-zero; setCorner always zeroes the other one
        // resolved sizes (bar fallback included), same precedence as Geometry.bezelCorner: chamfer wins
        readonly property real effCh: ShellState.bezelInnerChamfer !== undefined ? Number(ShellState.bezelInnerChamfer) : (Number(bz.innerChamfer) || 0)
        readonly property real effR: ShellState.bezelInnerRadius !== undefined ? Number(ShellState.bezelInnerRadius) : (Number(bz.innerRadius) || 0)
        readonly property string cornerStyle: effCh > 0 ? "cut" : effR > 0 ? "round" : "square"
        readonly property real cornerSize: cornerStyle === "cut" ? effCh : cornerStyle === "round" ? effR : 0
        // gap vs focus frame: the focus line must clear the rim by at least 1px
        readonly property var wf: (ShellState.geometry && ShellState.geometry.windowFocus) || ({})
        readonly property bool focusDrawn: (wf.mode || "hairline") !== "none" && ((ShellState.geometry.frame || {}).activeFrameMode || "brackets") !== "none"
        readonly property real focusPad: ShellState.windowFocusPadding !== undefined ? ShellState.windowFocusPadding : (wf.padding !== undefined ? Number(wf.padding) : 6)
        readonly property real focusStroke: ShellState.windowFocusStroke !== undefined ? ShellState.windowFocusStroke : Math.max(1, Number(wf.thickness) || 1)
        readonly property real clearance: ShellState.bezelHairlineClearance !== undefined ? ShellState.bezelHairlineClearance : 1
        readonly property real gap: ShellState.bezelInnerGap
        readonly property real minGap: Math.ceil(focusPad + focusStroke + clearance)
        readonly property bool gapConflict: housed && focusDrawn && gap < minGap

        function setCorner(style, size) {
            const s = style === "square" ? 0 : Math.max(1, Math.round(size || bezelCard.cornerSize || 8))
            ShellState.set("geometry", "bezel.innerChamfer", style === "cut" ? s : 0)
            ShellState.set("geometry", "bezel.innerRadius", style === "round" ? s : 0)
        }

        CustomizerLabel { text: "HOUSING"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
        CustomizerPicker {
            options: [ { v: "off", t: "OFF" }, { v: "hairline", t: "HAIRLINE" }, { v: "solid", t: "SOLID" }, { v: "cockpit", t: "COCKPIT" } ]
            current: bezelCard.housed ? bezelCard.bz.mode : "off"
            onChose: v => {
                const seed = !(Number(bezelCard.bz.width) > 0)   // keep a tuned width across modes
                ShellState.set("geometry", "bezel.mode", v)
                ShellState.set("geometry", "bezel.enabled", v !== "off")
                if (seed && v !== "off") ShellState.set("geometry", "bezel.width", v === "hairline" ? 8 : v === "solid" ? 12 : 18)
            }
        }
        CustomizerSlider {
            visible: bezelCard.housed
            Layout.fillWidth: true; label: "WIDTH"; from: 2; to: 24; step: 1; unit: "px"; displayScale: 1
            value: bezelCard.bz.width !== undefined ? Number(bezelCard.bz.width) : 10
            onMoved: v => ShellState.set("geometry", "bezel.width", v)
        }
        CustomizerLabel { visible: bezelCard.housed; text: "CORNERS"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
        CustomizerPicker {
            visible: bezelCard.housed
            options: [ { v: "square", t: "SQUARE" }, { v: "round", t: "ROUND" }, { v: "cut", t: "CUT 45°" } ]
            current: bezelCard.cornerStyle
            onChose: v => bezelCard.setCorner(v, bezelCard.cornerSize)
        }
        CustomizerSlider {
            visible: bezelCard.housed && bezelCard.cornerStyle !== "square"
            Layout.fillWidth: true; label: "CORNER SIZE"; from: 1; to: 28; step: 1; unit: "px"; displayScale: 1
            value: bezelCard.cornerSize
            onMoved: v => bezelCard.setCorner(bezelCard.cornerStyle, v)
        }
        CustomizerSlider {
            visible: bezelCard.housed
            Layout.fillWidth: true; label: "GAP TO WINDOWS"; from: 0; to: 32; step: 1; unit: "px"; displayScale: 1
            value: bezelCard.gap
            onMoved: v => ShellState.set("geometry", "bezel.innerGap", v)
        }

        // Section gauge at 2×: plate | rim | gap (focus line inside it) | window
        RowLayout {
            visible: bezelCard.housed
            Layout.fillWidth: true; spacing: 8
            Item {
                id: gauge
                Layout.preferredWidth: 132; Layout.preferredHeight: 12
                readonly property real s: 2
                readonly property real plateW: Math.min(ShellState.bezelWidth, 16) * s
                readonly property real winX: plateW + bezelCard.gap * s
                readonly property real focusX: winX - (bezelCard.focusPad + bezelCard.focusStroke) * s
                Rectangle { x: 0; width: gauge.plateW; height: parent.height; color: Theme.base }
                Rectangle { x: gauge.plateW - 1; width: 1; height: parent.height; color: Theme.hairline }
                Rectangle { x: gauge.winX; width: Math.max(0, gauge.width - gauge.winX); height: parent.height; color: Theme.surface }
                Rectangle {                                       // overlap of the focus line with the plate
                    visible: bezelCard.gapConflict && gauge.focusX < gauge.plateW
                    x: Math.max(0, gauge.focusX); width: Math.max(0, gauge.plateW - x); height: parent.height
                    color: Theme.warning; opacity: 0.35
                }
                Rectangle {
                    visible: bezelCard.focusDrawn
                    x: Math.max(0, gauge.focusX); width: bezelCard.focusStroke * gauge.s; height: parent.height
                    color: bezelCard.gapConflict ? Theme.warning : Theme.signal
                }
            }
            CustomizerLabel {
                Layout.fillWidth: true
                text: bezelCard.focusDrawn ? "Requested gap: " + bezelCard.gap + " px" : "Focus frame off"
                color: bezelCard.gapConflict ? Theme.warning : Theme.muted; font.pixelSize: Theme.sizeXs
            }
        }
        RowLayout {
            visible: bezelCard.gapConflict
            Layout.fillWidth: true; spacing: 6
            HazardBar { variant: "warning"; Layout.preferredWidth: 28; Layout.preferredHeight: 8 }
            CustomizerLabel {
                Layout.fillWidth: true; elide: Text.ElideRight
                text: "[!] The compositor adds clearance for the focus frame."
                color: Theme.warning; font.pixelSize: Theme.sizeXs
            }
            CustomizerChoice {
                Layout.fillWidth: false; implicitWidth: 66
                enabled: bezelCard.minGap <= 32
                text: "SET GAP " + bezelCard.minGap
                onPicked: ShellState.set("geometry", "bezel.innerGap", bezelCard.minGap)
            }
        }

        TacticalToggle {
            visible: bezelCard.housed
            label: "VERNIER TICKS"
            checked: bezelCard.bz.vernierTicks !== false
            onToggled: on => ShellState.set("geometry", "bezel.vernierTicks", on)
        }
        FrameModeCard { visible: bezelCard.housed; Layout.fillWidth: true }   // CHAM-27: replaces MERGE BARS INTO BEZEL
        TacticalToggle {
            label: "KEEP BEZEL ON PRESET LOAD"
            checked: bezelCard.bz.lockAcrossPresets === true
            onToggled: on => ShellState.set("geometry", "bezel.lockAcrossPresets", on)
        }
    }


    // ── 1. HYPRLAND WINDOW CORNERS & BORDERS ──
    CustomizerCard {
        title: "HYPRLAND WINDOW CORNERS & BORDERS"
        description: "These controls style application windows. Auto uses the compositor’s configured colour. Outer gaps are managed while the bezel or docked HUD is on."
        badge: "R" + framesTab.ctx.rounding + " · " + framesTab.ctx.borderSize + "PX"
        RowLayout {
            Layout.fillWidth: true; spacing: 8
            CustomizerSlider { Layout.fillWidth: true; label: "ROUNDING"; to: 24; step: 1; unit: "px"; displayScale: 1; value: framesTab.ctx.rounding
                               onMoved: v => Hypr.setHyprOption("decoration.rounding", v) }
            CustomizerSlider { Layout.fillWidth: true; label: "CORNER POWER"; enabled: framesTab.ctx.rounding > 0; from: 1.5; to: 6.0; step: 0.5; unit: ""; displayScale: 1; value: framesTab.ctx.roundingPower
                               onMoved: v => Hypr.setHyprOption("decoration.rounding_power", v) }
        }
        RowLayout {
            Layout.fillWidth: true; spacing: 8
            CustomizerSlider { Layout.fillWidth: true; label: "WINDOW BORDER"; from: 0; to: 6; step: 1; unit: "px"; displayScale: 1; value: framesTab.ctx.borderSize
                               onMoved: v => Hypr.setHyprOption("decoration.border_size", v) }
            CustomizerSlider { Layout.fillWidth: true; label: "BORDER ANGLE"; enabled: framesTab.ctx.borderSize > 0 && !["auto", "none"].includes(framesTab.ctx.activeBorderRole); from: 0; to: 360; step: 5; unit: "°"; displayScale: 1; value: framesTab.ctx.borderAngle
                               onMoved: v => framesTab.ctx.applyHyprBorder("angle", framesTab.ctx.activeBorderRole, v) }
        }
        CustomizerLabel { text: "ACTIVE BORDER COLOR"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
        CustomizerPicker {
            options: [ { v: "auto", t: "AUTO" }, { v: "signal", t: "SIG" }, { v: "nominal", t: "NOM" },
                       { v: "warning", t: "WARN" }, { v: "text", t: "TEXT" }, { v: "hairline", t: "HAIR" }, { v: "none", t: "NONE" } ]
            current: framesTab.ctx.activeBorderRole
            onChose: v => framesTab.ctx.applyHyprBorder("active", v, framesTab.ctx.borderAngle)
        }
        CustomizerLabel { text: "INACTIVE BORDER COLOR"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
        CustomizerPicker {
            options: [ { v: "auto", t: "AUTO" }, { v: "hairline", t: "HAIR" }, { v: "muted", t: "MUTE" }, { v: "base", t: "BASE" }, { v: "none", t: "NONE" } ]
            current: framesTab.ctx.inactiveBorderRole
            onChose: v => framesTab.ctx.applyHyprBorder("inactive", v, framesTab.ctx.borderAngle)
        }
        RowLayout {
            Layout.fillWidth: true; spacing: 8
            CustomizerSlider { Layout.fillWidth: true; label: "OUTER GAPS"; enabled: !Hypr.perimeterManaged; to: 48; step: 1; unit: "px"; displayScale: 1; value: framesTab.ctx.gapsOut
                               onMoved: v => Hypr.setHyprOption("decoration.gaps_out", v) }
            CustomizerSlider { Layout.fillWidth: true; label: "INNER GAPS"; to: 24; step: 1; unit: "px"; displayScale: 1; value: framesTab.ctx.gapsIn
                               onMoved: v => Hypr.setHyprOption("decoration.gaps_in", v) }
        }
    }

    // ── 2. UNIFIED WINDOW & HUD FRAMES ──
    CustomizerCard {
        title: "UNIFIED WINDOW & HUD FRAMES"
        description: "These frames are drawn by Chameleon. Linked geometry follows the bezel or top bar. The bracket length applies in Brackets mode."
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
            CustomizerSlider { Layout.fillWidth: true; label: "FRAME CHAMFER"; to: 24; step: 1; unit: "px"; displayScale: 1
                               value: ((ShellState.geometry || {}).frame || {}).frameChamfer !== undefined ? Number(ShellState.geometry.frame.frameChamfer) : 8
                               onMoved: v => ShellState.set("geometry", "frame.frameChamfer", v) }
            CustomizerSlider { Layout.fillWidth: true; label: "FRAME RADIUS"; to: 24; step: 1; unit: "px"; displayScale: 1
                               value: ((ShellState.geometry || {}).frame || {}).frameRadius !== undefined ? Number(ShellState.geometry.frame.frameRadius) : 0
                               onMoved: v => ShellState.set("geometry", "frame.frameRadius", v) }
        }
        RowLayout {
            Layout.fillWidth: true; spacing: 8
            CustomizerSlider { Layout.fillWidth: true; label: "PADDING"; to: 32; step: 1; unit: "px"; displayScale: 1; value: ShellState.windowFocusPadding
                               onMoved: v => ShellState.set("geometry", "windowFocus.padding", v) }
            CustomizerSlider { Layout.fillWidth: true; label: "STROKE"; from: 1; to: 4; step: 1; unit: "px"; displayScale: 1; value: ShellState.windowFocusStroke
                               onMoved: v => { ShellState.set("geometry", "windowFocus.thickness", v); ShellState.set("geometry", "frame.frameStrokeWidth", v) } }
            CustomizerSlider { Layout.fillWidth: true; label: "BRACKET"; from: 6; to: 32; step: 1; unit: "px"; displayScale: 1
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
        description: "Switch widgets on or off here. Open a widget’s style settings to override its inherited frame."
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
                               { v: "stepped", t: "STEP" }, { v: "hairline", t: "HAIR" }, { v: "frameless", t: "FRAMELESS" } ]
                    current: hrow.fr.style || "cockpit"
                    onChose: v => ShellState.set("hud", "frames." + hrow.modelData.id + ".style", v)
                }
                Rectangle {
                    visible: hrow.styleOpen; Layout.fillWidth: true
                    implicitHeight: hStyleCol.implicitHeight + 10
                    color: Theme.base; border.width: 1; border.color: Theme.signal
                    ColumnLayout {
                        id: hStyleCol
                        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 6; topMargin: 5 }
                        spacing: 5
                        CustomizerPicker { options: [ { v: "", t: "A:AUTO" }, { v: "signal", t: "SIG" }, { v: "nominal", t: "NOM" }, { v: "warning", t: "WARN" }, { v: "text", t: "TEXT" } ]
                                           current: hrow.fr.accent || ""; onChose: v => ShellState.set("hud", "frames." + hrow.modelData.id + ".accent", v) }
                        CustomizerPicker { options: [ { v: "", t: "B:AUTO" }, { v: "hairline", t: "HAIR" }, { v: "signal", t: "SIG" }, { v: "nominal", t: "NOM" }, { v: "warning", t: "WARN" }, { v: "text", t: "TEXT" } ]
                                           current: hrow.fr.borderColor || ""; onChose: v => ShellState.set("hud", "frames." + hrow.modelData.id + ".borderColor", v) }
                        CustomizerPicker { options: [ { v: "", t: "F:AUTO" }, { v: "solid", t: "SOLID" }, { v: "glass", t: "GLASS" }, { v: "tinted", t: "TINT" }, { v: "none", t: "NONE" } ]
                                           current: hrow.fr.fill || ""; onChose: v => ShellState.set("hud", "frames." + hrow.modelData.id + ".fill", v) }
                        RowLayout {
                            Layout.fillWidth: true; spacing: 8
                            CustomizerSlider { Layout.fillWidth: true; label: "RADIUS"; from: 0; to: 24; step: 1; unit: "px"; displayScale: 1
                                               value: hrow.fr.cornerRadius !== undefined ? Number(hrow.fr.cornerRadius) : (framesTab.ctx.g("cornerRadius") || 0)
                                               onMoved: v => ShellState.set("hud", "frames." + hrow.modelData.id + ".cornerRadius", v) }
                            CustomizerSlider { Layout.fillWidth: true; label: "CHAMFER"; from: 0; to: 24; step: 1; unit: "px"; displayScale: 1
                                               value: hrow.fr.chamferSize !== undefined ? Number(hrow.fr.chamferSize) : (framesTab.ctx.g("chamferSize") || 0)
                                               onMoved: v => ShellState.set("hud", "frames." + hrow.modelData.id + ".chamferSize", v) }
                        }
                        RowLayout {
                            Layout.fillWidth: true; spacing: 8
                            CustomizerSlider { Layout.fillWidth: true; label: "ANGLE"; from: 15; to: 75; step: 1; unit: "°"; displayScale: 1
                                               value: hrow.fr.chamferAngle !== undefined ? Number(hrow.fr.chamferAngle) : (framesTab.ctx.g("chamferAngle") || 45)
                                               onMoved: v => ShellState.set("hud", "frames." + hrow.modelData.id + ".chamferAngle", v) }
                            CustomizerSlider { Layout.fillWidth: true; label: "BORDER"; from: 0; to: 4; step: 1; unit: "px"; displayScale: 1
                                               value: hrow.fr.borderSize !== undefined ? Number(hrow.fr.borderSize) : (framesTab.ctx.g("borderSize") !== undefined ? framesTab.ctx.g("borderSize") : 1)
                                               onMoved: v => ShellState.set("hud", "frames." + hrow.modelData.id + ".borderSize", v) }
                        }
                        CustomizerSlider { Layout.fillWidth: true; label: "OPACITY"; from: 0; to: 1
                                           value: hrow.fr.opacity !== undefined ? Number(hrow.fr.opacity) : (framesTab.ctx.g("opacity") || 0.92)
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
                Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.hairline; opacity: 0.45 }
            }
        }
    }
}
