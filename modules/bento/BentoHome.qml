pragma ComponentBehavior: Bound
import QtQuick
import qs.services

// BentoHome — thin compatibility stub; 3-Bay Cockpit Slab cards live in modules/bento/cards/*.qml.
Item {
    id: root
    required property var panel
    signal changed()
    readonly property var mediaRow: root.panel ? root.panel.findCardControl("mediaRow") : null
    readonly property var lumRow: root.panel ? root.panel.findCardControl("lumRow") : null
    readonly property var glassTile: root.panel ? root.panel.findCardControl("glassTile") : null
    readonly property bool glassOn: root.panel ? (ShellState.barValue(root.panel.bar.barId, "prismRim") === true) : false
    function setGlass(on) {
        if (!root.panel) return
        const id = root.panel.bar.barId
        const scope = ShellState.sourceOf(id, "", "prismRim") === "bar" ? "bars." + id : "global"
        ShellState.set("geometry", scope + ".prismRim", on)
    }
}
