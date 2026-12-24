pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// BarDensityCard — BAR › STYLE: label density and the ambient gauges inside the bar.
CustomizerCard {
    id: root
    required property var ctx
    Layout.fillWidth: true
    title: qsTr("Module text and extras")
    open: false
    badge: ({ icon: "ICONS ONLY", compact: "SHORT", full: "FULL" })[root.ctx.g("density") || "compact"] || ""
    searchWords: "density widgets liquid gauges day ribbon focus fold"
    description: qsTr("How much text the modules show, and small extras in the bar.")

    CustomizerPicker {
        showLabel: true
        label: qsTr("Module text")
        options: [ { v: "icon", t: "ICONS ONLY" }, { v: "compact", t: "SHORT" }, { v: "full", t: "FULL" } ]
        current: root.ctx.g("density")
        onChose: v => root.ctx.setG("density", v)
    }
    RowLayout {
        Layout.fillWidth: true; spacing: 8
        TacticalToggle { settingsRow: true; label: qsTr("Liquid battery and volume"); checked: root.ctx.g("liquidGauges") === true; onToggled: on => root.ctx.setG("liquidGauges", on) }
        TacticalToggle { settingsRow: true; label: qsTr("Line showing how much of the day has gone"); checked: root.ctx.g("dayRibbon") === true; onToggled: on => root.ctx.setG("dayRibbon", on) }
    }
    CustomizerPicker {
        showLabel: true
        visible: root.ctx.g("dayRibbon") === true
        label: qsTr("Day line style")
        options: [ { v: "prism", t: "PRISM" }, { v: "rail", t: "RAIL" }, { v: "solar", t: "SOLAR" } ]
        current: root.ctx.g("dayRibbonStyle") || "prism"
        onChose: v => root.ctx.setG("dayRibbonStyle", v)
    }
    TacticalToggle {
        settingsRow: true
        label: qsTr("Do Not Disturb folds the bar in")
        checked: root.ctx.g("focusFold") !== false
        onToggled: on => root.ctx.setG("focusFold", on)
    }
}
