pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// BarBackgroundsCard — BAR › STYLE: the background of each island of a bar, and of the panels its modules open.
CustomizerCard {
    id: card
    required property var tab
    property string barId: "top"
    readonly property bool bottomToo: card.tab.bottomVisible && card.tab.bottomConfig.mode !== "ruler"
    readonly property string editing: card.bottomToo ? card.barId : "top"
    readonly property var metrics: card.editing === "bottom" ? card.tab.bottomMetrics : card.tab.topMetrics
    title: "Island and popout backgrounds"
    open: false
    searchWords: "fill glass tinted gradient panel"
    description: "Give each island its own background, and choose what the panels opened from the bar are made of."
    CustomizerPicker {
        visible: card.bottomToo
        showLabel: true
        // units-check: allow picks which bar the controls below edit
        label: qsTr("Bar to change")
        options: [ { v: "top", t: "TOP BAR" }, { v: "bottom", t: "BOTTOM BAR" } ]
        current: card.editing
        onChose: v => card.barId = v
    }
    BarAppearance {
        barId: card.editing
        frameless: card.metrics.shape === "frameless"
        single: card.metrics.single || card.metrics.shape === "pill-only"
    }
}
