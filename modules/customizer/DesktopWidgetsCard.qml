pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import qs.modules.customizer.pen
import "../../services/widgets/WidgetVisuals.js" as WV

// DesktopWidgetsCard — STYLE › Desktop widgets: coding/auto toggles, edit mode, clock and visualiser layouts, the
// display-wide widget Visual, surface, tone and layout presets for the focused monitor.
CustomizerCard {
    id: desktopCard
    readonly property var widgets: WidgetLayoutService.widgetsFor(WidgetLayoutService.focusedOutput)
    function shared(field, fallback, type) {
        const list = type ? widgets.filter(w => w.type === type) : widgets
        const values = list.map(w => field === "visual" ? WV.normalize(field, w[field]) : (w[field] || fallback))
        return values.every(v => v === values[0]) ? (values[0] || "") : "mixed"
    }
    title: "Desktop widgets"
    badge: WidgetLayoutService.widgetsFor(WidgetLayoutService.focusedOutput).length > 0
        ? (WidgetLayoutService.widgetsFor(WidgetLayoutService.focusedOutput).length + " ON")
        : "OFF"
    description: "Matugen-adaptive clocks and live cards pinned to your desktop."
    TacticalToggle {
        settingsRow: true
        settingFile: "hud"
        settingPath: "codingWidgetsAuto"
        label: qsTr("Coding profile widgets")
        checked: ShellState.hud ? ShellState.hud.codingWidgetsAuto !== false : true
        onToggled: on => ShellState.set("hud", "codingWidgetsAuto", on)
    }
    TacticalToggle {
        settingsRow: true
        settingFile: "layout"
        settingPath: "contextAutoPower"
        label: qsTr("Auto power profile")
        checked: (ShellState.layout || {}).contextAutoPower === true
        onToggled: on => ShellState.set("layout", "contextAutoPower", on)
    }
    TacticalToggle {
        settingsRow: true
        // units-check: allow transient edit-mode toggle
        label: qsTr("Edit desktop widgets")
        checked: WidgetLayoutService.editMode
        onToggled: on => WidgetLayoutService.editMode = on
    }
    CustomizerPicker {
        // units-check: allow per-monitor desktop widget array helper
        label: qsTr("Clock layout") + (current === "mixed" ? qsTr(" · MIXED") : "")
        options: [
            { v: "orb", t: "ORB" }, { v: "editorial", t: "POSTER" },
            { v: "analog", t: "ANALOG" }, { v: "split", t: "SPLIT" },
            { v: "dotmatrix", t: "DOTS" }, { v: "vertical", t: "PILLAR" },
            { v: "liquid", t: "LIQUID" }
        ]
        current: desktopCard.shared("style", "orb", "clock")
        onChose: v => WidgetLayoutService.setFocusedClockStyle(v)
    }
    CustomizerPicker {
        // units-check: allow per-monitor desktop widget array helper
        label: qsTr("Visualiser style") + (current === "mixed" ? qsTr(" · MIXED") : "")
        options: [
            { v: "radial", t: "HALO" }, { v: "horizon", t: "HORIZON" },
            { v: "strands", t: "STRANDS" }, { v: "waves", t: "WAVES" },
            { v: "bars", t: "BARS" }, { v: "mirror", t: "MIRROR" },
            { v: "led", t: "LED" }, { v: "spikes", t: "SPIKES" },
            { v: "dots", t: "DOTS" }, { v: "scope", t: "SCOPE" },
            { v: "liquid", t: "LIQUID" }
        ]
        current: desktopCard.shared("style", "horizon", "visualizer")
        onChose: v => WidgetLayoutService.setFocusedVisStyle(v)
    }
    CustomizerPicker {
        // units-check: allow per-monitor desktop widget array helper
        // Apply visual to this display: patches the visual of every widget on the focused output; layouts, sizes,
        // fill, tone and data stay; an empty display stays empty
        label: qsTr("Widget visual (this display)") + (current === "mixed" ? qsTr(" · MIXED") : "")
        options: WV.VISUALS.map(v => ({ v: v, t: v.toUpperCase() }))
        current: desktopCard.shared("visual", "original")
        onChose: v => WidgetLayoutService.applyVisualToOutput(WidgetLayoutService.focusedOutput, "visual", v)
    }
    CustomizerPicker {
        // units-check: allow per-monitor desktop widget array helper
        label: qsTr("Widget surface") + (current === "mixed" ? qsTr(" · MIXED") : "")
        options: [
            { v: "tinted", t: "MATUGEN" }, { v: "glass", t: "GLASS" },
            { v: "solid", t: "SOLID" }, { v: "frameless", t: "NONE" }
        ]
        current: desktopCard.shared("fill", "tinted")
        onChose: v => WidgetLayoutService.setFocusedFill(v)
    }
    CustomizerPicker {
        // units-check: allow per-monitor desktop widget array helper
        label: qsTr("Matugen tone") + (current === "mixed" ? qsTr(" · MIXED") : "")
        options: [ { v: "prism", t: "PRISM" }, { v: "signal", t: "SIGNAL" }, { v: "mono", t: "MONO" } ]
        current: desktopCard.shared("tone", "prism")
        onChose: v => WidgetLayoutService.setFocusedTone(v)
    }
    CustomizerPicker {
        // units-check: allow per-monitor desktop widget array helper
        label: qsTr("Layout preset")
        options: [
            { v: "minimal", t: "MINIMAL" }, { v: "creator", t: "CREATOR" },
            { v: "cockpit", t: "COCKPIT" }, { v: "coding", t: "CODING" }, { v: "clear", t: "CLEAR" }
        ]
        current: ""
        onChose: v => v === "clear" ? WidgetLayoutService.clearFocused() : WidgetLayoutService.applyFocusedPreset(v)
    }
}
