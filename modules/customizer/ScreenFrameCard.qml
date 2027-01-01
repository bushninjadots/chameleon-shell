pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// ScreenFrameCard — BAR › SCREEN FRAME: the screen frame plate, corners, window gaps, the gap gauge and moving with music.
CustomizerCard {
    id: bezelCard
    required property var ctx
    readonly property string frameMode: ShellState.windowFrameMode
    title: "Screen frame"
    searchWords: "border outline bezel thickness frame moves with music swell effects"
    description: qsTr("One frame around the whole screen. The bars can be part of it, and it can swell with your music.")
    badge: bezelCard.housed ? Math.round(Number(bezelCard.bz.width) || ShellState.bezelWidth) + " px" : "Off"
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
    readonly property bool focusDrawn: (wf.mode || "hairline") !== "none" && frameMode !== "none"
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
        onToggled: on => ctx.setScreenFrame(on)
        // one unit: mode + enabled + width; a single-path reset would leave a half-switched frame
        resetOffered: bezelCard.housed
        resetAction: () => ctx.setScreenFrame(false)
    }
    ScreenFrameBorder { visible: bezelCard.housed }
    FrameModeCard { visible: bezelCard.housed; Layout.fillWidth: true }
    CustomizerSlider {
        visible: bezelCard.housed
        Layout.fillWidth: true; label: "Left & right thickness"; from: 2; to: 24; step: 1; unit: "px"; displayScale: 1
        value: bezelCard.bz.width !== undefined ? Number(bezelCard.bz.width) : 10
        onMoved: v => ShellState.set("geometry", "bezel.width", v)
    }
    CustomizerSlider {                                  // tabs is the only frame mode that uses the plate thickness
        visible: bezelCard.housed
        enabled: ShellState.frameModeOf("top") === "tabs" || ShellState.frameModeOf("bottom") === "tabs"
        Layout.fillWidth: true; label: "Top & bottom thickness"; from: 2; to: 48; step: 1; unit: "px"; displayScale: 1
        value: ShellState.bezelEdges.height
        onMoved: v => ShellState.set("geometry", "bezel.height", v)
    }
    CustomizerLabel {
        visible: bezelCard.housed && !(ShellState.frameModeOf("top") === "tabs" || ShellState.frameModeOf("bottom") === "tabs")
        text: qsTr("Only used while a bar joins the frame with Tabs.")
        color: Theme.textSecondary; font.pixelSize: Theme.sizeText; wrapMode: Text.Wrap; Layout.fillWidth: true
    }
    CustomizerSlider {
        visible: bezelCard.housed
        Layout.fillWidth: true; label: "Left & right window gap"; from: 0; to: 32; step: 1; unit: "px"; displayScale: 1
        value: ShellState.bezelEdges.gapX
        onMoved: v => ShellState.set("geometry", "bezel.innerGapX", v)
    }
    CustomizerSlider {
        visible: bezelCard.housed
        Layout.fillWidth: true; label: "Top & bottom window gap"; from: 0; to: 32; step: 1; unit: "px"; displayScale: 1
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
            Rectangle {
                visible: ShellState.bezelFinish.border !== "none"
                width: ShellState.bezelFinish.borderWidth * gauge.s
                x: gauge.plateW - width / 2
                height: parent.height
                color: Theme.namedColor(ShellState.bezelFinish.borderColor, Theme.hairline)
            }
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
            text: bezelCard.focusDrawn ? "Gap between frame and windows: " + bezelCard.gap + " px" : "No frame on the focused window"
            color: bezelCard.gapConflict ? Theme.warning : Theme.muted; font.pixelSize: Theme.sizeText
        }
    }
    RowLayout {
        visible: bezelCard.gapConflict
        Layout.fillWidth: true; spacing: 6
        HazardBar { variant: "warning"; Layout.preferredWidth: 28; Layout.preferredHeight: 8 }
        CustomizerLabel {
            Layout.fillWidth: true; wrapMode: Text.WordWrap
            text: "[!] The gap is too small for the window frame, so Hyprland makes it wider."
            color: Theme.warning; font.pixelSize: Theme.sizeText
        }
        CustomizerChoice {
            Layout.fillWidth: false; implicitWidth: 66
            enabled: bezelCard.minGap <= 32
            text: "Set gap " + bezelCard.minGap
            onPicked: { ShellState.set("geometry", "bezel.innerGapX", Math.max(bezelCard.minGap, ShellState.bezelEdges.gapX)); ShellState.set("geometry", "bezel.innerGapY", Math.max(bezelCard.minGap, ShellState.bezelEdges.gapY)) }
        }
    }

    CustomizerMore {
        visible: bezelCard.housed
        text: qsTr("Fill and corners")
        ScreenFrameFinish {}
        CustomizerPicker {
            showLabel: true
            label: qsTr("Screen frame corners")
            options: [ { v: "square", t: "SQUARE" }, { v: "round", t: "ROUND" }, { v: "cut", t: "CUT 45°" } ]
            current: bezelCard.cornerStyle
            onChose: v => bezelCard.setCorner(v, bezelCard.cornerSize)
            // setCorner writes radius AND chamfer; resetting one would leave the other at the old style
            resetAction: () => bezelCard.setCorner("round", 10)
        }
        CustomizerSlider {
            visible: bezelCard.cornerStyle !== "square"
            Layout.fillWidth: true; label: "Screen frame corner size"; from: 1; to: 28; step: 1; unit: "px"; displayScale: 1
            value: bezelCard.cornerSize
            onMoved: v => bezelCard.setCorner(bezelCard.cornerStyle, v)
            resetAction: () => bezelCard.setCorner("round", 10)
        }
    }

    FrameMusicSection { visible: bezelCard.housed }
    FrameFxSection { visible: bezelCard.housed }

    TacticalToggle { settingsRow: true;
        label: qsTr("Keep my screen frame when I pick a look")
        checked: bezelCard.bz.lockAcrossPresets === true
        onToggled: on => ShellState.set("geometry", "bezel.lockAcrossPresets", on)
    }
}
