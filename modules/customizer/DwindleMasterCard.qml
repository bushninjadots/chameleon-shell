pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// DwindleMasterCard — WINDOWS › LAYOUT: Dwindle split and Master share.
CustomizerCard {
    required property var tab   // HyprTab: its h/sc/dw/ma/de/an/wl shorthand, workspaceIds, liveLayout and ctx
    title: "Dwindle and master layouts"
    advanced: (tab.h.layout || "dwindle") === "scrolling" && !Object.values(tab.wl).some(l => l === "dwindle" || l === "master")   // shows itself when in use
    searchWords: "mfact orientation preserve split"
    description: "Dwindle halves the space for each new window. Master keeps one big window beside the rest."
    badge: "Master " + Math.round((Number(tab.ma.mfact) || 0.55) * 100) + "%"
    open: (tab.h.layout || "dwindle") !== "scrolling"

    RowLayout {
        Layout.fillWidth: true; spacing: 8
        TacticalToggle { settingsRow: true; label: "Dwindle keeps its split direction"; checked: tab.dw.preserve_split !== false; onToggled: on => Hypr.setHyprOption("dwindle.preserve_split", on) }
        CustomizerChoice { text: "Turn split"; hint: "Turn the split around the focused window: side by side, or one above the other"; enabled: tab.liveLayout === "dwindle" && tab.dw.preserve_split !== false; Layout.fillWidth: false; implicitWidth: 96; onPicked: Hypr.layoutMsg("togglesplit") }
    }
    CustomizerSlider {
        Layout.fillWidth: true; label: "Master window size"; from: 0.30; to: 0.70; step: 0.01
        value: tab.ma.mfact !== undefined ? Number(tab.ma.mfact) : 0.55
        onMoved: v => Hypr.setHyprOption("master.mfact", Math.round(v * 100) / 100)
    }
    CustomizerPicker {
        showLabel: true
        label: qsTr("Master window position")
        options: [ { v: "left", t: "LEFT" }, { v: "right", t: "RIGHT" }, { v: "top", t: "TOP" }, { v: "bottom", t: "BOTTOM" }, { v: "center", t: "CENTER" } ]
        current: tab.ma.orientation || "left"
        onChose: v => Hypr.setHyprOption("master.orientation", v)
    }
}
