pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components
import "../../bar/BarGeometry.js" as BarGeometry
import "../ApartMath.js" as AM

// MiniRail — a bar down the side of the screen, as it stands.
Item {
    id: rail
    required property string barId
    property string output: ""
    required property real stageW
    required property real stageH
    property real roof: 0                 // where the top bar ends, drawn larger than it is
    property var carry: null              // hands/Carry.qml: its modules can be picked up
    readonly property bool pulls: false
    function spot(p, key, reach) {
        if (p.y < 0 || p.y > height || p.x < -reach || p.x > width + reach) return null
        const mids = {}
        ;["top", "center", "bottom"].forEach((s, i) => mids[s] = cols.itemAt(i) ? cols.itemAt(i).mids(key) : [])
        return AM.slot(["top", "center", "bottom"], mids, p.y, height)
    }
    readonly property var cfg: ShellState.bar(barId)
    opacity: BarGeometry.hidesAway(cfg) ? 0.4 : 1          // hidden until you point at its edge (Auto-hide)
    readonly property real wide: BarGeometry.railWidth(cfg)
    readonly property bool framed: ShellState.barInFrame(barId)
    readonly property real inset: framed ? 0 : ShellState.bezelWidth + (cfg.attach === "flush" ? 0 : Number(cfg.gapsOut) || 0)
    visible: wide > 0
    width: wide; height: stageH - 2 * y
    x: barId === "left" ? inset : stageW - inset - width
    y: Math.max(inset, ShellState.topBarReservedHeight + 6, roof)
    PaperBar { id: paper; output: rail.output; barId: rail.barId; barH: 26; barW: rail.width }
    AdaptiveContainer { visible: !rail.framed; anchors.fill: parent; barId: rail.barId; onBar: true; edge: rail.barId }
    Repeater {
        id: cols
        model: ["top", "center", "bottom"]
        Column {
            id: col
            required property string modelData
            x: (rail.width - width) / 2
            y: modelData === "top" ? 10 : modelData === "bottom" ? rail.height - height - 10 : (rail.height - height) / 2
            spacing: 10
            function mids(but) { const out = []; for (let i = 0; i < mods.count; i++) { const m = mods.itemAt(i); if (m && m.key !== but) out.push(y + m.y + m.height / 2) } return out }
            Repeater { id: mods; model: rail.cfg[col.modelData] || []; MiniModule { required property var modelData; carry: rail.carry; key: String(modelData); room: 26; narrow: true; paper: paper; section: col.modelData; anchors.horizontalCenter: parent ? parent.horizontalCenter : undefined } }
        }
    }
    Repeater {       // what sits in its notches
        model: rail.cfg.notches || []
        Column {
            id: bay
            required property var modelData
            required property int index
            readonly property real reach: rail.width + (Number(modelData.depth) || 0)
            x: (rail.barId === "left" ? 0 : rail.width - reach) + (reach - width) / 2
            y: (Number(modelData.pos) || 0.5) * rail.height - height / 2
            spacing: 8
            Repeater { model: bay.modelData.modules || []; MiniModule { required property var modelData; carry: rail.carry; key: String(modelData); room: 26; narrow: true; paper: paper; section: "notch" + bay.index; anchors.horizontalCenter: parent?.horizontalCenter } }
        }
    }
}
