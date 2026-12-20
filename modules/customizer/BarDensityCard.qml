pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// BarDensityCard — BAR › MODULES: label density and the ambient gauges inside the bar.
CustomizerCard {
    id: root
    required property var ctx
    Layout.fillWidth: true
    title: qsTr("Bar density & widgets")
    open: false
    badge: String(root.ctx.g("density") || "compact").toUpperCase()
    description: qsTr("Module label detail level and ambient status indicators inside the bar.")

    CustomizerLabel { text: qsTr("LABEL DENSITY"); color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
    CustomizerPicker {
        label: qsTr("Density")
        options: [ { v: "icon", t: "ICON" }, { v: "compact", t: "COMPACT" }, { v: "full", t: "FULL" } ]
        current: root.ctx.g("density")
        onChose: v => root.ctx.setG("density", v)
    }
    RowLayout {
        Layout.fillWidth: true; spacing: 8
        TacticalToggle { settingsRow: true; label: qsTr("Liquid gauges"); checked: root.ctx.g("liquidGauges") === true; onToggled: on => root.ctx.setG("liquidGauges", on) }
        TacticalToggle { settingsRow: true; label: qsTr("Day ribbon"); checked: root.ctx.g("dayRibbon") === true; onToggled: on => root.ctx.setG("dayRibbon", on) }
    }
    CustomizerPicker {
        showLabel: true
        visible: root.ctx.g("dayRibbon") === true
        label: qsTr("Day ribbon style")
        options: [ { v: "prism", t: "PRISM" }, { v: "rail", t: "RAIL" }, { v: "solar", t: "SOLAR" } ]
        current: root.ctx.g("dayRibbonStyle") || "prism"
        onChose: v => root.ctx.setG("dayRibbonStyle", v)
    }
    TacticalToggle {
        settingsRow: true
        label: qsTr("Focus folds the bar")
        checked: root.ctx.g("focusFold") !== false
        onToggled: on => root.ctx.setG("focusFold", on)
    }
}
