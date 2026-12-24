pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import "BarGeometry.js" as BarGeometry
import "ModuleCatalog.js" as Catalog

// One section of the side bar: split modules get their own island, the rest share one (as SectionStrip does for the top bar)
Item {
    id: rSec
    required property var barWin          // the SideRailBar window
    required property string secName
    property var clusters: []
    readonly property string _clusterJson: JSON.stringify(BarGeometry.clusters(rSec.barWin.cfg[rSec.secName],
        k => BarGeometry.ownsIsland((ShellState.layout.moduleOverrides || {})[Catalog.keyOf(rSec.barWin.barId, rSec.secName, k)] || {})))
    on_ClusterJsonChanged: clusters = JSON.parse(_clusterJson)
    Component.onCompleted: clusters = JSON.parse(_clusterJson)
    readonly property bool blank: islands.implicitHeight < 0.5         // only modules with nothing to show: no empty box
    visible: !rSec.barWin.single && clusters.length > 0
    x: rSec.barWin.isRight ? rSec.barWin.width - width : 0
    width: Math.max(rSec.barWin.barW, islands.implicitWidth) + (rSec.barWin.attach === "flush" ? 0 : rSec.barWin.inset)
    height: islands.implicitHeight
    Column {
        id: islands
        width: parent.width
        spacing: rSec.barWin.islandGap
        Repeater {
            model: rSec.clusters
            RailIsland { required property var modelData; barWin: rSec.barWin; cluster: modelData; secName: rSec.secName }
        }
    }
}
