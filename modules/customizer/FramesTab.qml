pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

ColumnLayout {
    id: framesTab
    required property var ctx
    readonly property string settingsTab: "frames"
    // the mode the shell actually draws (same fallback as ShellState.windowFocusStroke / WindowFocusOverlay)
    readonly property string frameMode: {
        const fc = (ShellState.geometry || {}).frame || {}, wf = (ShellState.geometry || {}).windowFocus || {}
        return fc.activeFrameMode || (wf.mode === "clamps" ? "brackets" : (wf.mode || "hairline"))
    }
    Layout.fillWidth: true
    spacing: 16

    CustomizerCard {
        id: bezelCard
        title: "Screen frame"
        description: "The bezel surrounds the desktop. Gap to Windows sets its minimum clearance; focus and corner geometry can require more."
        badge: bezelCard.housed ? Math.round(Number(bezelCard.bz.width) || ShellState.bezelWidth) + " PX" : "OFF"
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
        readonly property bool focusDrawn: (wf.mode || "hairline") !== "none" && framesTab.frameMode !== "none"
        readonly property real focusPad: ShellState.windowFocusPadding !== undefined ? ShellState.windowFocusPadding : (wf.padding !== undefined ? Number(wf.padding) : 6)
        readonly property real focusStroke: ShellState.windowFocusStroke !== undefined ? ShellState.windowFocusStroke : Math.max(1, Number(wf.thickness) || 1)
        readonly property real clearance: ShellState.bezelHairlineClearance !== undefined ? ShellState.bezelHairlineClearance : 1
        readonly property real gap: Math.min(ShellState.bezelEdges.gapX, ShellState.bezelEdges.gapY)
        readonly property real minGap: Math.ceil(ShellState.focusOuterExtent(Hypr.decorationValue("border_size", 1)) + clearance)   // WF-10: what Hyprland reserves
        readonly property bool gapConflict: housed && focusDrawn && gap < minGap

        function setCorner(style, size) {
            const s = style === "square" ? 0 : Math.max(1, Math.round(size || bezelCard.cornerSize || 8))
            ShellState.set("geometry", "bezel.innerChamfer", style === "cut" ? s : 0)
            ShellState.set("geometry", "bezel.innerRadius", style === "round" ? s : 0)
        }

        // the frame is a plain plate + rim: one switch, and the Width slider below sets how thick it is
        // (the old mode names stay in the state so presets keep working)
        TacticalToggle { settingsRow: true
            label: "Screen frame"
            checked: bezelCard.housed
            onToggled: on => {
                ShellState.set("geometry", "bezel.mode", on ? (bezelCard.bz.mode && bezelCard.bz.mode !== "off" ? bezelCard.bz.mode : "solid") : "off")
                ShellState.set("geometry", "bezel.enabled", on)
                if (on && !(Number(bezelCard.bz.width) > 0)) ShellState.set("geometry", "bezel.width", 12)
            }
        }
        FrameModeCard { visible: bezelCard.housed; Layout.fillWidth: true }
        CustomizerSlider {
            visible: bezelCard.housed
            Layout.fillWidth: true; label: "Width (sides)"; from: 2; to: 24; step: 1; unit: "px"; displayScale: 1
            value: bezelCard.bz.width !== undefined ? Number(bezelCard.bz.width) : 10
            onMoved: v => ShellState.set("geometry", "bezel.width", v)
        }
        CustomizerSlider {                                  // top & bottom thickness; a bar merged into that edge sets its own
            visible: bezelCard.housed
            Layout.fillWidth: true; label: "Height (top & bottom)"; from: 2; to: 48; step: 1; unit: "px"; displayScale: 1
            value: ShellState.bezelEdges.height
            onMoved: v => ShellState.set("geometry", "bezel.height", v)
        }
        CustomizerLabel { visible: bezelCard.housed; text: "CORNERS"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
        CustomizerPicker {
            visible: bezelCard.housed
            options: [ { v: "square", t: "SQUARE" }, { v: "round", t: "ROUND" }, { v: "cut", t: "CUT 45°" } ]
            current: bezelCard.cornerStyle
            onChose: v => bezelCard.setCorner(v, bezelCard.cornerSize)
        }
        CustomizerSlider {
            visible: bezelCard.housed && bezelCard.cornerStyle !== "square"
            Layout.fillWidth: true; label: "Corner size"; from: 1; to: 28; step: 1; unit: "px"; displayScale: 1
            value: bezelCard.cornerSize
            onMoved: v => bezelCard.setCorner(bezelCard.cornerStyle, v)
        }
        CustomizerSlider {
            visible: bezelCard.housed
            Layout.fillWidth: true; label: "Window spacing (sides)"; from: 0; to: 32; step: 1; unit: "px"; displayScale: 1
            value: ShellState.bezelEdges.gapX
            onMoved: v => ShellState.set("geometry", "bezel.innerGapX", v)
        }
        CustomizerSlider {
            visible: bezelCard.housed
            Layout.fillWidth: true; label: "Window spacing (top & bottom)"; from: 0; to: 32; step: 1; unit: "px"; displayScale: 1
            value: ShellState.bezelEdges.gapY
            onMoved: v => ShellState.set("geometry", "bezel.innerGapY", v)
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
                color: bezelCard.gapConflict ? Theme.warning : Theme.muted; font.pixelSize: Theme.sizeRead
            }
        }
        RowLayout {
            visible: bezelCard.gapConflict
            Layout.fillWidth: true; spacing: 6
            HazardBar { variant: "warning"; Layout.preferredWidth: 28; Layout.preferredHeight: 8 }
            CustomizerLabel {
                Layout.fillWidth: true; elide: Text.ElideRight
                text: "[!] The compositor adds clearance for the focus frame."
                color: Theme.warning; font.pixelSize: Theme.sizeRead
            }
            CustomizerChoice {
                Layout.fillWidth: false; implicitWidth: 66
                enabled: bezelCard.minGap <= 32
                text: "SET GAP " + bezelCard.minGap
                onPicked: { ShellState.set("geometry", "bezel.innerGapX", Math.max(bezelCard.minGap, ShellState.bezelEdges.gapX)); ShellState.set("geometry", "bezel.innerGapY", Math.max(bezelCard.minGap, ShellState.bezelEdges.gapY)) }
            }
        }

        TacticalToggle { settingsRow: true;
            label: "Keep bezel on preset load"
            checked: bezelCard.bz.lockAcrossPresets === true
            onToggled: on => ShellState.set("geometry", "bezel.lockAcrossPresets", on)
        }
    }


    CustomizerCard {
        title: "Gaps"
        description: "Edit compositor values in Hypr. The bezel can add clearance."
        CustomizerLabel {
            Layout.fillWidth: true; wrapMode: Text.Wrap; color: Theme.textSecondary
            text: "Rounding " + framesTab.ctx.rounding + " px · Border " + framesTab.ctx.borderSize
                + " px · Inner gaps " + framesTab.ctx.gapsIn + " px · Outer baseline " + framesTab.ctx.gapsOut + " px"
        }
        CustomizerLabel {
            visible: Hypr.perimeterManaged
            color: Theme.textSecondary
            text: "Effective outer gap (top/right/bottom/left): " + ["top", "right", "bottom", "left"]
                .map(edge => Hypr.edgeValue(Hypr.effectiveGaps, edge)).join(" / ") + " px"
        }
        CustomizerChoice { text: "OPEN HYPR SETTINGS"; onPicked: Ui.settingsTab = "hypr" }
    }

    CustomizerCard {
        title: "Window frames"
        description: "These frames are drawn by Chameleon. Linked geometry follows the bezel or top bar. The bracket length applies in Brackets mode."
        badge: framesTab.frameMode.toUpperCase()
        CustomizerLabel { text: "ACTIVE FRAME MODE"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
        CustomizerPicker {
            options: [ { v: "none", t: "NONE" }, { v: "hairline", t: "HAIR" }, { v: "brackets", t: "BRACK" }, { v: "double-bevel", t: "BEVEL" }, { v: "stepped", t: "STEP" } ]
            current: framesTab.frameMode
            onChose: v => {
                ShellState.set("geometry", "frame.activeFrameMode", v)
                ShellState.set("geometry", "windowFocus.mode", v === "brackets" ? "clamps" : v)
            }
        }
        CustomizerLabel { text: "UNFOCUSED WINDOW FRAMES"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
        CustomizerPicker {
            options: [ { v: "none", t: "NONE" }, { v: "hairline", t: "HAIRLINE" }, { v: "ticks", t: "CORNER TICKS" } ]
            current: ((ShellState.geometry || {}).frame || {}).unfocusedFrameMode || "ticks"
            onChose: v => { ShellState.set("geometry", "frame.unfocusedFrameMode", v); ShellState.set("hud", "multiWindow", v !== "none") }
        }
        CustomizerLabel { text: "OVERLAY COLOR"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
        CustomizerPicker {
            options: [ { v: "", t: "AUTO" }, { v: "signal", t: "SIG" }, { v: "nominal", t: "NOM" }, { v: "text", t: "TEXT" }, { v: "hairline", t: "HAIR" } ]
            current: (ShellState.geometry.windowFocus || {}).color || ""
            onChose: v => ShellState.set("geometry", "windowFocus.color", v)
        }
        TacticalToggle { settingsRow: true;
            label: "Link frame geometry"
            checked: ((ShellState.geometry || {}).frame || {}).linkFrameGeometry !== false
            onToggled: on => ShellState.set("geometry", "frame.linkFrameGeometry", on)
        }
        RowLayout {
            visible: ((ShellState.geometry || {}).frame || {}).linkFrameGeometry === false
            Layout.fillWidth: true; spacing: 8
            CustomizerSlider { Layout.fillWidth: true; label: "Frame chamfer"; to: 24; step: 1; unit: "px"; displayScale: 1
                               value: ((ShellState.geometry || {}).frame || {}).frameChamfer !== undefined ? Number(ShellState.geometry.frame.frameChamfer) : 8
                               onMoved: v => ShellState.set("geometry", "frame.frameChamfer", v) }
            CustomizerSlider { Layout.fillWidth: true; label: "Frame radius"; to: 24; step: 1; unit: "px"; displayScale: 1
                               value: ((ShellState.geometry || {}).frame || {}).frameRadius !== undefined ? Number(ShellState.geometry.frame.frameRadius) : 0
                               onMoved: v => ShellState.set("geometry", "frame.frameRadius", v) }
        }
        RowLayout {
            Layout.fillWidth: true; spacing: 8
            CustomizerSlider { Layout.fillWidth: true; label: "Padding"; to: 32; step: 1; unit: "px"; displayScale: 1; value: ShellState.windowFocusPadding
                               onMoved: v => ShellState.set("geometry", "windowFocus.padding", v) }
            CustomizerSlider { Layout.fillWidth: true; label: "Stroke"; from: 1; to: 4; step: 1; unit: "px"; displayScale: 1; value: ShellState.windowFocusStroke
                               onMoved: v => { ShellState.set("geometry", "windowFocus.thickness", v); ShellState.set("geometry", "frame.frameStrokeWidth", v) } }
        }
        CustomizerCard {
            title: "Advanced"
            open: false
            visible: framesTab.frameMode === "brackets"
            CustomizerSlider { Layout.fillWidth: true; label: "Bracket length"; from: 6; to: 32; step: 1; unit: "px"; displayScale: 1
                               value: ((ShellState.geometry || {}).frame || {}).bracketLength !== undefined ? Number(ShellState.geometry.frame.bracketLength) : 16
                               onMoved: v => ShellState.set("geometry", "frame.bracketLength", v) }
        }
        RowLayout {
            Layout.fillWidth: true; spacing: 8
            TacticalToggle { settingsRow: true; label: "Nameplate"; checked: ((ShellState.geometry || {}).frame || {}).showFrameTab !== false; onToggled: on => ShellState.set("geometry", "frame.showFrameTab", on) }
            TacticalToggle { settingsRow: true; label: "Coordinates"; checked: ((ShellState.geometry || {}).frame || {}).showFrameCoords !== false; onToggled: on => ShellState.set("geometry", "frame.showFrameCoords", on) }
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

    CustomizerCard {
        title: "HUD widgets"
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
                    TacticalToggle { settingsRow: true; label: ""; checked: hrow.fr.visible === true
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
                    color: "transparent"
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
                            CustomizerSlider { Layout.fillWidth: true; label: "Radius"; from: 0; to: 24; step: 1; unit: "px"; displayScale: 1
                                               value: hrow.fr.cornerRadius !== undefined ? Number(hrow.fr.cornerRadius) : (framesTab.ctx.g("cornerRadius") || 0)
                                               onMoved: v => ShellState.set("hud", "frames." + hrow.modelData.id + ".cornerRadius", v) }
                            CustomizerSlider { Layout.fillWidth: true; label: "Chamfer"; from: 0; to: 24; step: 1; unit: "px"; displayScale: 1
                                               value: hrow.fr.chamferSize !== undefined ? Number(hrow.fr.chamferSize) : (framesTab.ctx.g("chamferSize") || 0)
                                               onMoved: v => ShellState.set("hud", "frames." + hrow.modelData.id + ".chamferSize", v) }
                        }
                        RowLayout {
                            Layout.fillWidth: true; spacing: 8
                            CustomizerSlider { Layout.fillWidth: true; label: "Angle"; from: 15; to: 75; step: 1; unit: "°"; displayScale: 1
                                               value: hrow.fr.chamferAngle !== undefined ? Number(hrow.fr.chamferAngle) : (framesTab.ctx.g("chamferAngle") || 45)
                                               onMoved: v => ShellState.set("hud", "frames." + hrow.modelData.id + ".chamferAngle", v) }
                            CustomizerSlider { Layout.fillWidth: true; label: "Border"; from: 0; to: 4; step: 1; unit: "px"; displayScale: 1
                                               value: hrow.fr.borderSize !== undefined ? Number(hrow.fr.borderSize) : (framesTab.ctx.g("borderSize") !== undefined ? framesTab.ctx.g("borderSize") : 1)
                                               onMoved: v => ShellState.set("hud", "frames." + hrow.modelData.id + ".borderSize", v) }
                        }
                        CustomizerSlider { Layout.fillWidth: true; label: "Opacity"; from: 0; to: 1
                                           value: hrow.fr.opacity !== undefined ? Number(hrow.fr.opacity) : (framesTab.ctx.g("opacity") ?? 0.92)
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
