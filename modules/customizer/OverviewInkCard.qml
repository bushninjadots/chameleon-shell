pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services

// OverviewInkCard — DESKTOP › BACKDROPS: living ink in the Super+Tab workspace overview.
CustomizerCard {
    title: "Workspace overview ink"
    badge: String((ShellState.layout || {}).overviewInk || "full").toUpperCase()
    description: "Living-ink particles, spine tendrils, drag tethers, and pointer wake in the Super+Tab workspace overview."
    CustomizerPicker {
        label: qsTr("Overview ink")
        settingFile: "layout"
        settingPath: "overviewInk"
        options: [ { v: "off", t: "OFF" }, { v: "subtle", t: "SUBTLE" }, { v: "full", t: "FULL" } ]
        current: (ShellState.layout || {}).overviewInk || "full"
        onChose: v => ShellState.set("layout", "overviewInk", v)
    }
}
