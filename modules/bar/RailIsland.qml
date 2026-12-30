pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components
import "ModuleCatalog.js" as Catalog

// One island of a side bar: a split module on its own, or a run of modules that share it.
AdaptiveContainer {
    id: rIsl; casts: true; onBar: true
    required property var barWin          // the SideRailBar window
    required property string secName
    required property var cluster
    readonly property bool split: cluster.split === true
    readonly property var ov: split ? (ShellState.layout.moduleOverrides || {})[moduleKey] || ({}) : ({})
    // its own edge choice, or the bar's; a side bar has no per-module notch, so that one sits on the edge
    readonly property bool docked: !rIsl.barWin.bezelMerged && ov.attach && ov.attach !== "inherit" ? ov.attach !== "floating" : rIsl.barWin.attach === "flush"
    visible: Ui.editMode || rCol.implicitHeight > 0.5
    barId: rIsl.barWin.barId
    moduleKey: Catalog.keyOf(rIsl.barWin.barId, secName, split ? cluster.key : "*")
    chassisProfile: Number(inh("cornerRadius", 0)) >= 99 ? "inherit" : "island"
    x: rIsl.barWin.isRight ? parent.width - width - (docked ? 0 : rIsl.barWin.inset) : docked ? 0 : rIsl.barWin.inset
    width: Math.max(rIsl.barWin.barW, rCol.implicitWidth + 8)
    height: Math.max(rIsl.barWin.barW, rCol.implicitHeight + (split ? 10 : 16))
    corners: docked ? rIsl.barWin.flatEdgeCorners : null
    edge: rIsl.barWin.edge; stepKey: rIsl.barWin.outputName + ":" + rIsl.barWin.barId
    fillMode: rIsl.barWin.bezelMerged ? "none" : inh("fill", "solid")
    refractScreen: rIsl.barWin.screen
    prismWindowOrigin: Qt.point((rIsl.barWin.screen?.x || 0) + rIsl.barWin.screenOriginX, (rIsl.barWin.screen?.y || 0) + rIsl.barWin.topClear)
    borderMode: rIsl.barWin.bezelMerged ? "none" : inh("border", "hairline")
    textFloor: rIsl.barWin.bezelMerged ? 0 : 0.5
    prismRim: ShellState.barValue(rIsl.barWin.barId, "prismRim") === true && !rIsl.barWin.bezelMerged
    prismBevel: prismRim
    Column {
        id: rCol
        anchors.centerIn: parent
        spacing: rIsl.barWin.islandGap
        Repeater {
            model: rIsl.cluster.keys
            BarModuleSlot {
                required property string modelData
                barWin: rIsl.barWin; key: modelData; section: rIsl.secName; insideSplitIsland: rIsl.split
                anchors.horizontalCenter: parent ? parent.horizontalCenter : undefined
            }
        }
    }
}
