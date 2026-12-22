pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// ScrollingLayoutCard — WINDOWS › LAYOUT: scrolling tape geometry.
CustomizerCard {
    required property var tab   // HyprTab: its h/sc/dw/ma/de/an/wl shorthand, workspaceIds, liveLayout and ctx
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
    GridLayout {
        Layout.fillWidth: true; columnSpacing: 6; rowSpacing: 4
        columns: width < 460 ? 1 : 3
        TacticalToggle { settingsRow: true; label: "1-col full"; checked: tab.sc.fullscreen_on_one_column !== false; onToggled: on => Hypr.setHyprOption("scrolling.fullscreen_on_one_column", on) }
        TacticalToggle { settingsRow: true; label: "Follow"; checked: tab.sc.follow_focus !== false; onToggled: on => Hypr.setHyprOption("scrolling.follow_focus", on) }
        TacticalToggle { settingsRow: true; label: "Wrap"; checked: tab.sc.wrap_focus !== false; onToggled: on => Hypr.setHyprOption("scrolling.wrap_focus", on) }
    }
}
