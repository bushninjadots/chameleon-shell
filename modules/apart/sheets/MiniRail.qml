pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components
import "../../bar/BarGeometry.js" as BarGeometry

// MiniRail — a bar down the side of the screen, as it stands.
Item {
    id: rail
    required property string barId
    required property real stageW
    required property real stageH
    readonly property var cfg: ShellState.bar(barId)
    readonly property real wide: BarGeometry.railWidth(cfg)
    readonly property bool framed: ShellState.barInFrame(barId)
    readonly property real inset: framed ? 0 : ShellState.bezelWidth + (cfg.attach === "flush" ? 0 : Number(cfg.gapsOut) || 0)
    visible: wide > 0
    width: wide; height: stageH - 2 * y
    x: barId === "left" ? inset : stageW - inset - width
    y: Math.max(inset, ShellState.topBarReservedHeight + 6)
    AdaptiveContainer { anchors.fill: parent; barId: rail.barId; onBar: true; edge: rail.barId }
    Repeater {
        model: ["top", "center", "bottom"]
        Column {
            id: col
            required property string modelData
            x: (rail.width - width) / 2
            y: modelData === "top" ? 10 : modelData === "bottom" ? rail.height - height - 10 : (rail.height - height) / 2
            spacing: 10
            Repeater { model: rail.cfg[col.modelData] || []; MiniModule { required property var modelData; key: String(modelData); room: 26; narrow: true; anchors.horizontalCenter: parent.horizontalCenter } }
        }
    }
}
