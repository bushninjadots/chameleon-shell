pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// DwindleMasterCard — WINDOWS › LAYOUT: Dwindle split and Master share.
CustomizerCard {
    required property var tab   // HyprTab: its h/sc/dw/ma/de/an/wl shorthand, workspaceIds, liveLayout and ctx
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
        showLabel: true
        label: qsTr("Orientation")
        options: [ { v: "left", t: "LEFT" }, { v: "right", t: "RIGHT" }, { v: "top", t: "TOP" }, { v: "bottom", t: "BOT" }, { v: "center", t: "CENTER" } ]
        current: tab.ma.orientation || "left"
        onChose: v => Hypr.setHyprOption("master.orientation", v)
    }
}
