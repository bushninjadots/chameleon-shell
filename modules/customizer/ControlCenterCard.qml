pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services

// ControlCenterCard — PANELS › CONTROL CENTER: Monolith or grid control center and the orb focus.
CustomizerCard {
    title: "Control center"
    badge: ControlCenterService.style.toUpperCase()
        + (ControlCenterService.style === "monolith" ? " · " + ControlCenterService.orbMode.toUpperCase() : "")
    description: "MONOLITH is one tall panel around a ring of ink. GRID is a set of cards you can arrange."
    CustomizerPicker {
        showLabel: true
        label: qsTr("Control center style")
        options: [ { v: "monolith", t: "MONOLITH" }, { v: "grid", t: "GRID" } ]
        current: ControlCenterService.style
        onChose: v => ControlCenterService.setStyle(v)
    }
    CustomizerPicker {
        showLabel: true
        visible: ControlCenterService.style === "monolith"
        label: qsTr("In the ring")
        options: [ { v: "auto", t: "AUTO" }, { v: "media", t: "MEDIA" }, { v: "clock", t: "CLOCK" } ]
        current: ControlCenterService.orbMode
        onChose: v => ControlCenterService.setOrbMode(v)
    }
}
